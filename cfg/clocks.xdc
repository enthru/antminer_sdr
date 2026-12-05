# AD6645-105 data relative to DRY rising edge (datasheet Rev. E, Table 4), for reference:
# tS_DR min 0.6 ns, tH_DR min 5.1 ns at 105 MSPS; +0.46 ns each at 96 MSPS -> data change
# window 5.56 .. 9.36 ns after a DRY rise.
#
# These numbers did not hold on the board (DRY via coax/Y2/K17 adds its own delay), so the capture
# phase was measured instead: the capture clock is an MMCM output inside adc_0 at CAP_PHASE 90 deg
# after aclk (clean window 62..113 deg found by a fine-phase sweep with a 14 MHz tone).
# The static tools cannot check this path: no input delays, and the capture clock is treated as
# asynchronous to the rest (8-entry ring CDC in axis_red_pitaya_adc).

set_false_path -from [get_ports adc_dat_a_i[*]]
set_clock_groups -asynchronous -group [get_clocks -of_objects [get_pins -hierarchical -filter {NAME =~ *adc_0*mmcm_inst/CLKOUT0}]]
