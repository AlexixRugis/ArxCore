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

  logic redir_pending_ff;
  logic [ADDR_WIDTH-1:0] redir_pc_ff;
  logic [EPOCH_WIDTH-1:0] redir_epoch_ff;

  logic redir_fire;

  logic load;
  logic valid;
  logic stage_valid;
  logic stage_ready;

  logic [2:0] pc_incr_ff;
  logic [ADDR_WIDTH-1:0] pc_ff;
  logic [ADDR_WIDTH-1:0] pc_next;
  logic [EPOCH_WIDTH-1:0] epoch_ff;
  logic [EPOCH_WIDTH-1:0] epoch_next;

  logic mem_req_valid;

  // REDIR: one-entry input buffer of the redirect channel, keeps a redirect
  // that arrives while the stage cannot load a new PC. Another redirect cannot
  // come before that PC is fetched, so ready never blocks in practice; it
  // depends on the register only to avoid a loop through the pipeline ready.

  assign redir_ready_o = ~redir_pending_ff;
  assign redir_fire    = redir_valid_i & redir_ready_o;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      redir_pending_ff <= 1'b0;
    end else if (load) begin
      redir_pending_ff <= 1'b0;
    end else if (redir_fire) begin
      redir_pending_ff <= 1'b1;
    end
  end

  always_ff @(posedge clk) begin
    if (redir_fire) begin
      redir_pc_ff    <= redir_pc_i;
      redir_epoch_ff <= redir_epoch_i;
    end
  end

  // STAGE

  pipe_stage_ctrl i_ctrl (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(fetch_en_i),
      .up_ready_o(),

      .down_valid_o(stage_valid),
      .down_ready_i(stage_ready),

      .stall_i(1'b0),
      .flush_i(1'b0),

      .load_o (load),
      .fire_o (),
      .valid_o(valid)
  );

  assign pc_next = redir_fire ? redir_pc_i : redir_pending_ff ? redir_pc_ff : (pc_ff + pc_incr_ff);
  assign epoch_next = redir_fire ? redir_epoch_i : redir_pending_ff ? redir_epoch_ff : epoch_ff;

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

  eb_fork #(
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
