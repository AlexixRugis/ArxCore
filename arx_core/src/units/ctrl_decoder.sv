// Instruction fields -> control signals.
// rs*_used mark the source registers the instruction reads (for the scoreboard);
// a write to x0 is decoded as no writeback.
module ctrl_decoder
  import pipeline_pkg::*, ialu_pkg::*, load_store_pkg::*, branch_pkg::*, instr_pkg::*;
(
    input  instr_fields_t fields_i,
    output insn_ctrl_t    ctrl_o
);

  always_comb begin
    ctrl_o.rs1_used = 1'b0;
    ctrl_o.rs2_used = 1'b0;

    ctrl_o.imm = '0;
    ctrl_o.wb_type = WB_NONE;

    ctrl_o.mem_op = 1'b0;
    ctrl_o.mem_op_type = LOAD_WORD;

    ctrl_o.pc_jump_en = 1'b0;
    ctrl_o.pc_addr_type = BRANCH_PC_IMM;

    ctrl_o.alu_op = IALU_ADD;
    ctrl_o.arg_src_1 = OP_SRC_RS1;
    ctrl_o.arg_src_2 = OP_SRC_RS2;

    ctrl_o.mdu_op = IMDU_MUL;

    ctrl_o.alu_en = 1'b0;
    ctrl_o.mdu_en = 1'b0;

    case (fields_i.opcode)
      OPC_OP: begin
        ctrl_o.rs1_used  = 1'b1;
        ctrl_o.rs2_used  = 1'b1;
        ctrl_o.wb_type   = WB_EX_RES;
        ctrl_o.arg_src_1 = OP_SRC_RS1;
        ctrl_o.arg_src_2 = OP_SRC_RS2;

        if (fields_i.funct_7 == 7'h01) begin
          ctrl_o.alu_en = 1'b0;
          ctrl_o.mdu_en = 1'b1;
        end else begin
          ctrl_o.alu_en = 1'b1;
          ctrl_o.mdu_en = 1'b0;
        end

        unique case ({
          fields_i.funct_3, fields_i.funct_7
        })
          {3'h0, 7'h00} : ctrl_o.alu_op = IALU_ADD;
          {3'h0, 7'h20} : ctrl_o.alu_op = IALU_SUB;
          {3'h4, 7'h00} : ctrl_o.alu_op = IALU_XOR;
          {3'h6, 7'h00} : ctrl_o.alu_op = IALU_OR;
          {3'h7, 7'h00} : ctrl_o.alu_op = IALU_AND;
          {3'h1, 7'h00} : ctrl_o.alu_op = IALU_SLL;
          {3'h5, 7'h00} : ctrl_o.alu_op = IALU_SRL;
          {3'h5, 7'h20} : ctrl_o.alu_op = IALU_SRA;
          {3'h2, 7'h00} : ctrl_o.alu_op = IALU_SLT;
          {3'h3, 7'h00} : ctrl_o.alu_op = IALU_SLTU;

          {3'h0, 7'h01} : ctrl_o.mdu_op = IMDU_MUL;
          {3'h1, 7'h01} : ctrl_o.mdu_op = IMDU_MULH;
          {3'h2, 7'h01} : ctrl_o.mdu_op = IMDU_MULHSU;
          {3'h3, 7'h01} : ctrl_o.mdu_op = IMDU_MULHU;
          {3'h4, 7'h01} : ctrl_o.mdu_op = IMDU_DIV;
          {3'h5, 7'h01} : ctrl_o.mdu_op = IMDU_DIVU;
          {3'h6, 7'h01} : ctrl_o.mdu_op = IMDU_REM;
          {3'h7, 7'h01} : ctrl_o.mdu_op = IMDU_REMU;
        endcase
      end
      OPC_OP_IMM: begin
        ctrl_o.rs1_used = 1'b1;
        ctrl_o.wb_type = WB_EX_RES;
        ctrl_o.alu_en = 1'b1;
        ctrl_o.arg_src_1 = OP_SRC_RS1;
        ctrl_o.arg_src_2 = OP_SRC_IMM;
        ctrl_o.imm = fields_i.imm_i;

        unique case (fields_i.funct_3)
          3'h0: ctrl_o.alu_op = IALU_ADD;
          3'h4: ctrl_o.alu_op = IALU_XOR;
          3'h6: ctrl_o.alu_op = IALU_OR;
          3'h7: ctrl_o.alu_op = IALU_AND;
          3'h1: begin
            ctrl_o.imm = {27'b0, fields_i.imm_i[4:0]};
            ctrl_o.alu_op = IALU_SLL;
          end
          3'h5: begin
            ctrl_o.imm = {27'b0, fields_i.imm_i[4:0]};
            ctrl_o.alu_op = fields_i.funct_7 === 7'h00 ? IALU_SRL : IALU_SRA;
          end
          3'h2: ctrl_o.alu_op = IALU_SLT;
          3'h3: ctrl_o.alu_op = IALU_SLTU;
        endcase
      end
      OPC_LOAD: begin
        ctrl_o.rs1_used = 1'b1;
        ctrl_o.wb_type = WB_MEM_RES;

        ctrl_o.alu_en = 1'b1;
        ctrl_o.arg_src_1 = OP_SRC_RS1;
        ctrl_o.arg_src_2 = OP_SRC_IMM;
        ctrl_o.alu_op = IALU_ADD;
        ctrl_o.imm = fields_i.imm_i;

        ctrl_o.mem_op = 1'b1;
        unique case (fields_i.funct_3)
          3'h0: ctrl_o.mem_op_type = LOAD_BYTE;
          3'h1: ctrl_o.mem_op_type = LOAD_HALFWORD;
          3'h2: ctrl_o.mem_op_type = LOAD_WORD;
          3'h4: ctrl_o.mem_op_type = LOAD_BYTE_UNSIGNED;
          3'h5: ctrl_o.mem_op_type = LOAD_HALFWORD_UNSIGNED;
        endcase
      end
      OPC_STORE: begin
        ctrl_o.rs1_used = 1'b1;
        ctrl_o.rs2_used = 1'b1;
        ctrl_o.alu_en = 1'b1;
        ctrl_o.arg_src_1 = OP_SRC_RS1;
        ctrl_o.arg_src_2 = OP_SRC_IMM;
        ctrl_o.alu_op = IALU_ADD;
        ctrl_o.imm = fields_i.imm_s;

        ctrl_o.mem_op = 1'b1;
        unique case (fields_i.funct_3)
          3'h0: ctrl_o.mem_op_type = STORE_BYTE;
          3'h1: ctrl_o.mem_op_type = STORE_HALFWORD;
          3'h2: ctrl_o.mem_op_type = STORE_WORD;
        endcase
      end
      OPC_BRANCH: begin
        ctrl_o.rs1_used = 1'b1;
        ctrl_o.rs2_used = 1'b1;
        ctrl_o.pc_addr_type = BRANCH_PC_IMM;

        ctrl_o.alu_en = 1'b1;
        ctrl_o.arg_src_1 = OP_SRC_RS1;
        ctrl_o.arg_src_2 = OP_SRC_RS2;
        ctrl_o.imm = fields_i.imm_b;

        unique case (fields_i.funct_3)
          3'h0: ctrl_o.alu_op = IALU_EQ;
          3'h1: ctrl_o.alu_op = IALU_NEQ;
          3'h4: ctrl_o.alu_op = IALU_LT;
          3'h5: ctrl_o.alu_op = IALU_GE;
          3'h6: ctrl_o.alu_op = IALU_LTU;
          3'h7: ctrl_o.alu_op = IALU_GEU;
        endcase
      end
      OPC_JAL: begin
        ctrl_o.alu_en = 1'b1;
        ctrl_o.pc_jump_en = 1'b1;
        ctrl_o.pc_addr_type = BRANCH_PC_IMM;
        ctrl_o.imm = fields_i.imm_j;

        ctrl_o.wb_type = WB_EX_RES;
        ctrl_o.arg_src_1 = OP_SRC_PC;
        ctrl_o.arg_src_2 = OP_SRC_FOUR;
        ctrl_o.alu_op = IALU_ADD;
      end
      OPC_JALR: begin
        ctrl_o.rs1_used = 1'b1;
        ctrl_o.pc_jump_en = 1'b1;
        ctrl_o.pc_addr_type = BRANCH_REG_IMM;
        ctrl_o.imm = fields_i.imm_i;

        ctrl_o.wb_type = WB_EX_RES;
        ctrl_o.alu_en = 1'b1;
        ctrl_o.arg_src_1 = OP_SRC_PC;
        ctrl_o.arg_src_2 = OP_SRC_FOUR;
        ctrl_o.alu_op = IALU_ADD;
      end
      OPC_LUI: begin
        ctrl_o.wb_type = WB_EX_RES;
        ctrl_o.alu_en = 1'b1;
        ctrl_o.arg_src_1 = OP_SRC_ZERO;
        ctrl_o.arg_src_2 = OP_SRC_IMM;
        ctrl_o.alu_op = IALU_ADD;
        ctrl_o.imm = fields_i.imm_u;
      end
      OPC_AUIPC: begin
        ctrl_o.wb_type = WB_EX_RES;
        ctrl_o.alu_en = 1'b1;
        ctrl_o.arg_src_1 = OP_SRC_PC;
        ctrl_o.arg_src_2 = OP_SRC_IMM;
        ctrl_o.alu_op = IALU_ADD;
        ctrl_o.imm = fields_i.imm_u;
      end
      default: begin
        ctrl_o.alu_en = 1'b1;
      end
    endcase

    if (fields_i.rd == '0) begin
      ctrl_o.wb_type = WB_NONE;
    end
  end

endmodule
