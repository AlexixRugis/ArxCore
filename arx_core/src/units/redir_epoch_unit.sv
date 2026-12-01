// Redirect channel EX -> IF. Tags the redirect with a new epoch when it
// passes; the epoch is also broadcast to decode (no backpressure).
module redir_epoch_unit
  import arx_core_config_pkg::*;
(
    input logic clk,
    input logic arstn,

    input  logic                  up_valid_i,
    output logic                  up_ready_o,
    input  logic [ADDR_WIDTH-1:0] up_pc_i,
    input  logic [ADDR_WIDTH-1:0] up_src_pc_i,
    input  logic                  up_branch_taken_i,

    output logic                   down_valid_o,
    input  logic                   down_ready_i,
    output logic [ ADDR_WIDTH-1:0] down_pc_o,
    output logic [ ADDR_WIDTH-1:0] down_src_pc_o,
    output logic                   down_branch_taken_o,
    output logic [EPOCH_WIDTH-1:0] down_epoch_o,

    output logic                   redir_o,
    output logic [EPOCH_WIDTH-1:0] epoch_o
);

  logic [EPOCH_WIDTH-1:0] epoch_cnt_ff;
  logic [EPOCH_WIDTH-1:0] epoch_cnt_next;

  assign epoch_cnt_next = epoch_cnt_ff + 1'b1;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      epoch_cnt_ff <= '0;
    end else if (redir_o) begin
      epoch_cnt_ff <= epoch_cnt_next;
    end
  end

  assign down_valid_o        = up_valid_i;
  assign up_ready_o          = down_ready_i;
  assign down_pc_o           = up_pc_i;
  assign down_epoch_o        = epoch_cnt_next;
  assign down_src_pc_o       = up_src_pc_i;
  assign down_branch_taken_o = up_branch_taken_i;

  assign redir_o             = up_valid_i & down_ready_i;
  assign epoch_o             = epoch_cnt_next;

endmodule
