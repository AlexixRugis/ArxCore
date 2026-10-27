module simple_dev_port
  import arx_core_config_pkg::*;
(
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

  logic [ADDR_WIDTH-1:0] addr_ff;
  logic [ADDR_WIDTH-1:0] addr_next;
  logic [XLEN_BYTEW-1:0] be_ff;
  logic [XLEN_BYTEW-1:0] be_next;
  logic we_ff;
  logic [3:0] id_ff;

  // One request in the port register; the device reads in the accept cycle,
  // the response is the register output.
  logic req_ready;
  logic resp_valid;

  pipe_stage_ctrl i_ctrl (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(req.valid),
      .up_ready_o(req_ready),

      .down_valid_o(resp_valid),
      .down_ready_i(resp.ready),

      .stall_i(1'b0),
      .flush_i(1'b0),

      .load_o (req_handshake),
      .fire_o (),
      .valid_o()
  );

  assign req.ready = req_ready;

  assign addr_next = req_handshake ? req.addr : addr_ff;
  assign be_next   = req_handshake ? req.be : be_ff;

  always_comb begin
    dev_addr_o = addr_next;
    dev_wdata_o = req.wdata;
    dev_we_o = req.we && req_handshake;
    dev_be_o = be_next;
  end

  always_comb begin
    resp.valid = resp_valid;
    resp.id = id_ff;
    resp.we = we_ff;
    resp.error = '0;  // TODO: future
    resp.rdata = dev_rdata_i;
  end

  always_ff @(posedge clk) begin
    if (req_handshake) begin
      addr_ff <= req.addr;
      be_ff   <= req.be;
      we_ff   <= req.we;
      id_ff   <= req.id;
    end
  end
endmodule
