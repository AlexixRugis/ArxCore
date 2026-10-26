import arx_core_config_pkg::*;

module simple_dev_port (
    input logic clk,
    input logic arstn,

    mem_req_if.slave   req,
    mem_resp_if.master resp,

    output logic [ADDR_WIDTH-1:0] dev_addr_o,
    output logic [      XLEN-1:0] dev_wdata_o,
    output logic                  dev_we_o,
    output logic [XLEN_BYTEW-1:0] dev_be_o,
    input  logic [      XLEN-1:0] dev_rdata_i
);
  logic req_handshake;
  logic op_valid_ff;

  logic [ADDR_WIDTH-1:0] addr_ff;
  logic [ADDR_WIDTH-1:0] addr_next;
  logic [XLEN_BYTEW-1:0] be_ff;
  logic [XLEN_BYTEW-1:0] be_next;
  logic we_ff;
  logic [3:0] id_ff;

  assign req_handshake = req.valid && req.ready;
  assign req.ready = !op_valid_ff || resp.ready;

  assign addr_next = req_handshake ? req.addr : addr_ff;
  assign be_next = req_handshake ? req.be : be_ff;

  always_comb begin
    dev_addr_o = addr_next;
    dev_wdata_o = req.wdata;
    dev_we_o = req.we && req_handshake;
    dev_be_o = be_next;
  end

  always_comb begin
    resp.valid = op_valid_ff;
    resp.id = id_ff;
    resp.we = we_ff;
    resp.error = '0;  // TODO: future
    resp.rdata = dev_rdata_i;
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      op_valid_ff <= 1'b0;
    end else begin
      if (req.ready) begin
        op_valid_ff <= req.valid;
      end
    end
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (req_handshake) begin
      addr_ff <= req.addr;
      be_ff   <= req.be;
      we_ff   <= req.we;
      id_ff   <= req.id;
    end
  end
endmodule
