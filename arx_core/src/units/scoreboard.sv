// Pending-write counters per register. busy_o is set while an issued
// instruction has not yet written back a register read by the current one.
// x0 is never issued (decoded as no writeback), so its counter stays 0.
module scoreboard (
    input logic clk,
    input logic arstn,

    input  logic       rs_1_en_i,
    input  logic [4:0] rs_1_i,
    input  logic       rs_2_en_i,
    input  logic [4:0] rs_2_i,
    output logic       busy_o,

    input logic       issue_i,
    input logic [4:0] issue_rd_i,

    input logic       wb_i,
    input logic [4:0] wb_rd_i,

    output logic [2:0] dbg_used_regs_o[32]
);

  logic [1:0] cnt_ff[32];

  assign busy_o = (rs_1_en_i & (|cnt_ff[rs_1_i])) | (rs_2_en_i & (|cnt_ff[rs_2_i]));

  // Issue and writeback of the same register cancel out
  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      for (int i = 0; i < 32; i++) begin
        cnt_ff[i] <= '0;
      end
    end else if (wb_rd_i != issue_rd_i | ~wb_i | ~issue_i) begin
      if (wb_i) begin
        cnt_ff[wb_rd_i] <= cnt_ff[wb_rd_i] - 1'b1;
      end
      if (issue_i) begin
        cnt_ff[issue_rd_i] <= cnt_ff[issue_rd_i] + 1'b1;
      end
    end
  end

  always_comb begin
    for (int i = 0; i < 32; i++) begin
      dbg_used_regs_o[i] = cnt_ff[i];
    end
  end

endmodule
