module decode_stage
  import arx_core_config_pkg::*,
         pipeline_pkg::*,
         ialu_pkg::*,
         load_store_pkg::*,
         branch_pkg::*,
         instr_pkg::*;
(
    input logic clk,
    input logic arstn,

    // REDIR
    input logic redir_i,
    input logic [EPOCH_WIDTH-1:0] redir_epoch_i,
    // -----------

    // FROM FETCH STAGE: PC/EPOCH
    input  logic   up_valid_i,
    output logic   up_ready_o,
    input  if2id_t up_data_i,
    // -----------

    // FROM FETCH STAGE: INSTRUCTION (memory response for this entry)
    input  logic                  insn_valid_i,
    output logic                  insn_ready_o,
    input  logic [INSN_WIDTH-1:0] insn_i,
    // -----------

    // TO EXEC STAGE
    output logic   down_valid_o,
    input  logic   down_ready_i,
    output id2ex_t down_data_o,
    // -----------

    // FROM WRITE BACK
    input  reg_wb_t            reg_wb_i,
    // -----------
    output logic    [     2:0] dbg_used_regs_o[32],
    output logic    [XLEN-1:0] dbg_x_o        [18],

    output logic busy_o,
    output logic perf_stall_raw_o,
    output logic perf_stall_ex_o
);

  // STAGE REGISTER

  logic                            load;
  logic                            leave;
  logic                            fire;
  logic                            valid;
  logic                            stall;
  logic                            stale;
  logic                            ctrl_down_valid;

  logic          [EPOCH_WIDTH-1:0] epoch_ff;
  logic          [EPOCH_WIDTH-1:0] epoch_next;

  if2id_t                          data_ff;

  logic                            need_stall;
  logic                            reg_write_sync;
  instr_fields_t                   instr_fields;
  insn_ctrl_t                      ctrl;


  // The stage register holds pc/epoch; the instruction is decoded straight from
  // the memory response. A stale-epoch entry is not issued but still waits for
  // and pops its response to keep requests and responses paired.

  assign epoch_next = redir_i ? redir_epoch_i : epoch_ff;
  assign stale = data_ff.epoch != epoch_next;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      epoch_ff <= '0;
    end else begin
      epoch_ff <= epoch_next;
    end
  end

  assign stall = ~insn_valid_i | (~stale & need_stall);

  pipe_stage_ctrl i_ctrl (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(up_valid_i),
      .up_ready_o(up_ready_o),

      .down_valid_o(ctrl_down_valid),
      .down_ready_i(stale | down_ready_i),

      .stall_i(stall),
      .flush_i(1'b0),

      .load_o (load),
      .fire_o (leave),
      .valid_o(valid)
  );

  assign down_valid_o = ctrl_down_valid & ~stale;
  assign fire         = down_valid_o & down_ready_i;
  assign insn_ready_o = leave;

  always_ff @(posedge clk) begin
    if (load) begin
      data_ff <= up_data_i;
    end
  end

  // -----------

  // INSN DECODER

  insn_decoder i_insn_decoder (
      .insn_i  (insn_i),
      .fields_o(instr_fields)
  );

  ctrl_decoder i_ctrl_decoder (
      .fields_i(instr_fields),
      .ctrl_o  (ctrl)
  );

  // -----------

  // REGISTER FILE

  reg_file #(
      .XLEN(XLEN)
  ) i_reg_file (
      .clk  (clk),
      .arstn(arstn),

      .rs_1 (instr_fields.rs_1),
      .out_1(down_data_o.rs1),
      .rs_2 (instr_fields.rs_2),
      .out_2(down_data_o.rs2),

      .rd(reg_wb_i.rd),
      .write_en(reg_wb_i.we),
      .write_data(reg_wb_i.data),

      .dbg_x(dbg_x_o)
  );

  // SCOREBOARD

  assign reg_write_sync = fire & (ctrl.wb_type != WB_NONE);

  scoreboard i_scoreboard (
      .clk  (clk),
      .arstn(arstn),

      .rs_1_en_i(ctrl.rs1_used),
      .rs_1_i(instr_fields.rs_1),
      .rs_2_en_i(ctrl.rs2_used),
      .rs_2_i(instr_fields.rs_2),
      .busy_o(need_stall),

      .issue_i   (reg_write_sync),
      .issue_rd_i(instr_fields.rd),

      .wb_i   (reg_wb_i.we),
      .wb_rd_i(reg_wb_i.rd),

      .dbg_used_regs_o(dbg_used_regs_o)
  );

  // -----------

  // OUT ASSIGNMENTS

  assign down_data_o.imm          = ctrl.imm;
  assign down_data_o.rd           = instr_fields.rd;
  assign down_data_o.pc           = data_ff.pc;
  assign down_data_o.epoch        = data_ff.epoch;
  assign down_data_o.wb_type      = ctrl.wb_type;
  assign down_data_o.mem_op       = ctrl.mem_op;
  assign down_data_o.mem_op_type  = ctrl.mem_op_type;
  assign down_data_o.pc_jump_en   = ctrl.pc_jump_en;
  assign down_data_o.pc_addr_type = ctrl.pc_addr_type;
  assign down_data_o.alu_op       = ctrl.alu_op;
  assign down_data_o.arg_src_1    = ctrl.arg_src_1;
  assign down_data_o.arg_src_2    = ctrl.arg_src_2;
  assign down_data_o.mdu_op       = ctrl.mdu_op;
  assign down_data_o.alu_en       = ctrl.alu_en;
  assign down_data_o.mdu_en       = ctrl.mdu_en;

  assign busy_o                   = valid;

  // Instruction ready to issue: valid, current epoch, response present
  logic issue_ready;
  assign issue_ready      = valid & ~stale & insn_valid_i;
  assign perf_stall_raw_o = issue_ready & need_stall;
  assign perf_stall_ex_o  = issue_ready & ~need_stall & ~down_ready_i;

  // -----------

endmodule
