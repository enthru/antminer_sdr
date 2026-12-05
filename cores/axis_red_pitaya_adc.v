`timescale 1 ns / 1 ps

// AD6645: single channel, 14 bit, two's complement output.
// The ADC is clocked by the generator directly; its DRY output clocks the FPGA PLL (aclk).
// Data are captured in the IOB by cap_clk from a local MMCM, CAP_PHASE degrees after aclk,
// then passed to aclk through an 8-entry ring. CAP_PHASE 256.5 (must be a multiple of 4.5 deg) was found on the board
// (2026-12-05, after the ground-layer rework) by sweeping the phase with a 14 MHz tone:
// bad window steps 48..176 of 560 (30..113 deg), clean 184..600 (118..386 deg), centre
// ~395 steps. On 2026-12-04 the clean window was 62..113 deg; it moved after the rework.

module axis_red_pitaya_adc #
(
  parameter integer ADC_DATA_WIDTH = 14,
  parameter real    CAP_PHASE = 256.5
)
(
  input  wire                      aclk,

  input  wire [ADC_DATA_WIDTH-1:0] adc_dat_a,

  output wire                      cap_locked,

  output wire                      m_axis_tvalid,
  output wire [31:0]               m_axis_tdata,

  output wire [15:0]               raw_data
);

  localparam integer PADDING_WIDTH = 16 - ADC_DATA_WIDTH;

  wire int_fb_wire, int_fb_buf_wire, int_cap_wire, cap_clk, int_locked_wire;

  reg [1:0] int_lock_sync_reg = 2'b00;

  (* IOB = "TRUE" *) reg [ADC_DATA_WIDTH-1:0] adc_dat_a_reg;
  reg [2:0] int_cap_lock_reg = 3'd0;
  reg [2:0] int_wptr_reg = 3'd0, int_rptr_reg = 3'd4;
  (* ram_style = "distributed" *) reg [ADC_DATA_WIDTH-1:0] int_ring_mem [0:7];
  reg [ADC_DATA_WIDTH-1:0] int_dat_a_reg;
  reg [15:0] dat_a_reg;

  MMCME2_ADV #(
    .BANDWIDTH("OPTIMIZED"),
    .CLKIN1_PERIOD(10.417),
    .DIVCLK_DIVIDE(1),
    .CLKFBOUT_MULT_F(10.0),
    .CLKFBOUT_PHASE(0.0),
    .CLKFBOUT_USE_FINE_PS("FALSE"),
    .CLKOUT0_DIVIDE_F(10.0),
    .CLKOUT0_PHASE(CAP_PHASE),
    .CLKOUT0_DUTY_CYCLE(0.5),
    .CLKOUT0_USE_FINE_PS("FALSE")
  ) mmcm_inst (
    .CLKIN1(aclk), .CLKIN2(1'b0), .CLKINSEL(1'b1),
    .CLKFBIN(int_fb_buf_wire), .CLKFBOUT(int_fb_wire), .CLKFBOUTB(),
    .CLKOUT0(int_cap_wire), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(),
    .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6(),
    .LOCKED(int_locked_wire), .CLKINSTOPPED(), .CLKFBSTOPPED(),
    .PSCLK(1'b0), .PSEN(1'b0), .PSINCDEC(1'b0), .PSDONE(),
    .DCLK(1'b0), .DEN(1'b0), .DWE(1'b0), .DADDR(7'd0), .DI(16'd0), .DO(), .DRDY(),
    .PWRDWN(1'b0), .RST(1'b0)
  );

  BUFG bufg_fb (.I(int_fb_wire), .O(int_fb_buf_wire));
  BUFG bufg_cap (.I(int_cap_wire), .O(cap_clk));

  always @(posedge aclk) int_lock_sync_reg <= {int_lock_sync_reg[0], int_locked_wire};

  assign cap_locked = int_lock_sync_reg[1];

  // IOB capture on cap_clk
  always @(posedge cap_clk) adc_dat_a_reg <= adc_dat_a;

  // cap_clk -> aclk: 8-entry ring, read pointer 4 entries behind the write pointer
  always @(posedge cap_clk)
  begin
    int_cap_lock_reg <= {int_cap_lock_reg[1:0], int_locked_wire};
    int_ring_mem[int_wptr_reg] <= adc_dat_a_reg;
    int_wptr_reg <= int_cap_lock_reg[2] ? int_wptr_reg + 1'b1 : 3'd0;
  end

  always @(posedge aclk)
  begin
    int_rptr_reg <= int_lock_sync_reg[1] ? int_rptr_reg + 1'b1 : 3'd4;
    int_dat_a_reg <= int_ring_mem[int_rptr_reg];
    dat_a_reg <= {{(PADDING_WIDTH){int_dat_a_reg[ADC_DATA_WIDTH-1]}}, int_dat_a_reg};
  end

  assign m_axis_tvalid = 1'b1;
  assign m_axis_tdata  = {dat_a_reg, dat_a_reg};
  assign raw_data      = dat_a_reg;

endmodule
