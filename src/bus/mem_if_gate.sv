// Passes requests only while en_i is set (responses always pass): a join of
// the request with the en_i token. Used to pause the core with a board switch.
module mem_if_gate (
    input logic en_i,

    mem_req_if.slave   up_req,
    mem_resp_if.master up_resp,

    mem_req_if.master dn_req,
    mem_resp_if.slave dn_resp
);

  logic [1:0] gate_ready;
  logic       gate_valid;

  el_join #(
      .N(2)
  ) i_gate (
      .up_valid_i({en_i, up_req.valid}),
      .up_ready_o(gate_ready),
      .en_i      (2'b11),

      .down_valid_o(gate_valid),
      .down_ready_i(dn_req.ready)
  );

  assign dn_req.valid = gate_valid;
  assign up_req.ready = gate_ready[0];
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
