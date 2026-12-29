
# set_property CFGBVS VCCO [current_design]
# set_property CONFIG_VOLTAGE 3.3 [current_design]

### ADC

# data

set_property IOSTANDARD LVCMOS33 [get_ports {adc_dat_a_i[*]}]
set_property IOB TRUE [get_ports {adc_dat_a_i[*]}]

set_property PACKAGE_PIN T17 [get_ports {adc_dat_a_i[0]}]
set_property PACKAGE_PIN R18 [get_ports {adc_dat_a_i[1]}]
set_property PACKAGE_PIN R17 [get_ports {adc_dat_a_i[2]}]
set_property PACKAGE_PIN R16 [get_ports {adc_dat_a_i[3]}]
set_property PACKAGE_PIN V16 [get_ports {adc_dat_a_i[4]}]
set_property PACKAGE_PIN W16 [get_ports {adc_dat_a_i[5]}]
set_property PACKAGE_PIN Y19 [get_ports {adc_dat_a_i[6]}]
set_property PACKAGE_PIN Y18 [get_ports {adc_dat_a_i[7]}]
set_property PACKAGE_PIN V20 [get_ports {adc_dat_a_i[8]}]
set_property PACKAGE_PIN W20 [get_ports {adc_dat_a_i[9]}]
set_property PACKAGE_PIN U20 [get_ports {adc_dat_a_i[10]}]
set_property PACKAGE_PIN T20 [get_ports {adc_dat_a_i[11]}]
# J6 TXD6 (L12P_34), photo ADC13
set_property PACKAGE_PIN U18 [get_ports {adc_dat_a_i[12]}]
# J6 RXD6 (L12N_34), photo ADC14
set_property PACKAGE_PIN U19 [get_ports {adc_dat_a_i[13]}]

# clock input: AD6645 DRY (96 MHz, ADC clocked by the generator directly)
# DRY by coax to the Y2 footprint (pad 3 OUT) -> R49 (NC on the board, fit 0..33 ohm) -> K17 (L12P_T1_MRCC_35);
# keeps DRY away from the hashboard-connector data traces. J6.5 (U14) is free now.
set_property IOSTANDARD LVCMOS33 [get_ports adc_dry_i]
set_property PACKAGE_PIN K17 [get_ports adc_dry_i]

### DAC
set_property IOSTANDARD LVCMOS33 [get_ports {dac_dat_o[*]}]
set_property SLEW SLOW [get_ports {dac_dat_o[*]}]
set_property DRIVE 4 [get_ports {dac_dat_o[*]}]
# set_property IOB TRUE [get_ports {dac_dat_o[*]}]

#l8p
#set_property PACKAGE_PIN W14 [get_ports {dac_dat_o[0]}]
#l8n
#set_property PACKAGE_PIN Y14 [get_ports {dac_dat_o[1]}]
#l6p
#set_property PACKAGE_PIN P14 [get_ports {dac_dat_o[2]}]
#l6n
#set_property PACKAGE_PIN R14 [get_ports {dac_dat_o[3]}]
#l5n
#set_property PACKAGE_PIN T15 [get_ports {dac_dat_o[4]}]
#l5p
#set_property PACKAGE_PIN T14 [get_ports {dac_dat_o[5]}]
#l4p
#set_property PACKAGE_PIN V12 [get_ports {dac_dat_o[6]}]
#l4n
#set_property PACKAGE_PIN W13 [get_ports {dac_dat_o[7]}]
#l3p
#set_property PACKAGE_PIN V13 [get_ports {dac_dat_o[8]}]
#0_plug2
#set_property PACKAGE_PIN R19 [get_ports {dac_dat_o[9]}]
#l2p
#set_property PACKAGE_PIN T12 [get_ports {dac_dat_o[10]}]
#l2n
#set_property PACKAGE_PIN U12 [get_ports {dac_dat_o[11]}]
#l1n
#set_property PACKAGE_PIN T10 [get_ports {dac_dat_o[12]}]
#l1p
#set_property PACKAGE_PIN T11 [get_ports {dac_dat_o[13]}]


#l8p
set_property PACKAGE_PIN T11 [get_ports {dac_dat_o[0]}]
#l8n
set_property PACKAGE_PIN T10 [get_ports {dac_dat_o[1]}]
#l6p
set_property PACKAGE_PIN U12 [get_ports {dac_dat_o[2]}]
#l6n
set_property PACKAGE_PIN T12 [get_ports {dac_dat_o[3]}]
#l5n
set_property PACKAGE_PIN R19 [get_ports {dac_dat_o[4]}]
#l5p
set_property PACKAGE_PIN V13 [get_ports {dac_dat_o[5]}]
#l4p
set_property PACKAGE_PIN W13 [get_ports {dac_dat_o[6]}]
#l4n
set_property PACKAGE_PIN V12 [get_ports {dac_dat_o[7]}]
#l3p
set_property PACKAGE_PIN T14 [get_ports {dac_dat_o[8]}]
#0_plug2
set_property PACKAGE_PIN T15 [get_ports {dac_dat_o[9]}]
#l2p
set_property PACKAGE_PIN R14 [get_ports {dac_dat_o[10]}]
#l2n
set_property PACKAGE_PIN P14 [get_ports {dac_dat_o[11]}]
#l1n
set_property PACKAGE_PIN Y14 [get_ports {dac_dat_o[12]}]
#l1p
set_property PACKAGE_PIN W14 [get_ports {dac_dat_o[13]}]

# DAC stuff
set_property IOSTANDARD LVCMOS33 [get_ports dac_*_o]
set_property SLEW FAST [get_ports dac_*_o]
set_property DRIVE 8 [get_ports dac_*_o]

set_property PACKAGE_PIN M20 [get_ports dac_wrt_o]
set_property PACKAGE_PIN K14 [get_ports dac_sel_o]
#Clock
set_property PACKAGE_PIN Y16 [get_ports dac_clk_o]
set_property PACKAGE_PIN J14 [get_ports dac_rst_o]

### Expansion connector
set_property IOSTANDARD LVCMOS33 [get_ports {exp_p_tri_io[*]}]
set_property IOSTANDARD LVCMOS33 [get_ports {exp_n_tri_io[*]}]
set_property SLEW FAST [get_ports {exp_p_tri_io[*]}]
set_property SLEW FAST [get_ports {exp_n_tri_io[*]}]
set_property DRIVE 8 [get_ports {exp_p_tri_io[*]}]
set_property DRIVE 8 [get_ports {exp_n_tri_io[*]}]

#PTT l15p
set_property PACKAGE_PIN F19 [get_ports {exp_p_tri_io[0]}]
set_property PACKAGE_PIN L20 [get_ports {exp_n_tri_io[0]}]
#preamp l16n
set_property PACKAGE_PIN G18 [get_ports {exp_p_tri_io[1]}]
set_property PACKAGE_PIN K19 [get_ports {exp_n_tri_io[1]}]
#att 10 l22p
set_property PACKAGE_PIN W18 [get_ports {exp_p_tri_io[2]}]
set_property PACKAGE_PIN J19 [get_ports {exp_n_tri_io[2]}]
#att 20 l22n
set_property PACKAGE_PIN W19 [get_ports {exp_p_tri_io[3]}]
set_property PACKAGE_PIN L16 [get_ports {exp_n_tri_io[3]}]
#h1 l17n
set_property PACKAGE_PIN H20 [get_ports {exp_p_tri_io[4]}]
set_property PACKAGE_PIN L17 [get_ports {exp_n_tri_io[4]}]
#h2 l16p
set_property PACKAGE_PIN G17 [get_ports {exp_p_tri_io[5]}]
set_property PACKAGE_PIN N15 [get_ports {exp_n_tri_io[5]}]
#h3 l17p
set_property PACKAGE_PIN J20 [get_ports {exp_p_tri_io[6]}]
set_property PACKAGE_PIN G19 [get_ports {exp_n_tri_io[6]}]
#h4 l15n
set_property PACKAGE_PIN F20 [get_ports {exp_p_tri_io[7]}]
set_property PACKAGE_PIN H16 [get_ports {exp_n_tri_io[7]}]

set_property PULLTYPE PULLUP [get_ports {exp_n_tri_io[0]}]
set_property PULLTYPE PULLUP [get_ports {exp_n_tri_io[1]}]
set_property PULLTYPE PULLUP [get_ports {exp_n_tri_io[2]}]
set_property PULLTYPE PULLUP [get_ports {exp_n_tri_io[3]}]

set_property IOSTANDARD LVCMOS33 [get_ports {exp_n_alex[*]}]
set_property SLEW FAST [get_ports {exp_n_alex[*]}]
set_property DRIVE 8 [get_ports {exp_n_alex[*]}]

set_property PACKAGE_PIN H17 [get_ports {exp_n_alex[0]}]
set_property PACKAGE_PIN G20 [get_ports {exp_n_alex[1]}]
set_property PACKAGE_PIN H18 [get_ports {exp_n_alex[2]}]
set_property PACKAGE_PIN H15 [get_ports {exp_n_alex[3]}]

### LED (bank 35, anode to 3.3 V via 220 Ohm -> active low; driven high = off)

set_property IOSTANDARD LVCMOS33 [get_ports {led_n_o[*]}]

set_property PACKAGE_PIN F16 [get_ports {led_n_o[0]}]
set_property PACKAGE_PIN M19 [get_ports {led_n_o[1]}]
set_property PACKAGE_PIN M17 [get_ports {led_n_o[2]}]
set_property PACKAGE_PIN L19 [get_ports {led_n_o[3]}]

set_false_path -to [get_ports {led_n_o[*]}]
