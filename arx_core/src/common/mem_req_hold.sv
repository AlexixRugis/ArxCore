// Memory request valid: raised the cycle after start_i and held until ready_i.
module mem_req_hold (
    input logic clk,
    input logic arstn,

    input  logic start_i,
    input  logic ready_i,
    output logic valid_o,
    output logic pending_o
);

  logic valid_ff;

  assign valid_o   = valid_ff;
  assign pending_o = valid_ff & ~ready_i;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      valid_ff <= 1'b0;
    end else begin
      valid_ff <= start_i | pending_o;
    end
  end

endmodule
