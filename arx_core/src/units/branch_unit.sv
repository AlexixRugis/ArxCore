// Redirect decision and target for branches and jumps.
module branch_unit
  import arx_core_config_pkg::*, branch_pkg::*;
(
    input logic                    fire_i,
    input logic                    cond_en_i,    // conditional branch, condition from ialu
    input logic                    cond_i,
    input logic                    jump_en_i,
    input branch_type_e            addr_type_i,
    input logic         [XLEN-1:0] pc_i,
    input logic         [XLEN-1:0] rs1_i,
    input logic         [XLEN-1:0] imm_i,

    output logic            redir_o,
    output logic [XLEN-1:0] redir_pc_o
);

  logic [XLEN-1:0] target;

  // JALR clears bit 0 of the target
  assign target     = (addr_type_i == BRANCH_REG_IMM ? rs1_i : pc_i) + imm_i;
  assign redir_pc_o = {target[XLEN-1:1], 1'b0};
  assign redir_o    = fire_i & (cond_en_i & cond_i | jump_en_i);

endmodule
