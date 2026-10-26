import arx_core_config_pkg::*;
import PipelineTypes::*;
import InstrTypes::*;

module WriteBackStage (
    input logic clk,
    input logic arstn,

    // FROM MEM STAGE
    input  logic valid_up_i,
    output logic ready_up_o,

    input mem2wb_t data_i,
    // -----------

    // TO REG FILE
    output reg_wb_t reg_wb_o,
    // -----------

    // FROM LSU
    mem_resp_if.slave mem_resp,
    // -----------

    output logic [ADDR_WIDTH-1:0] pc_o,

    output logic busy_o
);

  logic    valid_ff;
  mem2wb_t data_ff;

  // STAGE DATA TRANSFER

  assign ready_up_o = !valid_ff || !data_ff.mem_op || mem_resp.valid;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      valid_ff <= 1'b0;
    end else begin
      if (ready_up_o) begin
        valid_ff <= valid_up_i;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (ready_up_o) begin
      data_ff <= data_i;
    end
  end

  // -----------

  // OUT ASSIGNMENTS

  logic [XLEN-1:0] decoded_rdata;

  mem_op_resp_decoder i_mem_op_decoder (
      .op_i(data_ff.mem_op_type),
      .addr_i(data_ff.alu_res),
      .rdata_i(mem_resp.rdata),
      .rdata_o(decoded_rdata)
  );

  assign mem_resp.ready = valid_ff && data_ff.mem_op;
  assign pc_o           = data_ff.pc;

  always_comb begin
    reg_wb_o.we   = valid_ff && (data_ff.wb_type != WB_NONE) && (!data_ff.mem_op || mem_resp.valid);
    reg_wb_o.rd   = data_ff.rd;
    reg_wb_o.data = (data_ff.wb_type == WB_MEM_RES) ? decoded_rdata : data_ff.alu_res;
  end

  assign busy_o = valid_ff;

  // -----------

endmodule
