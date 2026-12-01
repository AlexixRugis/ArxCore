module rob
  import arx_core_config_pkg::*, pipeline_pkg::*;
#(
    parameter unsigned DEPTH = 32
) (
    input logic clk,
    input logic arstn,

    // FROM ID / ROB ALLOC CHANNEL
    input logic alloc_valid_i,
    output logic alloc_ready_o,
    output logic [CNT_W-1:0] alloc_rob_idx_o,
    input logic [ADDR_WIDTH-1:0] alloc_pc_i,
    input logic [PREG_WIDTH-1:0] alloc_target_preg_i,
    // -----------

    // FROM EX / FORWARDING NETWORK CHANNEL
    input logic fwnet_valid_i,
    input logic [CNT_W-1:0] fwnet_rob_idx_i,
    input logic fwnet_exception_i,
    input logic [ADDR_WIDTH-1:0] fwnet_exception_pc_i,
    // -----------

    // REDIRECT CHANNEL
    output logic                  redir_valid_o,
    input  logic                  redir_ready_i,
    output logic [ADDR_WIDTH-1:0] redir_pc_o,
    // -----------

    // COMMIT CHANNEL
    output commit_t commit_o,
    // -----------

    // ROB HEAD IDX CHANNEL
    output logic rob_head_idx_valid_o,
    output logic [CNT_W-1:0] rob_head_idx_o
    // -----------
);

  localparam unsigned CNT_W = $clog2(DEPTH + 1);

  logic [CNT_W-1:0] cnt;
  logic [CNT_W-1:0] rd_ptr;
  logic [CNT_W-1:0] wr_ptr;

  logic rd_en;
  logic wr_en;

  logic full;
  logic empty;

  logic head_valid;
  logic head_present;
  logic [ADDR_WIDTH-1:0] head_pc;
  logic [PREG_WIDTH-1:0] head_preg;

  logic fwnet_exc;
  logic head_on_exception;
  logic [ADDR_WIDTH-1:0] exception_pc;
  logic exception_clear;

  logic commit_stall;

  fifo_ptr_ctrl #(
      .DEPTH(DEPTH)
  ) i_ptr_ctrl (
      .clk(clk),
      .rst_n(arstn),
      .rd_en_i(rd_en),
      .wr_en_i(wr_en),
      .cnt_o(cnt),
      .rd_ptr_o(rd_ptr),
      .wr_ptr_o(wr_ptr),
      .full_o(full),
      .empty_o(empty)
  );


  rob_storage #(
      .DEPTH(DEPTH)
  ) i_storage (
      .clk(clk),
      .arstn(arstn),
      .wr_en_i(wr_en),
      .wr_ptr_i(wr_ptr),
      .pc_i(alloc_pc_i),
      .target_preg_i(alloc_target_preg_i),
      .fwnet_valid_i(fwnet_valid_i),
      .fwnet_rob_idx_i(fwnet_rob_idx_i),
      .rd_ptr_i(rd_ptr),
      .head_valid_o(head_valid),
      .head_pc_o(head_pc),
      .head_target_preg_o(head_preg),
  );

  // EXCEPTIONS
  rob_exception_tracker #(
      .DEPTH(DEPTH)
  ) i_exception_tracker (
      .clk(clk),
      .arstn(arstn),
      .exc_valid_i(fwnet_exc),
      .exc_rob_idx_i(fwnet_rob_idx_i),
      .exc_pc_i(fwnet_exception_pc_i),
      .clear_i(),
      .rob_head_i(rd_ptr),
      .present_o(head_on_exception),
      .pc_o(exception_pc)
  );

  assign fwnet_exc = fwnet_valid_i && fwnet_exception_i;
  assign exception_clear = rd_en && head_on_exception;
  //--------

  assign head_present = !empty;

  assign commit_stall = head_on_exception && !redir_ready_i;

  assign wr_en = alloc_valid_i && alloc_ready_o;
  assign rd_en = head_present && head_valid && !commit_stall;

  // ALLOCATION AND RESULT FORWARDING

  assign alloc_ready_o = !full;
  assign alloc_rob_idx_o = wr_ptr;

  // COMMIT LOGIC

  assign rob_head_idx_valid_o = head_present;
  assign rob_head_idx_o = rd_ptr;

  assign redir_valid_o = head_present && head_valid && head_on_exception;
  assign redir_pc_o = exception_pc;

  // TODO: implement trace port
  always_comb begin
    commit_o.valid = rd_en;
    commit_o.pc    = head_pc;
    commit_o.we    = 1'b0;
    commit_o.rd    = '0;
    commit_o.data  = '0;
  end

endmodule
