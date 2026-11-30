// EX operand select.
module operand_mux
  import arx_core_config_pkg::*, ialu_pkg::*;
(
    input alu_src1_e            src_1_i,
    input alu_src2_e            src_2_i,
    input logic      [XLEN-1:0] rs1_i,
    input logic      [XLEN-1:0] rs2_i,
    input logic      [XLEN-1:0] pc_i,
    input logic      [XLEN-1:0] imm_i,

    output logic [XLEN-1:0] arg_1_o,
    output logic [XLEN-1:0] arg_2_o
);

  always_comb begin
    unique case (src_1_i)
      OP_SRC_RS1:  arg_1_o = rs1_i;
      OP_SRC_ZERO: arg_1_o = '0;
      OP_SRC_PC:   arg_1_o = pc_i;
      default:     arg_1_o = rs1_i;
    endcase

    unique case (src_2_i)
      OP_SRC_RS2:  arg_2_o = rs2_i;
      OP_SRC_FOUR: arg_2_o = XLEN'(4);
      OP_SRC_IMM:  arg_2_o = imm_i;
      default:     arg_2_o = rs2_i;
    endcase
  end

endmodule
