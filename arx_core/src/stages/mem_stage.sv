module mem_stage
  import arx_core_config_pkg::*, pipeline_pkg::*, load_store_pkg::*, instr_pkg::*;
(
    input logic clk,
    input logic arstn,

    // FROM EXEC STAGE
    input  logic    up_valid_i,
    output logic    up_ready_o,
    input  ex2mem_t up_data_i,
    // -----------

    // TO WRITE BACK STAGE
    output logic    down_valid_o,
    input  logic    down_ready_i,
    output mem2wb_t down_data_o,
    // -----------

    // TO MEMORY
    mem_req_if.master mem_req,
    // -----------

    output logic busy_o,
    output logic stall_o
);

  // STAGE REGISTER

  logic    load;
  logic    valid;
  logic    stage_valid;
  logic    stage_ready;
  ex2mem_t data_ff;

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

  // MEM REQUEST

  logic [ADDR_WIDTH-1:0] decoded_addr;
  logic                  decoded_we;
  logic [XLEN_BYTEW-1:0] decoded_be;
  logic [      XLEN-1:0] decoded_wdata;

  mem_op_req_decoder i_mem_op_decoder (
      .addr_i(data_ff.alu_res),
      .op_i(data_ff.mem_op_type),
      .wdata_i(data_ff.rs2),

      .addr_o(decoded_addr),
      .we_o(decoded_we),
      .be_o(decoded_be),
      .wdata_o(decoded_wdata)
  );

  // FORK: the instruction goes to WB, a memory op also sends a request.
  // Both outputs fire independently; the stage is free once both are done.

  logic mem_req_valid;

  el_fork #(
      .N(2)
  ) i_fork (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(stage_valid),
      .up_ready_o(stage_ready),
      .en_i      ({data_ff.mem_op, 1'b1}),

      .down_valid_o({mem_req_valid, down_valid_o}),
      .down_ready_i({mem_req.ready, down_ready_i})
  );

  always_comb begin
    mem_req.valid = mem_req_valid;
    mem_req.id    = '0;
    mem_req.addr  = decoded_addr;
    mem_req.we    = decoded_we;
    mem_req.be    = decoded_be;
    mem_req.wdata = decoded_wdata;
  end

  // -----------

  // OUT ASSIGNMENTS

  always_comb begin
    down_data_o.wb_type     = data_ff.wb_type;
    down_data_o.mem_op      = data_ff.mem_op;
    down_data_o.mem_op_type = data_ff.mem_op_type;
    down_data_o.alu_res     = data_ff.alu_res;
    down_data_o.rd          = data_ff.rd;
    down_data_o.rd_tag      = data_ff.rd_tag;
    down_data_o.rd_old_tag  = data_ff.rd_old_tag;
    down_data_o.pc          = data_ff.pc;
  end

  assign busy_o  = valid;
  assign stall_o = mem_req_valid & ~mem_req.ready;

  // -----------

endmodule
