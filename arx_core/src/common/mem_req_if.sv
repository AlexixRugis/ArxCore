interface mem_req_if #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned XLEN       = 32,
    parameter int unsigned ID_WIDTH   = 4
);
  logic                  valid;
  logic                  ready;
  logic [  ID_WIDTH-1:0] id;
  logic [ADDR_WIDTH-1:0] addr;
  logic                  we;
  logic [    XLEN/8-1:0] be;
  logic [      XLEN-1:0] wdata;

  modport master(input ready, output valid, id, addr, we, be, wdata);
  modport slave(input valid, id, addr, we, be, wdata, output ready);
endinterface
