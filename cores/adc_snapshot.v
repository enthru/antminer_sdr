
`timescale 1 ns / 1 ps

// Raw ADC capture for bit checks: a write to the port arms it, it then stores
// 16384 consecutive samples (two per 32-bit word, earlier one in the low half).
// Read map (32-bit words): word 0 = busy flag, word 1 = {capture MMCM locked, 31'd0},
// words 8192..16383 = samples, rest 0 (the server reads xadc telemetry from low words of this
// port, those stay 0). A write to word 0 arms the capture.
module adc_snapshot
(
  input  wire        aclk,
  input  wire [15:0] adc_data,

  input  wire        cap_locked,

  (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 b_bram CLK" *)
  input  wire        b_bram_clk,
  (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 b_bram RST" *)
  input  wire        b_bram_rst,
  (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 b_bram EN" *)
  input  wire        b_bram_en,
  (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 b_bram WE" *)
  input  wire [3:0]  b_bram_we,
  (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 b_bram ADDR" *)
  input  wire [21:0] b_bram_addr,
  (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 b_bram DIN" *)
  input  wire [31:0] b_bram_wdata,
  (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 b_bram DOUT" *)
  output wire [31:0] b_bram_rdata
);

  reg [31:0] int_mem_reg [0:8191];
  reg [31:0] int_rdata_reg;
  reg [13:0] int_cntr_reg = 14'd0;
  reg [15:0] int_prev_reg;
  reg int_busy_reg = 1'b0;
  reg int_sel_reg;
  reg [31:0] int_stat_reg;

  // b_bram_clk is the hub clock, the same net as aclk in this design
  wire int_wr_wire = b_bram_en & |b_bram_we;
  wire int_arm_wire = int_wr_wire & (b_bram_addr[13:0] == 14'd0);


  always @(posedge aclk)
  begin
    if(int_arm_wire)
    begin
      int_busy_reg <= 1'b1;
      int_cntr_reg <= 14'd0;
    end
    else if(int_busy_reg)
    begin
      int_cntr_reg <= int_cntr_reg + 1'b1;
      if(&int_cntr_reg) int_busy_reg <= 1'b0;
    end
    if(~int_cntr_reg[0]) int_prev_reg <= adc_data;
  end

  always @(posedge aclk)
  begin
    if(int_busy_reg & int_cntr_reg[0]) int_mem_reg[int_cntr_reg[13:1]] <= {adc_data, int_prev_reg};
  end

  always @(posedge b_bram_clk)
  begin
    if(b_bram_en)
    begin
      int_rdata_reg <= int_mem_reg[b_bram_addr[12:0]];
      int_sel_reg <= b_bram_addr[13];
      int_stat_reg <= (b_bram_addr[13:0] == 14'd0) ? {31'd0, int_busy_reg} :
                      (b_bram_addr[13:0] == 14'd1) ? {cap_locked, 31'd0} : 32'd0;
    end
  end

  assign b_bram_rdata = int_sel_reg ? int_rdata_reg : int_stat_reg;

endmodule
