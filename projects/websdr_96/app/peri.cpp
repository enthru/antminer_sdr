// websdr_96: hardware layer of OpenZynqSDRApp for the antminer_sdr gateware
// (projects/websdr_96, AD6645 @ 96 MHz). Replaces zynq/peri.cpp of
// https://github.com/iliasam/OpenZynqSDRApp.
//
// Everything goes through /dev/mem and the axi_hub of the gateware: no kernel module,
// no reserved memory, no spidev, no gpiod. Register map: see projects/websdr_96/block_design.tcl.

#include "types.h"
#include "config.h"
#include "kiwi.h"
#include "misc.h"
#include "peri.h"
#include "coroutines.h"
#include "clk.h"

#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <unistd.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <sys/mman.h>

#include <atomic>
#include <semaphore.h>

#define HW_WF_CHANNELS          2
#define HW_SOUND_CHANNELS       8

#define CFG_ADDR                0x40000000
#define STS_ADDR                0x41000000
#define SND_FIFO_ADDR           0x42000000
#define WF0_FIFO_ADDR           0x43000000
#define WF1_FIFO_ADDR           0x45000000

#define SND_FIFO_WORDS          16384
#define WF_FIFO_WORDS           8192

#define SND_FIFO_MAP_SIZE       (SND_FIFO_WORDS * 4)
#define WF_FIFO_MAP_SIZE        (WF_FIFO_WORDS * 4)

// cfg word 0 bits
#define CFG0_SND_RUN            (1u << 0)
#define CFG0_WF_START(ch)       (1u << (1 + (ch)))
#define CFG0_EXP_SHIFT          24

// cfg word indices
#define CFG_WF_DECIM            1   // [13:0] wf0, [29:16] wf1
#define CFG_WF_PHASE(ch)        (2 + (ch))
#define CFG_SND_PHASE(ch)       (4 + (ch))

static bool init;

static int mem_fd = -1;
static volatile uint32_t *cfg;
static volatile uint32_t *sts;
static volatile void *snd_fifo;
static volatile void *wf_fifo[HW_WF_CHANNELS];

// shadow of cfg word 0, only this process writes it
static uint32_t cfg0;

static sem_t wf_sem;
static std::atomic<int> wf_using[4];
static int wf_channels;

typedef struct
{
    uint64_t freq_code;
    int decim_code;
} waterfall_state_t;

static waterfall_state_t wf_buf[HW_WF_CHANNELS];

static uint32_t snd_overflows;

static volatile void *map_region(off_t addr, size_t size)
{
    void *p = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, mem_fd, addr);
    if (p == MAP_FAILED) {
        sys_panic("mmap /dev/mem failed (run as root, gateware websdr_96 loaded?)");
    }
    return (volatile void *)p;
}

// Copy words from a hub FIFO port: every 32 bit read pops one word, so read exactly
// one aligned word per element (no memcpy: it may use byte or overlapping reads).
static void fifo_read(volatile void *fifo, void *buf, uint32_t words)
{
    volatile uint32_t *src = (volatile uint32_t *)fifo;
    uint8_t *dst = (uint8_t *)buf;
    for (uint32_t i = 0; i < words; i++) {
        uint32_t w = src[i];
        memcpy(dst + 4 * i, &w, 4);
    }
}

static inline uint32_t snd_fifo_count() { return sts[0] & 0xffff; }
static inline uint32_t wf_fifo_count(int ch) { return ch == 0 ? (sts[0] >> 16) : (sts[1] & 0xffff); }

static void snd_restart()
{
    cfg0 &= ~CFG0_SND_RUN;
    cfg[0] = cfg0;
    usleep(10);
    cfg0 |= CFG0_SND_RUN;
    cfg[0] = cfg0;
}

void peri_init() {
    if (init)
        return;

    scall("/dev/mem", mem_fd = open("/dev/mem", O_RDWR | O_SYNC));

    long page = sysconf(_SC_PAGESIZE);
    cfg = (volatile uint32_t *)map_region(CFG_ADDR, page);
    sts = (volatile uint32_t *)map_region(STS_ADDR, page);
    snd_fifo = map_region(SND_FIFO_ADDR, SND_FIFO_MAP_SIZE);
    wf_fifo[0] = map_region(WF0_FIFO_ADDR, WF_FIFO_MAP_SIZE);
    wf_fifo[1] = map_region(WF1_FIFO_ADDR, WF_FIFO_MAP_SIZE);

    // all registers to a known state, sound chain held in reset
    cfg0 = 0;
    cfg[0] = cfg0;
    for (int i = 1; i < 12; i++)
        cfg[i] = 0;
    cfg[CFG_WF_DECIM] = 32 | (32 << 16);

    printf("websdr_96: gateware registers mapped, PLL %s, lock losses %u\n",
           (sts[2] >> 24) & 1 ? "locked" : "NOT locked", (sts[2] >> 8) & 0xffff);

    snd_restart();

    wf_channels = (fpga_signature() >> 8) & 0x0f;
    sem_init(&wf_sem, 0, wf_channels);

    init = TRUE;
}

void rf_attn_set(float f) {
    // no programmable front-end gain on this board
    printf("websdr_96: RF attenuator %.1f dB requested, not implemented\n", f);
}

void rf_enable_airband(bool enabled) {
}

void peri_free() {
    assert(init);

    cfg0 &= ~CFG0_SND_RUN;
    cfg[0] = cfg0;

    munmap((void *)cfg, sysconf(_SC_PAGESIZE));
    munmap((void *)sts, sysconf(_SC_PAGESIZE));
    munmap((void *)snd_fifo, SND_FIFO_MAP_SIZE);
    munmap((void *)wf_fifo[0], WF_FIFO_MAP_SIZE);
    munmap((void *)wf_fifo[1], WF_FIFO_MAP_SIZE);
    close(mem_fd);
}

void sd_enable(bool write) {
}

u64_t fpga_dna() {
    return 0;
}

uint32_t fpga_signature() {
    return HW_SOUND_CHANNELS + (HW_WF_CHANNELS << 8);
}

/// @brief Called once at startup
void fpga_start_rx() {
}

/// @brief Set sound channel frequency
/// @param rx_chan Starts from 0
/// @param i_phase DDS phase increment, f / ADC clock * 2^32
void fpga_rxfreq(int rx_chan, uint64_t i_phase) {
    if (rx_chan < 0 || rx_chan >= HW_SOUND_CHANNELS)
        return;
    cfg[CFG_SND_PHASE(rx_chan)] = (uint32_t)i_phase;
}

/// @brief Read one block of sound data, all channels interleaved:
/// [sample][channel][I, Q], 32 bit words. Blocks until the FIFO holds a full block.
void fpga_read_rx(void* buf, uint32_t size) {
    uint32_t words = size / 4;

    if (words == 0 || words > SND_FIFO_WORDS - 16 || words % (2 * HW_SOUND_CHANNELS)) {
        lprintf("websdr_96: bad sound read size %u\n", size);
        return;
    }

    while (true) {
        uint32_t count = snd_fifo_count();

        // FIFO (nearly) full: words may have been dropped and the channel order lost
        if (count >= SND_FIFO_WORDS - 2 * HW_SOUND_CHANNELS) {
            snd_overflows++;
            lprintf("websdr_96: sound FIFO overflow #%u, restarting the sound chain\n", snd_overflows);
            snd_restart();
            continue;
        }

        if (count >= words)
            break;

        TaskSleepMsec(2);
    }

    fifo_read(snd_fifo, buf, words);
}

void fpga_start_pps() {
}

uint64_t fpga_read_pps() {
    return 0;
}

/// @brief Antenna switch extension: bits [6:0] go to exp_p_tri_io[6:0]
int fpga_set_antenna(int mask) {
    uint32_t bits = (uint32_t)(mask & GPIO_ANNENNA_MASK) << CFG0_EXP_SHIFT;
    cfg0 = (cfg0 & ~((uint32_t)GPIO_ANNENNA_MASK << CFG0_EXP_SHIFT)) | bits;
    cfg[0] = cfg0;
    return 0;
}

int fpga_set_pga(bool enabled) {
    return 0;
}

int fpga_set_dither(bool enabled) {
    return 0;
}

int fpga_set_led(bool enabled) {
    return 0;
}

void fpga_setovmask(uint32_t mask) {
}

void fpga_setadclvl(uint32_t val) {
}

// WATERFALL *********************************************

/// @brief Start a one-shot capture of WF_FIFO_WORDS samples
/// @param cont continuous (overlapped) mode, not implemented in the gateware
int fpga_reset_wf(int wf_chan, bool cont) {
    if (wf_chan < 0 || wf_chan >= HW_WF_CHANNELS)
        return 0;
    cfg0 ^= CFG0_WF_START(wf_chan);
    cfg[0] = cfg0;
    // read back so the write has reached the hub, then give the gateware time to
    // clear the FIFO (it does that within a few clocks of the toggle)
    (void)cfg[0];
    usleep(2);
    return 0;
}

/// @brief Set waterfall frequency and decimation
/// @param decimate 1, 2, 4 ... 8192
/// @param i_phase DDS phase increment, f / ADC clock * 2^32
int fpga_wf_param(int wf_chan, int decimate, uint64_t i_phase)
{
    if (wf_chan < 0 || wf_chan >= HW_WF_CHANNELS)
        return 0;

    waterfall_state_t *wf_state = &wf_buf[wf_chan];

    if (wf_state->freq_code != i_phase) {
        wf_state->freq_code = i_phase;
        cfg[CFG_WF_PHASE(wf_chan)] = (uint32_t)i_phase;
    }

    if (wf_state->decim_code != decimate) {
        wf_state->decim_code = decimate;
        uint32_t d = cfg[CFG_WF_DECIM];
        int shift = 16 * wf_chan;
        d = (d & ~(0x3fffu << shift)) | (((uint32_t)decimate & 0x3fff) << shift);
        cfg[CFG_WF_DECIM] = d;
        printf("websdr_96: WF%d decim=%d freq=%.3f MHz\n", wf_chan, decimate,
               (double)i_phase / 4294967296.0 * ADC_CLOCK_NOM / 1e6);
    }

    return 0;
}

/// @brief Read the captured block, blocks until the capture started by fpga_reset_wf() is complete
void fpga_read_wf(int wf_chan, void* buf, uint32_t size)
{
    uint32_t words = size / 4;

    if (wf_chan < 0 || wf_chan >= HW_WF_CHANNELS || words > WF_FIFO_WORDS) {
        lprintf("websdr_96: bad WF read ch=%d size=%u\n", wf_chan, size);
        return;
    }

    while (wf_fifo_count(wf_chan) < words)
        TaskSleepMsec(1);

    fifo_read(wf_fifo[wf_chan], buf, words);
}

int fpga_get_wf(int rx_chan) {
    int ret = -1;

    while (ret) {
        ret = sem_wait(&wf_sem);
    }

    for (int i = 0; i < wf_channels; i++) {
        int empty = 0;
        bool exchanged = wf_using[i].compare_exchange_strong(empty, rx_chan + 10);

        if (exchanged) {
            return i;
        }
    }

    panic("Run out of wf channels");

    return -1;
}

void fpga_free_wf(int wf_chan, int rx_chan) {
    if (rx_chan > 0) {
        rx_chan += 10;

        bool exchanged = wf_using[wf_chan].compare_exchange_strong(rx_chan, 0);
        assert(exchanged);
    }
    else {
        wf_using[wf_chan].store(0);
    }

    int ret = sem_post(&wf_sem);
    if (ret) panic("sem_post failed");
}
