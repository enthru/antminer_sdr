`timescale 1 ns / 1 ps

// Waterfall DDC of OpenZynqSDR (wf_proc.v) with the KiwiSDR pruned variable-rate CIC
// (cic_prune_var.v + generated cic_wf1.vh, N=5, R=1..8192 in powers of 2, Bin=24, Bout=16),
// merged into one file and adapted for a 14 bit ADC and an external DDS:
//   I = adc * cos, Q = adc * -sin, top 24 bits of the product go to the CIC.
// Output: {Q[15:0], I[15:0]} once per decimation period.
//
// CIC code: Copyright (c) 2008 Alex Shovkoplyas VE3NEA, (c) 2013 Phil Harman VK6APH,
// (c) 2014 John Seamons ZL4VO/KF6VO, GNU LGPL v2 or later.
module kiwi_wf_ddc #
(
  parameter integer ADC_WIDTH = 14
)
(
  input  wire        aclk,
  input  wire        aresetn,

  input  wire [15:0] adc_data,
  input  wire [31:0] dds_data,
  input  wire [13:0] decimation,

  output wire [31:0] m_axis_tdata,
  output wire        m_axis_tvalid
);

  localparam integer DDS_WIDTH = 14;
  localparam integer MULT_WIDTH = ADC_WIDTH + DDS_WIDTH + 1;
  localparam integer IN_WIDTH = 24;
  localparam integer STAGES = 5;
  localparam integer MAXD_LOG2 = 13;
  localparam integer ACC_WIDTH = IN_WIDTH + STAGES * MAXD_LOG2; // 89

  // mixer

  reg signed [ADC_WIDTH-1:0] int_adc_reg;
  reg signed [DDS_WIDTH-1:0] int_cos_reg;
  reg signed [DDS_WIDTH:0] int_nsin_reg;
  reg signed [MULT_WIDTH-1:0] int_mult_i_reg, int_mult_q_reg;
  reg signed [IN_WIDTH-1:0] int_prod_i_reg, int_prod_q_reg;

  always @(posedge aclk)
  begin
    int_adc_reg <= adc_data[ADC_WIDTH-1:0];
    int_cos_reg <= dds_data[DDS_WIDTH-1:0];
    int_nsin_reg <= -$signed({dds_data[16+DDS_WIDTH-1], dds_data[16+DDS_WIDTH-1:16]});
    int_mult_i_reg <= int_adc_reg * int_cos_reg;
    int_mult_q_reg <= int_adc_reg * int_nsin_reg;
    int_prod_i_reg <= int_mult_i_reg[MULT_WIDTH-2:MULT_WIDTH-1-IN_WIDTH];
    int_prod_q_reg <= int_mult_q_reg[MULT_WIDTH-2:MULT_WIDTH-1-IN_WIDTH];
  end

  // decimation control

  reg [13:0] int_decim_reg;
  reg [3:0] int_log2_reg;
  reg [12:0] int_sample_reg = 13'd0;
  reg int_strobe_reg = 1'b0;
  reg int_valid_reg = 1'b0;

  always @(posedge aclk)
  begin
    int_decim_reg <= decimation;
    casez(int_decim_reg)
      14'b1?????????????: int_log2_reg <= 4'd13;
      14'b01????????????: int_log2_reg <= 4'd12;
      14'b001???????????: int_log2_reg <= 4'd11;
      14'b0001??????????: int_log2_reg <= 4'd10;
      14'b00001?????????: int_log2_reg <= 4'd9;
      14'b000001????????: int_log2_reg <= 4'd8;
      14'b0000001???????: int_log2_reg <= 4'd7;
      14'b00000001??????: int_log2_reg <= 4'd6;
      14'b000000001?????: int_log2_reg <= 4'd5;
      14'b0000000001????: int_log2_reg <= 4'd4;
      14'b00000000001???: int_log2_reg <= 4'd3;
      14'b000000000001??: int_log2_reg <= 4'd2;
      14'b0000000000001?: int_log2_reg <= 4'd1;
      default:            int_log2_reg <= 4'd0;
    endcase
  end

  wire [13:0] int_period_wire = (14'd1 << int_log2_reg) - 14'd1;

  always @(posedge aclk)
  begin
    if({1'b0, int_sample_reg} >= int_period_wire)
    begin
      int_sample_reg <= 13'd0;
      int_strobe_reg <= 1'b1;
    end
    else
    begin
      int_sample_reg <= int_sample_reg + 1'b1;
      int_strobe_reg <= 1'b0;
    end
    int_valid_reg <= int_strobe_reg;
  end

  // two CIC channels

  wire [15:0] int_out_i_wire, int_out_q_wire;

  kiwi_wf_cic cic_i (
    .clock(aclk), .reset(~aresetn), .log2_decim(int_log2_reg), .out_strobe(int_strobe_reg),
    .in_data(int_prod_i_reg), .out_data(int_out_i_wire)
  );

  kiwi_wf_cic cic_q (
    .clock(aclk), .reset(~aresetn), .log2_decim(int_log2_reg), .out_strobe(int_strobe_reg),
    .in_data(int_prod_q_reg), .out_data(int_out_q_wire)
  );

  assign m_axis_tdata = {int_out_q_wire, int_out_i_wire};
  assign m_axis_tvalid = int_valid_reg;

endmodule

// One channel of the pruned CIC, N=5, R=2**log2_decim (0..13), Bin=24, Bout=16,
// register widths from the KiwiSDR-generated cic_wf1.vh. R=1 bypasses the CIC.
module kiwi_wf_cic
(
  input  wire               clock,
  input  wire               reset,
  input  wire [3:0]         log2_decim,
  input  wire               out_strobe,
  input  wire signed [23:0] in_data,
  output reg  signed [15:0] out_data
);

  reg signed [88:0] in;
  reg signed [88:0] integ1, integ2, integ3, integ4;
  reg signed [27:0] integ5;
  reg signed [22:0] comb1, prev1;
  reg signed [21:0] comb2, prev2;
  reg signed [20:0] comb3, prev3;
  reg signed [19:0] comb4, prev4;
  reg signed [19:0] comb5, prev5;

  // pre-shift the input to the top of the accumulator sized for R=8192
  wire [6:0] int_shift_wire = 7'd65 - 7'd5 * log2_decim;

  always @(posedge clock)
  begin
    if(reset)
      in <= 89'd0;
    else if(log2_decim == 4'd0)
      in <= in_data;
    else
      in <= $signed(in_data) <<< int_shift_wire;
  end

  always @(posedge clock)
  begin
    if(reset)
    begin
      integ1 <= 89'd0;
      integ2 <= 89'd0;
      integ3 <= 89'd0;
      integ4 <= 89'd0;
      integ5 <= 28'd0;
    end
    else
    begin
      integ1 <= integ1 + in;
      integ2 <= integ2 + integ1;
      integ3 <= integ3 + integ2;
      integ4 <= integ4 + integ3;
      integ5 <= integ5 + integ4[88:61];
    end
  end

  always @(posedge clock)
  begin
    if(reset)
    begin
      comb1 <= 23'd0; prev1 <= 23'd0;
      comb2 <= 22'd0; prev2 <= 22'd0;
      comb3 <= 21'd0; prev3 <= 21'd0;
      comb4 <= 20'd0; prev4 <= 20'd0;
      comb5 <= 20'd0; prev5 <= 20'd0;
    end
    else if(out_strobe)
    begin
      comb1 <= integ5[27:5] - prev1; prev1 <= integ5[27:5];
      comb2 <= comb1[22:1] - prev2;  prev2 <= comb1[22:1];
      comb3 <= comb2[21:1] - prev3;  prev3 <= comb2[21:1];
      comb4 <= comb3[20:1] - prev4;  prev4 <= comb3[20:1];
      comb5 <= comb4 - prev5;        prev5 <= comb4;
    end
  end

  always @(posedge clock)
  begin
    if(out_strobe)
    begin
      if(log2_decim == 4'd0)
        out_data <= in[23:8];
      else
        out_data <= comb5[19:4] + comb5[3];
    end
  end

endmodule
