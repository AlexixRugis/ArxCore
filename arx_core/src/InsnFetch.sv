module InsnFetch
  import arx_core_config_pkg::*,
         PipelineTypes::*;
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

    // OUT DATA
    output logic   down_valid_o,
    input  logic   down_ready_i,
    output if2id_t down_data_o,
    // -----------------

    output logic [ADDR_WIDTH-1:0] if1_pc_dbg_o,
    output logic if1_busy_o,
    output logic if2_busy_o
);

  logic redir_pending_ff;
  logic [ADDR_WIDTH-1:0] redir_pc_ff;
  logic [EPOCH_WIDTH-1:0] redir_epoch_ff;

  logic mem_req_vld_ff;
  logic mem_req_vld_next;

  logic [EPOCH_WIDTH-1:0] epoch_st1_ff;
  logic [EPOCH_WIDTH-1:0] epoch_st1_next;
  logic [EPOCH_WIDTH-1:0] epoch_st2_ff;

  logic [2:0] pc_incr_ff;

  logic [ADDR_WIDTH-1:0] pc_st1_ff;
  logic [ADDR_WIDTH-1:0] pc_st1_next;
  logic [ADDR_WIDTH-1:0] pc_st2_ff;

  logic load_st1;
  logic valid_st1_ff;
  logic valid_st1;
  logic stall_st1;

  logic load_st2;
  logic valid_st2_ff;
  logic ready_st2;
  logic stall_st2;

  logic fifo_resp_valid;
  logic fifo_resp_ready;
  logic [XLEN-1:0] fifo_resp_rdata;

  // REDIR

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      redir_pending_ff <= 1'b0;
    end else begin
      if (load_st1) begin
        redir_pending_ff <= 1'b0;
      end else if (redir_i) begin
        redir_pending_ff <= 1'b1;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (redir_i) begin
      redir_pc_ff <= redir_pc_i;
      redir_epoch_ff <= epoch_i;
    end
  end

  // IF1: выбор PC и запрос в память

  pipe_stage_ctrl i_ctrl_st1 (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(fetch_en_i),
      .up_ready_o(),

      .down_valid_o(valid_st1),
      .down_ready_i(ready_st2),

      .stall_i(stall_st1),
      .flush_i(1'b0),

      .load_o (load_st1),
      .fire_o (),
      .valid_o(valid_st1_ff)
  );

  assign pc_st1_next = redir_i ? redir_pc_i :
                       redir_pending_ff ? redir_pc_ff : (pc_st1_ff + pc_incr_ff);
  assign epoch_st1_next = redir_i ? epoch_i : redir_pending_ff ? redir_epoch_ff : epoch_st1_ff;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      pc_incr_ff <= '0;
    end else if (load_st1) begin
      pc_incr_ff <= 3'd4;
    end
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      pc_st1_ff <= '0;
      epoch_st1_ff <= '0;
    end else if (load_st1) begin
      pc_st1_ff <= pc_st1_next;
      epoch_st1_ff <= epoch_st1_next;
    end
  end

  // запрос выставляется в такте после выбора PC и держится до ready
  assign mem_req_vld_next = mem_req_vld_ff & ~mem_req.ready;
  assign stall_st1 = mem_req_vld_next;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      mem_req_vld_ff <= 1'b0;
    end else if (load_st1) begin
      mem_req_vld_ff <= 1'b1;
    end else begin
      mem_req_vld_ff <= mem_req_vld_next;
    end
  end

  assign mem_req.valid = mem_req_vld_ff;
  assign mem_req.addr = pc_st1_ff;
  assign mem_req.id = '0;  // TODO: future
  assign mem_req.we = 1'b0;
  assign mem_req.be = '1;
  assign mem_req.wdata = '0;

  // IF2: ожидание ответа памяти

  fifo #(
      .DATA_W(XLEN),
      .DEPTH (4),
      .BYPASS_EN(1),
      // ready ответа памяти не должен зависеть от готовности конвейера:
      // иначе через кроссбар и порт памяти замыкается комбинационный цикл
      // (resp.ready -> slave req.ready -> MemStage stall -> ... -> resp.ready).
      // В полёте не больше 2 запросов, FIFO на 4 места не переполняется.
      .FULL_PASS_EN(0)
  ) i_fifo (
      // Clocks and Resets
      .clk(clk),
      .rst_n(arstn),
      // Up link
      .up_valid_i(mem_resp.valid),
      .up_ready_o(mem_resp.ready),
      .up_data_i(mem_resp.rdata),
      // Down Link
      .down_valid_o(fifo_resp_valid),
      .down_ready_i(fifo_resp_ready),
      .down_data_o(fifo_resp_rdata)
      // ---
  );

  pipe_stage_ctrl i_ctrl_st2 (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(valid_st1),
      .up_ready_o(ready_st2),

      .down_valid_o(down_valid_o),
      .down_ready_i(down_ready_i),

      .stall_i(stall_st2),
      .flush_i(1'b0),

      .load_o (load_st2),
      .fire_o (),
      .valid_o(valid_st2_ff)
  );

  assign stall_st2 = ~fifo_resp_valid;

  always_ff @(posedge clk) begin
    if (load_st2) begin
      pc_st2_ff <= pc_st1_ff;
      epoch_st2_ff <= epoch_st1_ff;
    end
  end

  assign down_data_o.epoch = epoch_st2_ff;
  assign down_data_o.pc = pc_st2_ff;
  assign down_data_o.insn = fifo_resp_rdata;

  assign fifo_resp_ready = valid_st2_ff & down_ready_i;

  assign if1_pc_dbg_o = pc_st1_ff;
  assign if1_busy_o = valid_st1_ff;
  assign if2_busy_o = valid_st2_ff;

endmodule
