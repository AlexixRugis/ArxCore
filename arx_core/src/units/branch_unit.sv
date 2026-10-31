// Actual next PC of an instruction and its check against the prediction.
module branch_unit
  import arx_core_config_pkg::*, branch_pkg::*;
(
    input logic                    cond_en_i,    // conditional branch, condition from ialu
    input logic                    cond_i,
    input logic                    jump_en_i,
    input branch_type_e            addr_type_i,
    input logic         [XLEN-1:0] pc_i,
    input logic         [XLEN-1:0] rs1_i,
    input logic         [XLEN-1:0] imm_i,
    input logic         [XLEN-1:0] pred_pc_i,

    output logic            taken_o,
    output logic            mispredict_o,
    output logic [XLEN-1:0] redir_pc_o
);

  logic [XLEN-1:0] target;

  // JALR clears bit 0 of the target
  assign target       = (addr_type_i == BRANCH_REG_IMM ? rs1_i : pc_i) + imm_i;
  assign taken_o      = cond_en_i & cond_i | jump_en_i;
  assign redir_pc_o   = taken_o ? {target[XLEN-1:1], 1'b0} : pc_i + XLEN'(4);
  assign mispredict_o = redir_pc_o != pred_pc_i;

endmodule
