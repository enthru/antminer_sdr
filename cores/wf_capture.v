`timescale 1 ns / 1 ps

// One-shot waterfall capture (replaces the OpenZynqSDR waterfall_sender DMA).
// Every change of the start bit (the server toggles it) clears the FIFO behind this
// module, waits for the FIFO to come out of reset and then passes SAMPLES valid
// input words to it. The server polls the FIFO fill level and reads the block.
module wf_capture #
(
  parameter integer SAMPLES = 8192
)
(
  input  wire        aclk,
  input  wire        aresetn,

  input  wire        start,

  input  wire [31:0] s_axis_tdata,
  input  wire        s_axis_tvalid,

  output wire [31:0] m_axis_tdata,
  output wire        m_axis_tvalid,

  output wire        fifo_aresetn
);

  localparam integer CNTR_WIDTH = $clog2(SAMPLES + 1);

  reg [1:0] int_start_reg = 2'b00;
  reg [6:0] int_wait_reg = 7'd0;
  reg [CNTR_WIDTH-1:0] int_cntr_reg = {(CNTR_WIDTH){1'b0}};
  reg int_run_reg = 1'b0;

  always @(posedge aclk)
  begin
    int_start_reg <= {int_start_reg[0], start};
    if(~aresetn)
    begin
      int_wait_reg <= 7'd0;
      int_cntr_reg <= {(CNTR_WIDTH){1'b0}};
      int_run_reg <= 1'b0;
    end
    else if(int_start_reg[1] ^ int_start_reg[0])
    begin
      int_wait_reg <= 7'd127;
      int_cntr_reg <= {(CNTR_WIDTH){1'b0}};
      int_run_reg <= 1'b0;
    end
    else if(|int_wait_reg)
    begin
      int_wait_reg <= int_wait_reg - 1'b1;
      int_run_reg <= (int_wait_reg == 7'd1);
    end
    else if(int_run_reg & s_axis_tvalid)
    begin
      int_cntr_reg <= int_cntr_reg + 1'b1;
      int_run_reg <= (int_cntr_reg != SAMPLES - 1);
    end
  end

  // FIFO held in reset for the first 64 cycles of the wait, the other 63 let it leave reset
  assign fifo_aresetn = aresetn & ~int_wait_reg[6];

  assign m_axis_tdata = s_axis_tdata;
  assign m_axis_tvalid = int_run_reg & s_axis_tvalid;

endmodule
