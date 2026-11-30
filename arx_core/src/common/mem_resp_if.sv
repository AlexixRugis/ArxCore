interface mem_resp_if #(
    parameter int unsigned XLEN     = 32,
    parameter int unsigned ID_WIDTH = 4
);
  logic                valid;
  logic                ready;
  logic [ID_WIDTH-1:0] id;
  logic                we;
  logic                error;
  logic [    XLEN-1:0] rdata;

  modport master(input ready, output valid, id, we, error, rdata);
  modport slave(input valid, id, we, error, rdata, output ready);
endinterface
