// Register alias table: x0..x31 -> physical register. x0 stays on tag 0 because
// it is never renamed. Only instructions that really issue get here, so stale
// ones leave no trace and a redirect needs no rollback. The committed copy gives
// the debug view of the architectural registers.
module rename_table
  import arx_core_config_pkg::*;
(
    input logic clk,
    input logic arstn,

    input  logic [           4:0] rs_1_i,
    output logic [PREG_WIDTH-1:0] rs_1_tag_o,
    input  logic [           4:0] rs_2_i,
    output logic [PREG_WIDTH-1:0] rs_2_tag_o,

    // RENAME: rd now lives in new_tag_i; old_tag_o is freed when it commits
    input  logic                  rename_i,
    input  logic [           4:0] rd_i,
    input  logic [PREG_WIDTH-1:0] new_tag_i,
    output logic [PREG_WIDTH-1:0] old_tag_o,

    input logic                  commit_i,
    input logic [           4:0] commit_rd_i,
    input logic [PREG_WIDTH-1:0] commit_tag_i,

    output logic [PREG_WIDTH-1:0] dbg_tag_o[18]
);

  logic [PREG_WIDTH-1:0] table_ff [32];
  logic [PREG_WIDTH-1:0] commit_ff[18];

  assign rs_1_tag_o = table_ff[rs_1_i];
  assign rs_2_tag_o = table_ff[rs_2_i];
  assign old_tag_o  = table_ff[rd_i];

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      for (int i = 0; i < 32; i++) begin
        table_ff[i] <= PREG_WIDTH'(i);
      end
    end else if (rename_i) begin
      table_ff[rd_i] <= new_tag_i;
    end
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      for (int i = 0; i < 18; i++) begin
        commit_ff[i] <= PREG_WIDTH'(i);
      end
    end else if (commit_i & (commit_rd_i < 5'd18)) begin
      commit_ff[commit_rd_i] <= commit_tag_i;
    end
  end

  always_comb begin
    for (int i = 0; i < 18; i++) begin
      dbg_tag_o[i] = commit_ff[i];
    end
  end

endmodule
