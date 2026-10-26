module MemStage
  import arx_core_config_pkg::*,
         PipelineTypes::*,
         LoadStoreTypes::*,
         InstrTypes::*;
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

    output logic busy_o
);

  // STAGE REGISTER

  logic    load;
  logic    valid;
  logic    stall;
  ex2mem_t data_ff;

  pipe_stage_ctrl i_ctrl (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(up_valid_i),
      .up_ready_o(up_ready_o),

      .down_valid_o(down_valid_o),
      .down_ready_i(down_ready_i),

      .stall_i(stall),
      .flush_i(1'b0),

      .load_o (load),
      .fire_o (),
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

  // запрос выставляется в такте после приёма инструкции и держится до ready
  logic mem_req_vld_ff;
  logic mem_req_pending;

  assign mem_req_pending = mem_req_vld_ff & ~mem_req.ready;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      mem_req_vld_ff <= 1'b0;
    end else if (load) begin
      mem_req_vld_ff <= up_data_i.mem_op;
    end else begin
      mem_req_vld_ff <= mem_req_pending;
    end
  end

  assign stall = mem_req_pending;

  always_comb begin
    mem_req.valid = mem_req_vld_ff;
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
    down_data_o.pc          = data_ff.pc;
  end

  assign busy_o = valid;

  // -----------

endmodule
