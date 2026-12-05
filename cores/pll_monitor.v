
`timescale 1 ns / 1 ps

// Counts PLL lock losses (falling edges of locked), for debugging a marginal input clock.
// sts_data: [3:0] zero (keeps the byte the server reads as gpio_in clean),
//           [19:4] number of lock losses since configuration, [20] current locked.
module pll_monitor
(
  input  wire        aclk,
  input  wire        locked,
  output wire [27:0] sts_data
);

  (* ASYNC_REG = "TRUE" *) reg [1:0] int_sync_reg = 2'b00;
  reg int_prev_reg = 1'b0;
  reg [15:0] int_cntr_reg = 16'd0;

  always @(posedge aclk)
  begin
    int_sync_reg <= {int_sync_reg[0], locked};
    int_prev_reg <= int_sync_reg[1];
    if(int_prev_reg & ~int_sync_reg[1] & ~&int_cntr_reg)
    begin
      int_cntr_reg <= int_cntr_reg + 1'b1;
    end
  end

  assign sts_data = {7'd0, int_sync_reg[1], int_cntr_reg, 4'd0};

endmodule
