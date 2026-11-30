module arx_core
  import arx_core_config_pkg::*, pipeline_pkg::*;
(
    input logic clk,
    input logic arstn,

    mem_req_if.master rom_req,
    mem_resp_if.slave rom_resp,

    mem_req_if.master ram_req,
    mem_resp_if.slave ram_resp,

    input  logic halt_req,
    input  logic resume_req,
    output logic halted,

    output logic      [XLEN-1:0] dbg_x     [18],
    output dbg_pipe_t            dbg_pipe,
    output commit_t              dbg_commit,
    output perf_t                dbg_perf
);

  logic fetch_en;

  logic all_busy;
  logic if_busy;
  logic id_busy;
  logic ex_busy;
  logic mem_busy;
  logic wb_busy;

  logic id_stall;
  logic ex_stall_operands;
  logic ex_stall;
  logic mem_stall;
  logic wb_stall;

  logic if2id_valid;
  logic if2id_ready;
  logic if2id_insn_valid;
  logic if2id_insn_ready;
  logic [INSN_WIDTH-1:0] if2id_insn;
  logic id2ex_valid;
  logic id2ex_ready;
  logic ex2mem_valid;
  logic ex2mem_ready;
  logic mem2wb_valid;
  logic mem2wb_ready;

  // Redirect channel EX -> epoch unit -> IF; the new epoch is also
  // broadcast to decode
  logic redir_ex_valid;
  logic redir_ex_ready;
  logic [ADDR_WIDTH-1:0] redir_ex_pc;

  logic redir_if_valid;
  logic redir_if_ready;
  logic [ADDR_WIDTH-1:0] redir_if_pc;
  logic [EPOCH_WIDTH-1:0] redir_if_epoch;

  logic redirect;
  logic [EPOCH_WIDTH-1:0] redirect_epoch;

  // BTB update channel EX -> IF; the target is the redirect PC
  logic btb_upd_valid;
  logic btb_upd_ready;
  logic [ADDR_WIDTH-1:0] btb_upd_pc;
  logic btb_upd_taken;

  redir_epoch_unit i_redir_epoch_unit (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(redir_ex_valid),
      .up_ready_o(redir_ex_ready),
      .up_pc_i   (redir_ex_pc),

      .down_valid_o(redir_if_valid),
      .down_ready_i(redir_if_ready),
      .down_pc_o   (redir_if_pc),
      .down_epoch_o(redir_if_epoch),

      .redir_o(redirect),
      .epoch_o(redirect_epoch)
  );

  // FETCH STAGE

  if2id_t if2id_data;

  fetch_stage i_fetch (
      .clk  (clk),
      .arstn(arstn),

      .fetch_en_i(fetch_en),

      // MEMORY INTERFACE
      .mem_req (rom_req),
      .mem_resp(rom_resp),
      // -----------------

      // REDIRECT CHANNEL
      .redir_valid_i(redir_if_valid),
      .redir_ready_o(redir_if_ready),
      .redir_pc_i   (redir_if_pc),
      .redir_epoch_i(redir_if_epoch),
      // -----------------

      // BTB UPDATE CHANNEL
      .btb_upd_valid_i (btb_upd_valid),
      .btb_upd_ready_o (btb_upd_ready),
      .btb_upd_pc_i    (btb_upd_pc),
      .btb_upd_target_i(redir_ex_pc),
      .btb_upd_taken_i (btb_upd_taken),
      // -----------------

      // OUT DATA
      .down_valid_o(if2id_valid),
      .down_ready_i(if2id_ready),
      .down_data_o (if2id_data),

      .insn_valid_o(if2id_insn_valid),
      .insn_ready_i(if2id_insn_ready),
      .insn_o      (if2id_insn),
      // -----------------

      .pc_dbg_o(dbg_pipe.pc_if),
      .busy_o  (if_busy)
  );

  // -----------

  id2ex_t id2ex_data;
  assign dbg_pipe.pc_id = id2ex_data.pc;

  reg_wb_t                  reg_wb;

  logic    [PREG_WIDTH-1:0] rs_1_tag;
  logic    [      XLEN-1:0] rs_1_data;
  logic                     rs_1_ready;
  logic    [PREG_WIDTH-1:0] rs_2_tag;
  logic    [      XLEN-1:0] rs_2_data;
  logic                     rs_2_ready;
  logic                     ex_wr_en;
  logic    [PREG_WIDTH-1:0] ex_wr_tag;
  logic    [      XLEN-1:0] ex_wr_data;
  logic                     alloc;
  logic    [PREG_WIDTH-1:0] alloc_tag;
  logic    [PREG_WIDTH-1:0] dbg_tag    [18];

  phys_reg_file i_phys_reg_file (
      .clk  (clk),
      .arstn(arstn),

      .rs_1_tag_i  (rs_1_tag),
      .rs_1_data_o (rs_1_data),
      .rs_1_ready_o(rs_1_ready),
      .rs_2_tag_i  (rs_2_tag),
      .rs_2_data_o (rs_2_data),
      .rs_2_ready_o(rs_2_ready),

      .alloc_i    (alloc),
      .alloc_tag_i(alloc_tag),

      .ex_wr_en_i  (ex_wr_en),
      .ex_wr_tag_i (ex_wr_tag),
      .ex_wr_data_i(ex_wr_data),

      .wb_wr_en_i  (reg_wb.we & reg_wb.is_load),
      .wb_wr_tag_i (reg_wb.rd_tag),
      .wb_wr_data_i(reg_wb.data),

      .dbg_tag_i(dbg_tag),
      .dbg_x_o  (dbg_x)
  );

  decode_stage i_decode (
      .clk  (clk),
      .arstn(arstn),

      .redir_i(redirect),
      .redir_epoch_i(redirect_epoch),

      .up_valid_i(if2id_valid),
      .up_ready_o(if2id_ready),
      .up_data_i (if2id_data),

      .insn_valid_i(if2id_insn_valid),
      .insn_ready_o(if2id_insn_ready),
      .insn_i      (if2id_insn),

      .down_valid_o(id2ex_valid),
      .down_ready_i(id2ex_ready),
      .down_data_o (id2ex_data),

      .reg_wb_i(reg_wb),

      .alloc_o    (alloc),
      .alloc_tag_o(alloc_tag),

      .dbg_tag_o(dbg_tag),

      .busy_o(id_busy),
      .perf_stall_o(id_stall)
  );

  // EXECUTE STAGE

  ex2mem_t ex2mem_data;
  assign dbg_pipe.pc_ex = ex2mem_data.pc;

  exec_stage i_exec (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(id2ex_valid),
      .up_ready_o(id2ex_ready),
      .up_data_i (id2ex_data),

      .down_valid_o(ex2mem_valid),
      .down_ready_i(ex2mem_ready),
      .down_data_o (ex2mem_data),

      .redir_valid_o(redir_ex_valid),
      .redir_ready_i(redir_ex_ready),
      .redir_pc_o   (redir_ex_pc),

      .rs_1_tag_o  (rs_1_tag),
      .rs_1_data_i (rs_1_data),
      .rs_1_ready_i(rs_1_ready),
      .rs_2_tag_o  (rs_2_tag),
      .rs_2_data_i (rs_2_data),
      .rs_2_ready_i(rs_2_ready),

      .wr_en_o  (ex_wr_en),
      .wr_tag_o (ex_wr_tag),
      .wr_data_o(ex_wr_data),

      .btb_upd_valid_o(btb_upd_valid),
      .btb_upd_ready_i(btb_upd_ready),
      .btb_upd_pc_o   (btb_upd_pc),
      .btb_upd_taken_o(btb_upd_taken),

      .busy_o(ex_busy),
      .stall_o(ex_stall),
      .stall_operands_o(ex_stall_operands)
  );

  // MEMORY STAGE

  mem2wb_t mem2wb_data;
  assign dbg_pipe.pc_mem = mem2wb_data.pc;

  mem_stage i_mem (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(ex2mem_valid),
      .up_ready_o(ex2mem_ready),
      .up_data_i (ex2mem_data),

      .down_valid_o(mem2wb_valid),
      .down_ready_i(mem2wb_ready),
      .down_data_o (mem2wb_data),

      .mem_req(ram_req),

      .busy_o (mem_busy),
      .stall_o(mem_stall)
  );

  // WRITEBACK STAGE

  writeback_stage i_writeback (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(mem2wb_valid),
      .up_ready_o(mem2wb_ready),
      .up_data_i (mem2wb_data),

      .reg_wb_o(reg_wb),

      .mem_resp(ram_resp),

      .pc_o(dbg_pipe.pc_wb),
      .commit_o(dbg_commit),

      .busy_o (wb_busy),
      .stall_o(wb_stall)
  );

  // HALT controls

  assign all_busy = if_busy | id_busy | ex_busy | mem_busy | wb_busy;

  halt_ctrl i_halt_ctrl (
      .clk  (clk),
      .arstn(arstn),

      .halt_i  (halt_req),
      .resume_i(resume_req),
      .busy_i  (all_busy),

      .fetch_en_o(fetch_en),
      .halted_o  (halted)
  );

  // PERFORMANCE EVENTS

  logic id_issue;
  assign id_issue                = id2ex_valid & id2ex_ready;

  assign dbg_perf.issue          = id_issue;
  assign dbg_perf.stall_raw      = ex_stall_operands;
  assign dbg_perf.stall_ex       = id_stall & ~ex_stall_operands;
  assign dbg_perf.stall_frontend = ~(id_issue | id_stall | ex_stall_operands);
  assign dbg_perf.commit         = dbg_commit.valid;
  assign dbg_perf.redirect       = redirect;
  assign dbg_perf.mdu_wait       = ex_stall;
  assign dbg_perf.mem_wait       = mem_stall;
  assign dbg_perf.wb_wait        = wb_stall;

  assign dbg_pipe.vld_if         = if_busy;
  assign dbg_pipe.vld_id         = id_busy;
  assign dbg_pipe.vld_ex         = ex_busy;
  assign dbg_pipe.vld_mem        = mem_busy;
  assign dbg_pipe.vld_wb         = wb_busy;

endmodule
