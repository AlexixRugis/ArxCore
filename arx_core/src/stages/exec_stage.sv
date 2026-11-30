module exec_stage
  import arx_core_config_pkg::*, pipeline_pkg::*, instr_pkg::*;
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
    output logic            redir_valid_o,
    input  logic            redir_ready_i,
    output logic [XLEN-1:0] redir_pc_o,
    // -----------

    // PHYSICAL REGISTERS
    output logic [PREG_WIDTH-1:0] rs_1_tag_o,
    input  logic [      XLEN-1:0] rs_1_data_i,
    input  logic                  rs_1_ready_i,
    output logic [PREG_WIDTH-1:0] rs_2_tag_o,
    input  logic [      XLEN-1:0] rs_2_data_i,
    input  logic                  rs_2_ready_i,
    output logic                  wr_en_o,
    output logic [PREG_WIDTH-1:0] wr_tag_o,
    output logic [      XLEN-1:0] wr_data_o,
    // -----------

    // BTB UPDATE
    output logic            btb_upd_valid_o,
    input  logic            btb_upd_ready_i,
    output logic [XLEN-1:0] btb_upd_pc_o,
    output logic            btb_upd_taken_o,
    // -----------

    output logic busy_o,
    output logic stall_o,
    output logic stall_operands_o
);

  // STAGE REGISTER

  logic   load;
  logic   valid;
  logic   stage_valid;
  logic   stage_ready;
  id2ex_t data_ff;

  el_buf i_buf (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(up_valid_i),
      .up_ready_o(up_ready_o),

      .down_valid_o(stage_valid),
      .down_ready_i(stage_ready),

      .load_o (load),
      .valid_o(valid)
  );

  always_ff @(posedge clk) begin
    if (load) begin
      data_ff <= up_data_i;
    end
  end

  // -----------

  // OPERANDS: the instruction waits here until the source registers are written.
  // A tag read by it stays valid: it is freed only after a younger write commits.

  logic [1:0] operands_ready;
  logic       operands_valid;
  logic       exec_valid;
  logic       exec_ready;

  assign rs_1_tag_o     = data_ff.rs1_tag;
  assign rs_2_tag_o     = data_ff.rs2_tag;
  assign operands_valid = (~data_ff.rs1_used | rs_1_ready_i) & (~data_ff.rs2_used | rs_2_ready_i);

  el_join #(
      .N(2)
  ) i_operands_join (
      .up_valid_i({operands_valid, stage_valid}),
      .up_ready_o(operands_ready),
      .en_i      (2'b11),

      .down_valid_o(exec_valid),
      .down_ready_i(exec_ready)
  );

  assign stage_ready = operands_ready[0];

  logic [XLEN-1:0] arg_1;
  logic [XLEN-1:0] arg_2;

  operand_mux i_operand_mux (
      .src_1_i(data_ff.arg_src_1),
      .src_2_i(data_ff.arg_src_2),
      .rs1_i  (rs_1_data_i),
      .rs2_i  (rs_2_data_i),
      .pc_i   (data_ff.pc),
      .imm_i  (data_ff.imm),
      .arg_1_o(arg_1),
      .arg_2_o(arg_2)
  );

  // -----------

  // INTEGER ALU

  logic [XLEN-1:0] ialu_res;
  logic            ialu_branch_en;

  ialu #(
      .XLEN(XLEN)
  ) i_ialu (
      .arg_1    (arg_1),
      .arg_2    (arg_2),
      .opcode   (data_ff.alu_op),
      .res      (ialu_res),
      .branch_en(ialu_branch_en)
  );

  // -----------

  // MULDIV UNIT
  //   stage -> fork -> MDU request (MDU ops only)
  //                 -> pass -> join with MDU result (MDU ops only) -> MEM

  logic [     1:0] fork_valid;
  logic [     1:0] fork_ready;
  logic [     1:0] join_ready;
  logic            res_valid;
  logic            res_ready;
  logic            mdu_valid_out;
  logic [XLEN-1:0] imdu_res;

  el_fork #(
      .N(2)
  ) i_fork (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(exec_valid),
      .up_ready_o(exec_ready),
      .en_i      ({data_ff.mdu_en, 1'b1}),

      .down_valid_o(fork_valid),
      .down_ready_i(fork_ready)
  );

  imdu #(
      .XLEN(XLEN)
  ) i_imdu (
      .clk  (clk),
      .arstn(arstn),

      .valid_in(fork_valid[1]),
      .ready_in(fork_ready[1]),

      .arg_1_in (arg_1),
      .arg_2_in (arg_2),
      .opcode_in(data_ff.mdu_op),

      .res_out  (imdu_res),
      .valid_out(mdu_valid_out),
      .ready_out(join_ready[1])
  );

  el_join #(
      .N(2)
  ) i_join (
      .up_valid_i({mdu_valid_out, fork_valid[0]}),
      .up_ready_o(join_ready),
      .en_i      ({data_ff.mdu_en, 1'b1}),

      .down_valid_o(res_valid),
      .down_ready_i(res_ready)
  );

  assign fork_ready[0] = join_ready[0];

  // -----------

  // OUT ASSIGNMENTS

  always_comb begin
    down_data_o.alu_res     = data_ff.mdu_en ? imdu_res : ialu_res;
    down_data_o.rs2         = rs_2_data_i;
    down_data_o.rd          = data_ff.rd;
    down_data_o.rd_tag      = data_ff.rd_tag;
    down_data_o.rd_old_tag  = data_ff.rd_old_tag;
    down_data_o.pc          = data_ff.pc;
    down_data_o.wb_type     = data_ff.wb_type;
    down_data_o.mem_op      = data_ff.mem_op;
    down_data_o.mem_op_type = data_ff.mem_op_type;
  end

  // -----------

  // BRANCH UNIT
  // The result goes to MEM; a mispredicted next PC also sends a redirect and
  // corrects the BTB. All outputs fire independently.

  logic mispredict;

  branch_unit i_branch_unit (
      .cond_en_i   (data_ff.alu_en),
      .cond_i      (ialu_branch_en),
      .jump_en_i   (data_ff.pc_jump_en),
      .addr_type_i (data_ff.pc_addr_type),
      .pc_i        (data_ff.pc),
      .rs1_i       (rs_1_data_i),
      .imm_i       (data_ff.imm),
      .pred_pc_i   (data_ff.pred_pc),
      .taken_o     (btb_upd_taken_o),
      .mispredict_o(mispredict),
      .redir_pc_o  (redir_pc_o)
  );

  assign btb_upd_pc_o = data_ff.pc;

  el_fork #(
      .N(3)
  ) i_out_fork (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(res_valid),
      .up_ready_o(res_ready),
      .en_i      ({mispredict, mispredict, 1'b1}),

      .down_valid_o({btb_upd_valid_o, redir_valid_o, down_valid_o}),
      .down_ready_i({btb_upd_ready_i, redir_ready_i, down_ready_i})
  );

  assign busy_o = valid;
  assign stall_o = valid & operands_valid & data_ff.mdu_en & ~mdu_valid_out;
  assign stall_operands_o = stage_valid & ~operands_valid;

  assign wr_en_o = down_valid_o & down_ready_i & (data_ff.wb_type == WB_EX_RES);
  assign wr_tag_o = data_ff.rd_tag;
  assign wr_data_o = down_data_o.alu_res;

  // -----------

endmodule
