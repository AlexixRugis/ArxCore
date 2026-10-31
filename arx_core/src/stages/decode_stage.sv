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
    input reg_wb_t reg_wb_i,
    // -----------

    // PHYSICAL REGISTERS
    output logic [PREG_WIDTH-1:0] rs_1_tag_o,
    input  logic [      XLEN-1:0] rs_1_data_i,
    input  logic                  rs_1_ready_i,
    output logic [PREG_WIDTH-1:0] rs_2_tag_o,
    input  logic [      XLEN-1:0] rs_2_data_i,
    input  logic                  rs_2_ready_i,

    output logic                  alloc_o,
    output logic [PREG_WIDTH-1:0] alloc_tag_o,
    // -----------

    output logic [PREG_WIDTH-1:0] dbg_tag_o[18],

    output logic busy_o,
    output logic perf_stall_raw_o,
    output logic perf_stall_ex_o
);

  // STAGE REGISTER

  logic                            load;
  logic                            fire;
  logic                            valid;
  logic                            stale;

  logic                            stage_valid;
  logic                            stage_ready;
  logic                            entry_valid;
  logic                            entry_ready;
  logic          [            1:0] route_valid;
  logic          [            1:0] route_ready;

  logic          [EPOCH_WIDTH-1:0] epoch_ff;
  logic          [EPOCH_WIDTH-1:0] epoch_next;

  if2id_t                          data_ff;

  logic                            need_stall;
  logic                            writes_rd;
  logic                            tag_valid;
  logic                            old_tag_ready;
  instr_fields_t                   instr_fields;
  insn_ctrl_t                      ctrl;

  // The stage register holds pc/epoch; the instruction is decoded straight from
  // the memory response:
  //   {pc, epoch} + insn -> join -> demux by epoch -> stale: sink
  //                                                -> current: join with
  //                                                   operands ready and a free
  //                                                   tag (if it writes rd) -> EX
  // A stale entry still pops its response to keep requests and responses paired.

  assign epoch_next = redir_i ? redir_epoch_i : epoch_ff;
  assign stale = data_ff.epoch != epoch_next;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      epoch_ff <= '0;
    end else begin
      epoch_ff <= epoch_next;
    end
  end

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

  // ENTRY: pc/epoch joined with its memory response

  el_join #(
      .N(2)
  ) i_entry_join (
      .up_valid_i({insn_valid_i, stage_valid}),
      .up_ready_o({insn_ready_o, stage_ready}),
      .en_i      (2'b11),

      .down_valid_o(entry_valid),
      .down_ready_i(entry_ready)
  );

  // Output 0: stale entry, dropped; output 1: issue
  el_demux #(
      .N(2)
  ) i_route (
      .up_valid_i(entry_valid),
      .up_ready_o(entry_ready),
      .sel_i     (~stale),

      .down_valid_o(route_valid),
      .down_ready_i(route_ready)
  );

  assign route_ready[0] = 1'b1;

  // Issue waits for the source operands and takes a free tag for rd
  logic [2:0] issue_ready;

  el_join #(
      .N(3)
  ) i_issue_join (
      .up_valid_i({tag_valid, ~need_stall, route_valid[1]}),
      .up_ready_o(issue_ready),
      .en_i      ({writes_rd, 2'b11}),

      .down_valid_o(down_valid_o),
      .down_ready_i(down_ready_i)
  );

  assign route_ready[1] = issue_ready[0];
  assign fire           = down_valid_o & down_ready_i;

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

  // RENAME

  assign writes_rd = ctrl.wb_type != WB_NONE;
  assign alloc_o = issue_ready[2];
  assign need_stall = (ctrl.rs1_used & ~rs_1_ready_i) | (ctrl.rs2_used & ~rs_2_ready_i);

  rename_table i_rename_table (
      .clk  (clk),
      .arstn(arstn),

      .rs_1_i    (instr_fields.rs_1),
      .rs_1_tag_o(rs_1_tag_o),
      .rs_2_i    (instr_fields.rs_2),
      .rs_2_tag_o(rs_2_tag_o),

      .rename_i (alloc_o),
      .rd_i     (instr_fields.rd),
      .new_tag_i(alloc_tag_o),
      .old_tag_o(down_data_o.rd_old_tag),

      .commit_i    (reg_wb_i.we),
      .commit_rd_i (reg_wb_i.rd),
      .commit_tag_i(reg_wb_i.rd_tag),

      .dbg_tag_o(dbg_tag_o)
  );

  free_list i_free_list (
      .clk  (clk),
      .arstn(arstn),

      .alloc_valid_o(tag_valid),
      .alloc_ready_i(alloc_o),
      .alloc_tag_o  (alloc_tag_o),

      .free_valid_i(reg_wb_i.we),
      .free_ready_o(old_tag_ready),
      .free_tag_i  (reg_wb_i.rd_old_tag)
  );

  // -----------

  // OUT ASSIGNMENTS

  assign down_data_o.rs1          = rs_1_data_i;
  assign down_data_o.rs2          = rs_2_data_i;
  assign down_data_o.imm          = ctrl.imm;
  assign down_data_o.rd           = instr_fields.rd;
  assign down_data_o.rd_tag       = alloc_tag_o;
  assign down_data_o.pc           = data_ff.pc;
  assign down_data_o.pred_pc      = data_ff.pred_pc;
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

  assign perf_stall_raw_o         = route_valid[1] & need_stall;
  assign perf_stall_ex_o          = route_valid[1] & ~need_stall & ~down_ready_i;

  // -----------

endmodule
