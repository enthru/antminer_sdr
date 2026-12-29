`timescale 1 ns / 1 ps

// Quadrature mixer for one sound channel of the OpenZynqSDR/KiwiSDR receiver
// (the multiplier part of sound_rx_ch.v): prod_i = adc * sin, prod_q = adc * cos,
// full 2*14 bit products, sign-extended to 32 bit for the CIC input.
// dds_data is a dds_compiler output word with OUTPUT_WIDTH 14: cos in [13:0], sin in [29:16].
module iq_mixer #
(
  parameter integer ADC_WIDTH = 14,
  parameter integer DDS_WIDTH = 14
)
(
  input  wire        aclk,

  input  wire [15:0] adc_data,
  input  wire [31:0] dds_data,

  output wire [31:0] prod_i,
  output wire [31:0] prod_q
);

  localparam integer PROD_WIDTH = ADC_WIDTH + DDS_WIDTH;

  reg signed [ADC_WIDTH-1:0] int_adc_reg;
  reg signed [DDS_WIDTH-1:0] int_sin_reg, int_cos_reg;
  reg signed [PROD_WIDTH-1:0] int_i_reg, int_q_reg;

  always @(posedge aclk)
  begin
    int_adc_reg <= adc_data[ADC_WIDTH-1:0];
    int_sin_reg <= dds_data[16+DDS_WIDTH-1:16];
    int_cos_reg <= dds_data[DDS_WIDTH-1:0];
    int_i_reg <= int_adc_reg * int_sin_reg;
    int_q_reg <= int_adc_reg * int_cos_reg;
  end

  assign prod_i = {{(32-PROD_WIDTH){int_i_reg[PROD_WIDTH-1]}}, int_i_reg};
  assign prod_q = {{(32-PROD_WIDTH){int_q_reg[PROD_WIDTH-1]}}, int_q_reg};

endmodule
