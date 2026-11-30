// Fetch stage: PC select and memory request.
// The stage register forks into the memory request and down_* ({pc, epoch});
// insn_* carries the responses in the same order. Every down_* entry has exactly
// one insn_* response, which decode pops even if the instruction was redirected
// away.
module fetch_stage
  import arx_core_config_pkg::*, pipeline_pkg::*;
(
    input logic clk,
    input logic arstn,

    // HALT REQ
    input logic fetch_en_i,
    // -----------------

    // MEMORY INTERFACE
    mem_req_if.master mem_req,
    mem_resp_if.slave mem_resp,
    // -----------------

    // REDIRECT CHANNEL
    input  logic                   redir_valid_i,
    output logic                   redir_ready_o,
    input  logic [ ADDR_WIDTH-1:0] redir_pc_i,
    input  logic [EPOCH_WIDTH-1:0] redir_epoch_i,
    // -----------------

    // BTB UPDATE CHANNEL
    input  logic                  btb_upd_valid_i,
    output logic                  btb_upd_ready_o,
    input  logic [ADDR_WIDTH-1:0] btb_upd_pc_i,
    input  logic [ADDR_WIDTH-1:0] btb_upd_target_i,
    input  logic                  btb_upd_taken_i,
    // -----------------

    // TO DECODE: PC/EPOCH
    output logic   down_valid_o,
    input  logic   down_ready_i,
    output if2id_t down_data_o,
    // -----------------

    // TO DECODE: INSTRUCTION
    output logic                  insn_valid_o,
    input  logic                  insn_ready_i,
    output logic [INSN_WIDTH-1:0] insn_o,
    // -----------------

    output logic [ADDR_WIDTH-1:0] pc_dbg_o,
    output logic busy_o
);

  logic                   load;
  logic                   valid;
  logic                   stage_valid;
  logic                   stage_ready;

  logic [            2:0] pc_incr_ff;
  logic [ ADDR_WIDTH-1:0] pc_ff;
  logic [ ADDR_WIDTH-1:0] pc_next;
  logic [ ADDR_WIDTH-1:0] pc_pred;
  logic [EPOCH_WIDTH-1:0] epoch_ff;
  logic [EPOCH_WIDTH-1:0] epoch_next;

  logic                   mem_req_valid;

  // BTB: looked up with every new PC, so the prediction for pc_ff is ready and
  // stays fixed while pc_ff is in the stage, even if an update arrives meanwhile.

  logic                   btb_hit;
  logic [ ADDR_WIDTH-1:0] btb_target;

  btb i_btb (
      .clk  (clk),
      .arstn(arstn),

      .lookup_en_i(load),
      .lookup_pc_i(pc_next),
      .hit_o      (btb_hit),
      .target_o   (btb_target),

      .upd_valid_i (btb_upd_valid_i),
      .upd_ready_o (btb_upd_ready_o),
      .upd_pc_i    (btb_upd_pc_i),
      .upd_target_i(btb_upd_target_i),
      .upd_taken_i (btb_upd_taken_i)
  );

  assign pc_pred = btb_hit ? btb_target : pc_ff + pc_incr_ff;

  // NEXT PC: {redirect, predicted PC} -> merge (redirect first)
  //          -> join with fetch_en (halt) -> stage register
  // The redirect channel has a one-entry input buffer that keeps a redirect
  // arriving while the stage cannot load a new PC. Another redirect cannot come
  // before that PC is fetched, so the buffer never blocks in practice; its
  // ready depends on the fill level only to avoid a loop through the pipeline.

  logic         redir_q_valid;
  logic         redir_q_ready;
  redir_t       redir_q;

  logic   [1:0] src_ready;
  logic         src_valid;
  logic         src_ready_join;
  logic         src_sel;
  logic   [1:0] gate_ready;
  logic         gate_valid;
  logic         stage_ready_in;

  fifo #(
      .DATA_W($bits(redir_t)),
      .DEPTH(1),
      .BYPASS_EN(1),
      .FULL_PASS_EN(0)
  ) i_redir_buf (
      .clk  (clk),
      .rst_n(arstn),

      .up_valid_i(redir_valid_i),
      .up_ready_o(redir_ready_o),
      .up_data_i ({redir_epoch_i, redir_pc_i}),

      .down_valid_o(redir_q_valid),
      .down_ready_i(redir_q_ready),
      .down_data_o (redir_q)
  );

  // Input 0: redirect, input 1: predicted PC (always available)
  el_merge #(
      .N(2)
  ) i_pc_merge (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i({1'b1, redir_q_valid}),
      .up_ready_o(src_ready),

      .down_valid_o(src_valid),
      .down_ready_i(src_ready_join),
      .sel_o       (src_sel)
  );

  assign redir_q_ready = src_ready[0];

  el_join #(
      .N(2)
  ) i_halt_gate (
      .up_valid_i({fetch_en_i, src_valid}),
      .up_ready_o(gate_ready),
      .en_i      (2'b11),

      .down_valid_o(gate_valid),
      .down_ready_i(stage_ready_in)
  );

  assign src_ready_join = gate_ready[0];

  assign pc_next    = src_sel ? pc_pred : redir_q.pc;
  assign epoch_next = src_sel ? epoch_ff : redir_q.epoch;

  // STAGE

  el_buf i_buf (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(gate_valid),
      .up_ready_o(stage_ready_in),

      .down_valid_o(stage_valid),
      .down_ready_i(stage_ready),

      .load_o (load),
      .valid_o(valid)
  );

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      pc_incr_ff <= '0;
    end else if (load) begin
      pc_incr_ff <= 3'd4;
    end
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      pc_ff    <= '0;
      epoch_ff <= '0;
    end else if (load) begin
      pc_ff    <= pc_next;
      epoch_ff <= epoch_next;
    end
  end

  // FORK: memory request and the {pc, epoch} entry for decode fire
  // independently; the next PC is loaded once both are done.

  el_fork #(
      .N(2)
  ) i_fork (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(stage_valid),
      .up_ready_o(stage_ready),
      .en_i      (2'b11),

      .down_valid_o({mem_req_valid, down_valid_o}),
      .down_ready_i({mem_req.ready, down_ready_i})
  );

  assign mem_req.valid = mem_req_valid;
  assign mem_req.addr  = pc_ff;
  assign mem_req.id    = '0;
  assign mem_req.we    = 1'b0;
  assign mem_req.be    = '1;
  assign mem_req.wdata = '0;

  assign down_data_o.epoch = epoch_ff;
  assign down_data_o.pc    = pc_ff;
  assign down_data_o.pred_pc = pc_pred;

  // RESPONSES

  fifo #(
      .DATA_W(INSN_WIDTH),
      .DEPTH(4),
      .BYPASS_EN(1),
      // resp.ready must not depend on pipeline ready, otherwise a combinational
      // loop closes through the crossbar (resp.ready -> slave req.ready ->
      // mem_stage stall -> ... -> resp.ready). At most 2 requests in flight.
      .FULL_PASS_EN(0)
  ) i_fifo (
      .clk  (clk),
      .rst_n(arstn),

      .up_valid_i(mem_resp.valid),
      .up_ready_o(mem_resp.ready),
      .up_data_i (mem_resp.rdata),

      .down_valid_o(insn_valid_o),
      .down_ready_i(insn_ready_i),
      .down_data_o (insn_o)
  );

  // -----------------

  assign pc_dbg_o = pc_ff;
  assign busy_o   = valid;

endmodule
