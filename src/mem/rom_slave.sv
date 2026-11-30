// Program ROM (rom IP, 256 KB) on a crossbar slave port. Port A of the IP is
// unused: it has no byte enable for debugger writes.
module rom_slave (
    input logic clk,
    input logic arstn,

    mem_req_if.slave   req,
    mem_resp_if.master resp,

    output logic [31:0] dbg_rdata_o
);

  logic [31:0] addr;
  logic [31:0] wdata;
  logic        we;
  logic [ 3:0] be;
  logic [31:0] rdata;

  simple_dev_port i_port (
      .clk(clk),
      .arstn(arstn),
      .req(req),
      .resp(resp),
      .dev_addr_o(addr),
      .dev_wdata_o(wdata),
      .dev_we_o(we),
      .dev_be_o(be),
      .dev_rdata_i(rdata)
  );

  rom i_rom (
      .clock_a(clk),
      .clock_b(clk),
      .address_a('0),
      .data_a('0),
      .q_a(),
      .enable_a(1'b0),
      .wren_a(1'b0),
      .address_b(addr[17:2]),
      .data_b(wdata),
      .q_b(rdata),
      .enable_b(1'b1),
      .wren_b(we),
      .byteena_b(be)
  );

  assign dbg_rdata_o = rdata;

endmodule
