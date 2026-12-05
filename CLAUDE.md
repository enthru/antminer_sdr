# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Port of Pavel Demin's red-pitaya-notes HPSDR receiver/transceiver to the **Antminer S9 control board** (Xilinx Zynq-7000) with an **AD6645-105 ADC** (14 bit, one channel, 96 MSPS) and **DAC904** DAC. (Originally AD9226; switched 2026-12.) It has two halves that must stay in sync:

- **PL gateware** — a Vivado block design described by TCL fragments (`projects/sdr_transceiver_hpsdr_61_44/*.tcl`, `cfg/`).
- **ARM/Linux userspace server** — `projects/sdr_transceiver_hpsdr_61_44/server/sdr-transceiver-hpsdr.c`, which speaks the HPSDR/Metis protocol to PowerSDR/Thetis clients over UDP.

## The build framework is NOT in this repo

The `.tcl` files use custom commands (`cell`, `wire`, `module`, `source`) and custom cores referenced by bare name (e.g. `axi_hub`, `port_slicer`, `axis_fifo`). These only exist inside **pavel-demin/red-pitaya-notes**. This repo is a *project overlay* for that framework — that's why there is no top-level Makefile or `build.tcl`. To build the bitstream you drop these files into the red-pitaya-notes tree and drive its Makefile with Vivado. Don't try to synthesize the TCL standalone.

**PS configuration (MIO/DDR/clocks/FCLK) is not here and not in the bitstream.** It lives in the XSA/boot image (`ps7_init` run by the U-Boot SPL at boot) and must match the Antminer board. `block_design.tcl` imports a board preset `cfg/red_pitaya.xml` that is **absent from the repo** and is Red-Pitaya-specific — it must be supplied/replaced with an Antminer PS config to actually boot.

## Build (server)

```sh
cd projects/sdr_transceiver_hpsdr_61_44/server
make          # builds sdr-transceiver-hpsdr and sdr-transceiver-hpsdr-thetis
make clean
```

`CFLAGS` target `armv7-a`/`cortex-a9`/NEON, so this must be compiled **for the ARM target** (on-board gcc or a cross toolchain), not for the host. The `-thetis` binary is the same source with `-DTHETIS`.

## Architecture: the axi_hub register bridge

`axi_hub` (`hub_0` in `block_design.tcl`) is the single bridge between the ARM (PS) and the gateware (PL):

- PS reaches it over **M_AXI_GP0** at physical base **`0x40000000`**. The C server `mmap`s `/dev/mem` at `0x40000000` (cfg), `0x41000000` (sts), `0x42000000` (fifo), `0x43000000` (codec), `0x44000000` (xadc), `0x45000000` (alex), `0x46000000`/`0x47000000` (ramps) — these are the hub's sub-ports.
- Config flows PS→PL as a **320-bit `cfg_data`** word; status flows PL→PS as a **96-bit `sts_data`** word.
- The register map is carved by `port_slicer` cells: each pulls a bit range out of `cfg_data` and routes it to rx/tx/codec/alex logic (e.g. `cfg_slice_0` = bits 159:32 → RX, `cfg_slice_1` = 255:160 → TX, `cfg_slice_2` = 319:256 → codec; low bits are resets/PTT/keyer/select).

**Key cross-file invariant:** the `cfg_data`/`sts_data` bit layout in `block_design.tcl` and the offsets/bitfields written by the C server must agree. Changing the register map means editing **both** the `port_slicer` ranges in the TCL **and** the matching code in `sdr-transceiver-hpsdr.c`.

## Clocking

The 96.00 MHz generator clocks the AD6645 ENC directly; the ADC's **DRY** output (board pin `U14`, J6 PLUG6, port `adc_dry_i`) is the only PL clock input and drives `clk_wiz pll_0`: `clk_out1` = 96 MHz (main fabric + `axi_hub` + `M_AXI_GP*_ACLK`), `clk_out2` = 96 MHz @180° (DAC write clock), `clk_out3` = 96 MHz (DAC/TX DUC domain), `clk_out4` = 96 MHz ADC capture clock (its phase centres the IOB capture in the data window). If DRY is absent the PLL never locks and PS accesses to `0x4000_0000` stall.

Everything rate-dependent assumes 96 MHz and must change together: DDS `DDS_CLOCK_RATE`, CIC/FIR `CLOCK_FREQUENCY`/rates in `rx.tcl`/`tx.tcl`/`codec.tcl`, and in the server `freq / 96.0e6 * (1 << 30)` and `*rx_rate` = 1000/500/250/125 for 48/96/192/384 kHz. ADC timing constraints in `cfg/clocks.xdc` are derived from `ad6645.pdf` (Rev. E, Table 4).

## Build (bitstream)

Copy the overlay into a git worktree of red-pitaya-notes and build there:
```sh
cp -r --parents cfg cores projects ../red-pitaya-notes_antminer/
cd ../red-pitaya-notes_antminer && source /opt/AMD/2025.2/Vivado/settings64.sh
make NAME=sdr_transceiver_hpsdr_61_44 PART=xc7z010clg400-1 bit
```

## Signal flow

RX: `axis_red_pitaya_adc` (`adc_0`, AD6645 → sign-extended 16 bit in both halves of tdata) → `rx_0` (DDC) → `fifo` → hub → server → UDP to client.
TX: client → server → hub → `tx_0` (DUC) / `codec` → `axis_red_pitaya_dac` (`dac_0`).
External RF-board control (Alex filters, band/PTT/preamp/attenuators) goes out via the expansion connector (`exp_*` ports) and over **I2C** — the server drives PCA9555 GPIO expanders at `0x20`–`0x23` on `/dev/i2c-0` (a PS I2C controller on MIO, configured in the device tree, not in this repo).

## Where things live

- `cfg/ports.tcl` — declares block-design ports (ADC/DAC/expansion).
- `cfg/ports.xdc` — **Antminer-specific** FPGA pin assignments (ADC/DAC/expansion). ADC D0..D13 sit on hashboard connectors J9→J6 (TXD,RXD,RST,PLUG each; D12/D13 = J6 TXD6/RXD6 = U18/U19), DRY on J6 PLUG6 = U14.
- `cfg/clocks.xdc` — ADC input timing constraints relative to DRY (from the AD6645 datasheet).
- `ad6645.pdf` — AD6645 datasheet (Rev. E).
- `cfg/dds.mem` — DDS phase-to-amplitude LUT init.
- `cores/axis_red_pitaya_adc.v`, `cores/axis_red_pitaya_dac.v` — the only local Verilog cores (AD6645 / DAC904 front ends).
- `projects/sdr_transceiver_hpsdr_61_44/block_design.tcl` — top-level block design; `rx.tcl`/`tx.tcl`/`codec.tcl` are `source`d sub-modules.
- `projects/.../filters/*.r` — FIR coefficient files for the DDC/DUC.

## Reference

See `README.md` for build/hardware/software write-ups at enthru.net.
