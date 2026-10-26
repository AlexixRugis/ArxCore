// Пропускает запросы mem_req_if только при en_i (ответы проходят всегда).
// Используется для паузы ядра переключателем на плате.
module mem_if_gate (
    input logic en_i,

    mem_req_if.slave   up_req,
    mem_resp_if.master up_resp,

    mem_req_if.master dn_req,
    mem_resp_if.slave dn_resp
);

  assign dn_req.valid = up_req.valid & en_i;
  assign up_req.ready = dn_req.ready & en_i;
  assign dn_req.id    = up_req.id;
  assign dn_req.addr  = up_req.addr;
  assign dn_req.we    = up_req.we;
  assign dn_req.be    = up_req.be;
  assign dn_req.wdata = up_req.wdata;

  assign up_resp.valid = dn_resp.valid;
  assign dn_resp.ready = up_resp.ready;
  assign up_resp.id    = dn_resp.id;
  assign up_resp.we    = dn_resp.we;
  assign up_resp.error = dn_resp.error;
  assign up_resp.rdata = dn_resp.rdata;

endmodule
