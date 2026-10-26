// Data RAM (ram IP, 128 KB) on a crossbar slave port.
module ram_slave (
    input logic clk,
    input logic arstn,

    mem_req_if.slave   req,
    mem_resp_if.master resp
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

  ram i_ram (
      .clock(clk),
      .clken(1'b1),
      .address(addr[16:2]),
      .data(wdata),
      .wren(we),
      .byteena(be),
      .q(rdata)
  );

endmodule
