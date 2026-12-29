# websdr_96 — full-band web receiver (KiwiSDR-compatible)

Port of [OpenZynqSDR](https://habr.com/ru/articles/898490/) (iliasam:
[gateware](https://github.com/iliasam/OpenZynqSDR_HW), [application](https://github.com/iliasam/OpenZynqSDRApp),
a fork of WEB-888 / KiwiSDR) to this board: AD6645 14 bit @ 96 MHz instead of AD9226 12 bit @ 40 MHz.

- waterfall 0–48 MHz (2 channels), 8 sound channels at 12 kHz IQ, KiwiSDR web UI;
- runs on any Linux with `/dev/mem`: no DMA, no kernel module, no reserved memory,
  no spidev/gpiod, no device tree changes. All data go through `axi_hub` FIFOs.

## Differences from OpenZynqSDR

| | OpenZynqSDR | websdr_96 |
|---|---|---|
| ADC | AD9226, 12 bit, 40 MHz from FCLK | AD6645, 14 bit, 96 MHz, PL clocked by DRY |
| sound CIC | 238 × 14 → 12004.8 Hz | 500 × 16 → 12000 Hz |
| control | SPI (spidev) → command decoder | `cfg_data` registers |
| data | HLS DMA → reserved RAM → `sdrdma` driver | FIFOs read through `/dev/mem` |
| VGA AD8370 | MIO GPIO | none (`rf_attn_set` is a no-op) |
| antenna switch ext. | — | `exp_p_tri_io[6:0]` |

The waterfall CIC decimation register is 14 bit here (the original's 13 bit could not hold 8192, zoom 14).
`SOUND_HW_RESCALE` in the application keeps the sound level (S-meter) in the original dBFS.

Register map: header of `block_design.tcl`.

## Build the bitstream

```sh
cp -r --parents cfg cores projects ../red-pitaya-notes_antminer/
cd ../red-pitaya-notes_antminer && source /opt/AMD/2025.2/Vivado/settings64.sh
make NAME=websdr_96 PART=xc7z010clg400-1 bit
cp tmp/websdr_96.bit websdr_96.bit
echo 'all:{ websdr_96.bit }' > websdr_96.bif
bootgen -image websdr_96.bif -arch zynq -process_bitstream bin -w on   # -> websdr_96.bit.bin
```

## Build and run the application (on the board)

```sh
sudo apt install build-essential cmake pkgconf git libfdk-aac-dev libgps-dev libfftw3-dev \
  libunwind-dev libsqlite3-dev libcurl4-openssl-dev libconfig++-dev zlib1g-dev
cd projects/websdr_96/app
./build.sh                        # clones OpenZynqSDRApp at a fixed commit, patches, builds
cp /path/to/websdr_96.bit.bin .
sudo ./install.sh                 # -> /opt/websdr (WEBSDR_DIR)
sudo /opt/websdr/start.sh         # loads the bitstream, starts websdr.bin
```

Web UI: `http://<board>/`, admin: `/admin` (port 80, set in `config/admin.json`; KiwiSDR default is 8073).

`start.sh` replaces whatever design is in the FPGA (the HPSDR transceiver server is stopped).
