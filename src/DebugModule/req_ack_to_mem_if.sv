// Адаптер протокола req/ack (DebugMemoryCopier) в mem_req_if/mem_resp_if.
//
// Клиент держит req и параметры запроса до ack. ack - однотактный импульс
// в такте прихода ответа (для записи тоже), вместе с ним валидна rdata.
// Одновременно в полёте не больше одного запроса.
module req_ack_to_mem_if
  import arx_core_config_pkg::*;
(
    input logic clk,
    input logic arstn,

    input  logic                  req_i,
    output logic                  ack_o,
    input  logic [ADDR_WIDTH-1:0] addr_i,
    input  logic                  we_i,
    input  logic [XLEN_BYTEW-1:0] be_i,
    input  logic [      XLEN-1:0] wdata_i,
    output logic [      XLEN-1:0] rdata_o,

    mem_req_if.master  mem_req,
    mem_resp_if.slave  mem_resp
);

  logic pending_ff;

  assign mem_req.valid = req_i & ~pending_ff;
  assign mem_req.id    = '0;
  assign mem_req.addr  = addr_i;
  assign mem_req.we    = we_i;
  assign mem_req.be    = be_i;
  assign mem_req.wdata = wdata_i;

  assign mem_resp.ready = pending_ff;

  assign ack_o   = mem_resp.valid & pending_ff;
  assign rdata_o = mem_resp.rdata;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      pending_ff <= 1'b0;
    end else if (mem_req.valid & mem_req.ready) begin
      pending_ff <= 1'b1;
    end else if (ack_o) begin
      pending_ff <= 1'b0;
    end
  end

endmodule
