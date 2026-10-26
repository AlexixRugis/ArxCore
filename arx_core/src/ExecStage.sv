module ExecStage
  import arx_core_config_pkg::*,
         PipelineTypes::*,
         IALUTypes::*,
         BranchTypes::*;
(
    input logic clk,
    input logic arstn,

    // FROM ID STAGE
    input  logic   up_valid_i,
    output logic   up_ready_o,
    input  id2ex_t up_data_i,
    // -----------

    // TO MEM STAGE
    output logic    down_valid_o,
    input  logic    down_ready_i,
    output ex2mem_t down_data_o,
    // -----------

    // REDIRECT
    output logic            redir_o,
    output logic [XLEN-1:0] redir_pc_o,
    // -----------

    output logic busy_o
);

  // STAGE REGISTER

  logic   load;
  logic   fire;
  logic   valid;
  logic   stall;
  id2ex_t data_ff;

  pipe_stage_ctrl i_ctrl (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(up_valid_i),
      .up_ready_o(up_ready_o),

      .down_valid_o(down_valid_o),
      .down_ready_i(down_ready_i),

      .stall_i(stall),
      .flush_i(1'b0),

      .load_o (load),
      .fire_o (fire),
      .valid_o(valid)
  );

  always_ff @(posedge clk) begin
    if (load) begin
      data_ff <= up_data_i;
    end
  end

  // -----------

  // OPERANDS

  logic [XLEN-1:0] arg_1;
  logic [XLEN-1:0] arg_2;

  always_comb begin
    unique case (data_ff.arg_src_1)
      OP_SRC_RS1:  arg_1 = data_ff.rs1;
      OP_SRC_ZERO: arg_1 = '0;
      OP_SRC_PC:   arg_1 = data_ff.pc;
      default:     arg_1 = data_ff.rs1;
    endcase

    unique case (data_ff.arg_src_2)
      OP_SRC_RS2:  arg_2 = data_ff.rs2;
      OP_SRC_FOUR: arg_2 = XLEN'(4);
      OP_SRC_IMM:  arg_2 = data_ff.imm;
      default:     arg_2 = data_ff.rs2;
    endcase
  end

  // -----------

  // INTEGER ALU

  logic [XLEN-1:0] ialu_res;
  logic            ialu_branch_en;

  IALU #(
      .XLEN(XLEN)
  ) ialu (
      .arg_1    (arg_1),
      .arg_2    (arg_2),
      .opcode   (data_ff.alu_op),
      .res      (ialu_res),
      .branch_en(ialu_branch_en)
  );

  // -----------

  // MULDIV UNIT
  // Запрос в MDU выдаётся один раз на инструкцию, результат забирается
  // в такте передачи инструкции в MEM.

  logic            mdu_issued_ff;
  logic            mdu_valid_in;
  logic            mdu_ready_in;
  logic            mdu_valid_out;
  logic [XLEN-1:0] imdu_res;

  assign mdu_valid_in = valid & data_ff.mdu_en & ~mdu_issued_ff;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      mdu_issued_ff <= 1'b0;
    end else if (load) begin
      mdu_issued_ff <= 1'b0;
    end else if (mdu_valid_in & mdu_ready_in) begin
      mdu_issued_ff <= 1'b1;
    end
  end

  IMDU #(
      .XLEN(XLEN)
  ) imdu (
      .clk  (clk),
      .arstn(arstn),

      .valid_in(mdu_valid_in),
      .ready_in(mdu_ready_in),

      .arg_1_in (arg_1),
      .arg_2_in (arg_2),
      .opcode_in(data_ff.mdu_op),

      .res_out  (imdu_res),
      .valid_out(mdu_valid_out),
      .ready_out(valid & data_ff.mdu_en & down_ready_i)
  );

  assign stall = data_ff.mdu_en & ~mdu_valid_out;

  // -----------

  // OUT ASSIGNMENTS

  always_comb begin
    down_data_o.alu_res     = data_ff.mdu_en ? imdu_res : ialu_res;
    down_data_o.rs2         = data_ff.rs2;
    down_data_o.rd          = data_ff.rd;
    down_data_o.pc          = data_ff.pc;
    down_data_o.wb_type     = data_ff.wb_type;
    down_data_o.mem_op      = data_ff.mem_op;
    down_data_o.mem_op_type = data_ff.mem_op_type;
  end

  // JALR: младший бит цели обнуляется (RISC-V spec)
  logic [XLEN-1:0] redir_target;
  assign redir_target = (data_ff.pc_addr_type == BRANCH_REG_IMM ? data_ff.rs1 : data_ff.pc) + data_ff.imm;
  assign redir_pc_o   = {redir_target[XLEN-1:1], 1'b0};
  assign redir_o    = fire & (data_ff.alu_en & ialu_branch_en | data_ff.pc_jump_en);

  assign busy_o = valid;

  // -----------

endmodule
