module writeback_stage
  import arx_core_config_pkg::*, pipeline_pkg::*, instr_pkg::*;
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

    output logic    [ADDR_WIDTH-1:0] pc_o,
    output commit_t                  commit_o,

    output logic busy_o,
    output logic stall_o
);

  // STAGE REGISTER

  logic    load;
  logic    fire;
  logic    valid;
  logic    stage_valid;
  logic    stage_ready;
  mem2wb_t data_ff;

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

  // JOIN: a memory op completes together with its response; the register
  // write and the commit are always accepted.

  logic mem_resp_ready;

  el_join #(
      .N(2)
  ) i_join (
      .up_valid_i({mem_resp.valid, stage_valid}),
      .up_ready_o({mem_resp_ready, stage_ready}),
      .en_i      ({data_ff.mem_op, 1'b1}),

      .down_valid_o(fire),
      .down_ready_i(1'b1)
  );

  assign mem_resp.ready = mem_resp_ready;

  // -----------

  // OUT ASSIGNMENTS

  logic [XLEN-1:0] decoded_rdata;

  mem_op_resp_decoder i_mem_op_decoder (
      .op_i(data_ff.mem_op_type),
      .addr_i(data_ff.alu_res),
      .rdata_i(mem_resp.rdata),
      .rdata_o(decoded_rdata)
  );

  always_comb begin
    reg_wb_o.we = fire & (data_ff.wb_type != WB_NONE);
    reg_wb_o.is_load = data_ff.wb_type == WB_MEM_RES;
    reg_wb_o.rd = data_ff.rd;
    reg_wb_o.rd_tag = data_ff.rd_tag;
    reg_wb_o.rd_old_tag = data_ff.rd_old_tag;
    reg_wb_o.data = (data_ff.wb_type == WB_MEM_RES) ? decoded_rdata : data_ff.alu_res;
  end

  always_comb begin
    commit_o.valid = fire;
    commit_o.pc    = data_ff.pc;
    commit_o.we    = reg_wb_o.we;
    commit_o.rd    = reg_wb_o.rd;
    commit_o.data  = reg_wb_o.data;
  end

  assign pc_o = data_ff.pc;
  assign busy_o = valid;
  assign stall_o = valid & ~fire;

  // -----------

endmodule
