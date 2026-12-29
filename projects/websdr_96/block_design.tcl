# Full-band (0-48 MHz) KiwiSDR-compatible web receiver: OpenZynqSDR gateware
# (https://github.com/iliasam/OpenZynqSDR_HW) ported to the AD6645 @ 96 MHz.
# 8 sound channels (12 kHz IQ) + 2 waterfall channels (CIC, 8192 IQ samples per frame).
# All data go through axi_hub FIFOs (/dev/mem), no DMA, no kernel driver.
#
# cfg_data (384 bit):
#   [0]       sound chain aresetn (1 = run)
#   [1]       wf0 start (toggle)
#   [2]       wf1 start (toggle)
#   [31:24]   exp_p_tri_io outputs
#   [45:32]   wf0 decimation (1..8192, power of 2)
#   [61:48]   wf1 decimation
#   [95:64]   wf0 DDS phase increment (32 bit, f / 96 MHz * 2^32)
#   [127:96]  wf1 DDS phase increment
#   [159+32*i:128+32*i]  sound channel i (0..7) DDS phase increment
# sts_data (96 bit):
#   [15:0]    sound FIFO fill (32 bit words)
#   [31:16]   wf0 FIFO fill
#   [47:32]   wf1 FIFO fill
#   [63:48]   0
#   [67:64]   exp_n_tri_io[3:0] inputs (debounced, inverted)
#   [95:68]   pll_monitor
# hub ports: 0x42000000 sound FIFO, 0x43000000 wf0 FIFO, 0x44000000 adc_snapshot,
#            0x45000000 wf1 FIFO

# Create clk_wiz
# Input: AD6645 DRY, 96 MHz (the ADC itself is clocked by the 96 MHz generator)
cell xilinx.com:ip:clk_wiz pll_0 {
  PRIMITIVE PLL
  PRIM_IN_FREQ.VALUE_SRC USER
  PRIM_IN_FREQ 96.0
  PRIM_SOURCE Single_ended_clock_capable_pin
  CLKOUT1_USED true
  CLKOUT1_REQUESTED_OUT_FREQ 96.0
  CLKOUT2_USED true
  CLKOUT2_REQUESTED_OUT_FREQ 96.0
  CLKOUT2_REQUESTED_PHASE 180
  USE_RESET false
} {
  clk_in1 adc_dry_i
}

# Create processing_system7
cell xilinx.com:ip:processing_system7 ps_0 {
  PCW_IMPORT_BOARD_PRESET cfg/red_pitaya.xml
} {
  M_AXI_GP0_ACLK pll_0/clk_out1
}

# Create all required interconnections
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 -config {
  make_external {FIXED_IO, DDR}
  Master Disable
  Slave Disable
} [get_bd_cells ps_0]

# Create xlconstant
cell xilinx.com:ip:xlconstant const_0

# Create xlconstant (board LEDs D5-D8 are active low: all off)
cell xilinx.com:ip:xlconstant const_led {
  CONST_WIDTH 4
  CONST_VAL 15
} {
  dout led_n_o
}

# Create proc_sys_reset
cell xilinx.com:ip:proc_sys_reset rst_0 {} {
  ext_reset_in const_0/dout
  dcm_locked const_0/dout
  slowest_sync_clk pll_0/clk_out1
}

# HUB

# Create axi_hub
cell axi_hub hub_0 {
  CFG_DATA_WIDTH 384
  STS_DATA_WIDTH 96
} {
  S_AXI ps_0/M_AXI_GP0
  aclk pll_0/clk_out1
  aresetn rst_0/peripheral_aresetn
}

# ADC

# Create axis_red_pitaya_adc
cell axis_red_pitaya_adc adc_0 {
  ADC_DATA_WIDTH 14
} {
  aclk pll_0/clk_out1
  adc_dat_a adc_dat_a_i
}

# Raw ADC capture on hub port 2 (0x44000000), for checking the data bits
cell adc_snapshot snap_0 {} {
  aclk pll_0/clk_out1
  adc_data adc_0/raw_data
  cap_locked adc_0/cap_locked
  B_BRAM hub_0/B02_BRAM
}

# Create port_slicer
cell port_slicer adc_slice_0 {
  DIN_WIDTH 32 DIN_FROM 15 DIN_TO 0
} {
  din adc_0/m_axis_tdata
}

# DAC (not used by the receiver, held at mid-scale)

# Create xlconstant
cell xilinx.com:ip:xlconstant const_1 {
  CONST_WIDTH 32
  CONST_VAL 0
}

# Create axis_red_pitaya_dac
cell axis_red_pitaya_dac dac_0 {
  DAC_DATA_WIDTH 14
} {
  aclk pll_0/clk_out1
  wrt_clk pll_0/clk_out2
  locked pll_0/locked
  dac_clk dac_clk_o
  dac_dat dac_dat_o
  s_axis_tdata const_1/dout
  s_axis_tvalid const_0/dout
}

# GPIO

# Delete input/output port
delete_bd_objs [get_bd_ports exp_n_tri_io]

# Create input/output port
create_bd_port -dir IO -from 3 -to 0 exp_n_tri_io

# Create input port (constrained in cfg/ports.xdc, unused here)
create_bd_port -dir I -from 3 -to 0 exp_n_alex

# Create gpio_debouncer
cell gpio_debouncer gpio_0 {
  DATA_WIDTH 4
  CNTR_WIDTH 16
} {
  gpio_data exp_n_tri_io
  aclk pll_0/clk_out1
}

# Create util_vector_logic
cell xilinx.com:ip:util_vector_logic not_0 {
  C_SIZE 4
  C_OPERATION not
} {
  Op1 gpio_0/deb_data
}

# Delete input/output port
delete_bd_objs [get_bd_ports exp_p_tri_io]

# Create output port
create_bd_port -dir O -from 7 -to 0 exp_p_tri_io

# Create port_slicer
cell port_slicer out_slice_0 {
  DIN_WIDTH 384 DIN_FROM 31 DIN_TO 24
} {
  din hub_0/cfg_data
  dout exp_p_tri_io
}

# SOUND

# Create port_slicer
cell port_slicer rst_slice_0 {
  DIN_WIDTH 384 DIN_FROM 0 DIN_TO 0
} {
  din hub_0/cfg_data
}

# Create port_slicer
cell port_slicer cfg_slice_0 {
  DIN_WIDTH 384 DIN_FROM 383 DIN_TO 128
} {
  din hub_0/cfg_data
}

module sound_0 {
  source projects/websdr_96/sound.tcl
}

# WATERFALL

for {set i 0} {$i <= 1} {incr i} {

  # Create port_slicer
  cell port_slicer wf_start_slice_$i {
    DIN_WIDTH 384 DIN_FROM [expr $i + 1] DIN_TO [expr $i + 1]
  } {
    din hub_0/cfg_data
  }

  # Create port_slicer
  cell port_slicer wf_decim_slice_$i {
    DIN_WIDTH 384 DIN_FROM [expr 16 * $i + 45] DIN_TO [expr 16 * $i + 32]
  } {
    din hub_0/cfg_data
  }

  # Create port_slicer
  cell port_slicer wf_phase_slice_$i {
    DIN_WIDTH 384 DIN_FROM [expr 32 * $i + 95] DIN_TO [expr 32 * $i + 64]
  } {
    din hub_0/cfg_data
  }

  # Create axis_constant
  cell axis_constant wf_phase_$i {
    AXIS_TDATA_WIDTH 32
  } {
    cfg_data wf_phase_slice_$i/dout
    aclk pll_0/clk_out1
  }

  # Create dds_compiler
  cell xilinx.com:ip:dds_compiler wf_dds_$i {
    DDS_CLOCK_RATE 96
    SPURIOUS_FREE_DYNAMIC_RANGE 80
    FREQUENCY_RESOLUTION 0.025
    PHASE_INCREMENT Streaming
    HAS_PHASE_OUT false
    PHASE_WIDTH 32
    OUTPUT_WIDTH 14
    DSP48_USE Minimal
  } {
    S_AXIS_PHASE wf_phase_$i/M_AXIS
    aclk pll_0/clk_out1
  }

  # Create kiwi_wf_ddc
  cell kiwi_wf_ddc wf_ddc_$i {
    ADC_WIDTH 14
  } {
    aclk pll_0/clk_out1
    aresetn rst_0/peripheral_aresetn
    adc_data adc_slice_0/dout
    dds_data wf_dds_$i/m_axis_data_tdata
    decimation wf_decim_slice_$i/dout
  }

  # Create wf_capture
  cell wf_capture wf_cap_$i {
    SAMPLES 8192
  } {
    aclk pll_0/clk_out1
    aresetn rst_0/peripheral_aresetn
    start wf_start_slice_$i/dout
    S_AXIS wf_ddc_$i/M_AXIS
  }

  # Create axis_fifo
  cell axis_fifo wf_fifo_$i {
    S_AXIS_TDATA_WIDTH 32
    M_AXIS_TDATA_WIDTH 32
    WRITE_DEPTH 8192
  } {
    S_AXIS wf_cap_$i/M_AXIS
    aclk pll_0/clk_out1
    aresetn wf_cap_$i/fifo_aresetn
  }

}

wire wf_fifo_0/M_AXIS hub_0/S01_AXIS
wire wf_fifo_1/M_AXIS hub_0/S03_AXIS

# STS

# PLL lock-loss counter
cell pll_monitor mon_0 {} {
  aclk pll_0/clk_out1
  locked pll_0/locked
}

# Create xlconstant
cell xilinx.com:ip:xlconstant const_2 {
  CONST_WIDTH 16
  CONST_VAL 0
}

cell xilinx.com:ip:xlconcat concat_0 {
  NUM_PORTS 6
  IN0_WIDTH 16
  IN1_WIDTH 16
  IN2_WIDTH 16
  IN3_WIDTH 16
  IN4_WIDTH 4
  IN5_WIDTH 28
} {
  In0 sound_0/fifo_0/read_count
  In1 wf_fifo_0/read_count
  In2 wf_fifo_1/read_count
  In3 const_2/dout
  In4 not_0/Res
  In5 mon_0/sts_data
  dout hub_0/sts_data
}

wire sound_0/fifo_0/M_AXIS hub_0/S00_AXIS
