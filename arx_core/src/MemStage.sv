import arx_core_config_pkg::*;
import PipelineTypes::*;
import LoadStoreTypes::*;
import InstrTypes::*;

module MemStage (
    input logic clk,
    input logic arstn,

    // FROM EXEC STAGE
    input  logic valid_in,
    output logic ready_in,

    input ex2mem_t data_in,
    // -----------

    // TO WRITE BACK STAGE
    output logic valid_out,
    input  logic ready_out,

    output mem2wb_t data_out,
    // -----------

    // TO LSU
    mem_req_if.master mem_req,

    output logic busy_o
);
  // STAGE REGISTERS

  logic    stall;
  logic    valid_ff;

  ex2mem_t data_ff;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      valid_ff <= 1'b0;
    end else begin
      if (ready_in) begin
        valid_ff <= valid_in;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (valid_in && ready_in) begin
      data_ff <= data_in;
    end
  end

  // -----------

  // MEM CONTROL

  logic [ADDR_WIDTH-1:0] decoded_addr;
  logic decoded_we;
  logic [XLEN_BYTEW-1:0] decoded_be;
  logic [XLEN-1:0] decoded_wdata;

  mem_op_req_decoder i_mem_op_decoder (
      .addr_i(data_ff.alu_res),
      .op_i(data_ff.mem_op_type),
      .wdata_i(data_ff.rs2),

      .addr_o(decoded_addr),
      .we_o(decoded_we),
      .be_o(decoded_be),
      .wdata_o(decoded_wdata)
  );

  logic mem_req_vld_ff;
  logic mem_req_vld_next;

  assign mem_req_vld_next = mem_req_vld_ff && !mem_req.ready;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      mem_req_vld_ff <= 1'b0;
    end else begin
      if (valid_in && ready_in) begin
        mem_req_vld_ff <= data_in.mem_op;
      end else begin
        mem_req_vld_ff <= mem_req_vld_next;
      end
    end
  end

  always_comb begin
    mem_req.valid = mem_req_vld_ff;
    mem_req.id = '0;
    mem_req.addr = decoded_addr;
    mem_req.we = decoded_we;
    mem_req.be = decoded_be;
    mem_req.wdata = decoded_wdata;
  end

  // -----------

  // OUT ASSIGNMENTS

  always_comb begin
    stall = mem_req_vld_next;
    valid_out = valid_ff && !stall;
    ready_in = ~valid_ff | (!stall & ready_out);
  end

  always_comb begin
    data_out.wb_type = data_ff.wb_type;
    data_out.mem_op = data_ff.mem_op;
    data_out.mem_op_type = data_ff.mem_op_type;
    data_out.alu_res = data_ff.alu_res;
    data_out.rd = data_ff.rd;
    data_out.pc = data_ff.pc;
  end

  assign busy_o = valid_ff;

  // -----------

endmodule
