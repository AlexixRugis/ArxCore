// Fetch stage: PC select and memory request.
// down_* carries {pc, epoch} once memory accepts the request, insn_* carries the
// responses in the same order. Every down_* entry has exactly one insn_* response,
// which decode pops even if the instruction was redirected away.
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

    // PC SETTING
    input logic redir_i,
    input logic [ADDR_WIDTH-1:0] redir_pc_i,
    input logic [EPOCH_WIDTH-1:0] epoch_i,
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

  logic load;
  logic valid;
  logic stall;

  logic [2:0] pc_incr_ff;
  logic [ADDR_WIDTH-1:0] pc_ff;
  logic [ADDR_WIDTH-1:0] pc_next;
  logic [EPOCH_WIDTH-1:0] epoch_ff;
  logic [EPOCH_WIDTH-1:0] epoch_next;

  logic mem_req_vld_ff;
  logic mem_req_pending;

  // REDIR: keep a redirect that arrives while the stage cannot load a new PC

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      redir_pending_ff <= 1'b0;
    end else if (load) begin
      redir_pending_ff <= 1'b0;
    end else if (redir_i) begin
      redir_pending_ff <= 1'b1;
    end
  end

  always_ff @(posedge clk) begin
    if (redir_i) begin
      redir_pc_ff    <= redir_pc_i;
      redir_epoch_ff <= epoch_i;
    end
  end

  // STAGE

  pipe_stage_ctrl i_ctrl (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(fetch_en_i),
      .up_ready_o(),

      .down_valid_o(down_valid_o),
      .down_ready_i(down_ready_i),

      .stall_i(stall),
      .flush_i(1'b0),

      .load_o (load),
      .fire_o (),
      .valid_o(valid)
  );

  assign pc_next = redir_i ? redir_pc_i : redir_pending_ff ? redir_pc_ff : (pc_ff + pc_incr_ff);
  assign epoch_next = redir_i ? epoch_i : redir_pending_ff ? redir_epoch_ff : epoch_ff;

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

  // Request is raised the cycle after PC select and held until ready;
  // the entry moves to decode once the request is accepted
  assign mem_req_pending = mem_req_vld_ff & ~mem_req.ready;
  assign stall = mem_req_pending;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      mem_req_vld_ff <= 1'b0;
    end else if (load) begin
      mem_req_vld_ff <= 1'b1;
    end else begin
      mem_req_vld_ff <= mem_req_pending;
    end
  end

  assign mem_req.valid = mem_req_vld_ff;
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
