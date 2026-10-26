module WriteBackStage
  import arx_core_config_pkg::*,
         PipelineTypes::*,
         InstrTypes::*;
(
    input logic clk,
    input logic arstn,

    // FROM MEM STAGE
    input  logic    up_valid_i,
    output logic    up_ready_o,
    input  mem2wb_t up_data_i,
    // -----------

    // TO REG FILE
    output reg_wb_t reg_wb_o,
    // -----------

    // FROM MEMORY
    mem_resp_if.slave mem_resp,
    // -----------

    output logic [ADDR_WIDTH-1:0] pc_o,

    output logic busy_o
);

  // STAGE REGISTER

  logic    load;
  logic    fire;
  logic    valid;
  logic    stall;
  mem2wb_t data_ff;

  pipe_stage_ctrl i_ctrl (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(up_valid_i),
      .up_ready_o(up_ready_o),

      .down_valid_o(),
      .down_ready_i(1'b1),

      .stall_i(stall),
      .flush_i(1'b0),

      .load_o (load),
      .fire_o (fire),
      .valid_o(valid)
  );

  always_ff @(posedge clk) begin
    if (load) begin
      data_ff <= up_data_i;
    end
  end

  // ждём ответ памяти на загрузку/сохранение
  assign stall = data_ff.mem_op & ~mem_resp.valid;

  // -----------

  // OUT ASSIGNMENTS

  logic [XLEN-1:0] decoded_rdata;

  mem_op_resp_decoder i_mem_op_decoder (
      .op_i(data_ff.mem_op_type),
      .addr_i(data_ff.alu_res),
      .rdata_i(mem_resp.rdata),
      .rdata_o(decoded_rdata)
  );

  assign mem_resp.ready = valid & data_ff.mem_op;

  always_comb begin
    reg_wb_o.we   = fire & (data_ff.wb_type != WB_NONE);
    reg_wb_o.rd   = data_ff.rd;
    reg_wb_o.data = (data_ff.wb_type == WB_MEM_RES) ? decoded_rdata : data_ff.alu_res;
  end

  assign pc_o   = data_ff.pc;
  assign busy_o = valid;

  // -----------

endmodule
