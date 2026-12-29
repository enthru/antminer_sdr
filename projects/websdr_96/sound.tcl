# 8 sound channels of the OpenZynqSDR receiver (sound_rx_common.v / sound_rx_ch.v):
# DDS -> I = adc * sin, Q = adc * cos -> CIC1 (N=3, R=500) per I/Q ->
# 16-channel CIC2 (N=5, R=16) -> FIFO. 96 MHz / 8000 = 12000 Hz per channel.
# FIFO word order per sample: ch0 I, ch0 Q, ch1 I, ch1 Q, ... ch7 Q (32 bit each).
# The whole chain is held in reset by cfg bit 0; after reset the word order starts at ch0 I.
#
# Uses from the top level: /pll_0/clk_out1, /adc_slice_0/dout, /cfg_slice_0/dout (cfg bits 383:128),
# /rst_slice_0/dout.

# Create xlconstant
cell xilinx.com:ip:xlconstant const_0

for {set i 0} {$i <= 7} {incr i} {

  # Create port_slicer
  cell port_slicer slice_$i {
    DIN_WIDTH 256 DIN_FROM [expr 32 * $i + 31] DIN_TO [expr 32 * $i]
  } {
    din /cfg_slice_0/dout
  }

  # Create axis_constant
  cell axis_constant phase_$i {
    AXIS_TDATA_WIDTH 32
  } {
    cfg_data slice_$i/dout
    aclk /pll_0/clk_out1
  }

  # Create dds_compiler
  cell xilinx.com:ip:dds_compiler dds_$i {
    DDS_CLOCK_RATE 96
    SPURIOUS_FREE_DYNAMIC_RANGE 80
    FREQUENCY_RESOLUTION 0.025
    PHASE_INCREMENT Streaming
    HAS_PHASE_OUT false
    PHASE_WIDTH 32
    OUTPUT_WIDTH 14
    DSP48_USE Minimal
  } {
    S_AXIS_PHASE phase_$i/M_AXIS
    aclk /pll_0/clk_out1
  }

  # Create iq_mixer
  cell iq_mixer mixer_$i {
    ADC_WIDTH 14
    DDS_WIDTH 14
  } {
    aclk /pll_0/clk_out1
    adc_data /adc_slice_0/dout
    dds_data dds_$i/m_axis_data_tdata
  }

  foreach {j port} {0 prod_i 1 prod_q} {

    # Create cic_compiler
    cell xilinx.com:ip:cic_compiler cic_[expr 2 * $i + $j] {
      INPUT_DATA_WIDTH.VALUE_SRC USER
      FILTER_TYPE Decimation
      NUMBER_OF_STAGES 3
      DIFFERENTIAL_DELAY 1
      SAMPLE_RATE_CHANGES Fixed
      FIXED_OR_INITIAL_RATE 500
      INPUT_SAMPLE_FREQUENCY 96
      CLOCK_FREQUENCY 96
      INPUT_DATA_WIDTH 32
      QUANTIZATION Truncation
      OUTPUT_DATA_WIDTH 32
      USE_XTREME_DSP_SLICE false
      HAS_ARESETN true
    } {
      s_axis_data_tdata mixer_$i/$port
      s_axis_data_tvalid const_0/dout
      aclk /pll_0/clk_out1
      aresetn /rst_slice_0/dout
    }

  }

}

# Create axis_combiner
cell xilinx.com:ip:axis_combiner comb_0 {
  TDATA_NUM_BYTES.VALUE_SRC USER
  TDATA_NUM_BYTES 4
  NUM_SI 16
} {
  S00_AXIS cic_0/M_AXIS_DATA
  S01_AXIS cic_1/M_AXIS_DATA
  S02_AXIS cic_2/M_AXIS_DATA
  S03_AXIS cic_3/M_AXIS_DATA
  S04_AXIS cic_4/M_AXIS_DATA
  S05_AXIS cic_5/M_AXIS_DATA
  S06_AXIS cic_6/M_AXIS_DATA
  S07_AXIS cic_7/M_AXIS_DATA
  S08_AXIS cic_8/M_AXIS_DATA
  S09_AXIS cic_9/M_AXIS_DATA
  S10_AXIS cic_10/M_AXIS_DATA
  S11_AXIS cic_11/M_AXIS_DATA
  S12_AXIS cic_12/M_AXIS_DATA
  S13_AXIS cic_13/M_AXIS_DATA
  S14_AXIS cic_14/M_AXIS_DATA
  S15_AXIS cic_15/M_AXIS_DATA
  aclk /pll_0/clk_out1
  aresetn /rst_slice_0/dout
}

# Create axis_dwidth_converter
cell xilinx.com:ip:axis_dwidth_converter conv_0 {
  S_TDATA_NUM_BYTES.VALUE_SRC USER
  S_TDATA_NUM_BYTES 64
  M_TDATA_NUM_BYTES 4
} {
  S_AXIS comb_0/M_AXIS
  aclk /pll_0/clk_out1
  aresetn /rst_slice_0/dout
}

# Create cic_compiler
cell xilinx.com:ip:cic_compiler cic_16 {
  INPUT_DATA_WIDTH.VALUE_SRC USER
  FILTER_TYPE Decimation
  NUMBER_OF_STAGES 5
  DIFFERENTIAL_DELAY 1
  NUMBER_OF_CHANNELS 16
  SAMPLE_RATE_CHANGES Fixed
  FIXED_OR_INITIAL_RATE 16
  INPUT_SAMPLE_FREQUENCY 0.192
  CLOCK_FREQUENCY 96
  INPUT_DATA_WIDTH 32
  QUANTIZATION Truncation
  OUTPUT_DATA_WIDTH 32
  USE_XTREME_DSP_SLICE false
  HAS_ARESETN true
} {
  S_AXIS_DATA conv_0/M_AXIS
  aclk /pll_0/clk_out1
  aresetn /rst_slice_0/dout
}

# Create axis_fifo
# 16384 words = 1024 sound samples (85 ms) of all channels
cell axis_fifo fifo_0 {
  S_AXIS_TDATA_WIDTH 32
  M_AXIS_TDATA_WIDTH 32
  WRITE_DEPTH 16384
  ALWAYS_READY TRUE
} {
  S_AXIS cic_16/M_AXIS_DATA
  aclk /pll_0/clk_out1
  aresetn /rst_slice_0/dout
}
