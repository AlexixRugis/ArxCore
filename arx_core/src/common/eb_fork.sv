// Eager fork: one input token goes to every enabled output. Each output fires
// on its own; the input is consumed once all enabled outputs have fired.
// Data is not routed here: outputs read the source data directly.
//   en_i - outputs that take this token (sampled with up_valid_i, held with it)
module eb_fork #(
    parameter int unsigned N = 2
) (
    input logic clk,
    input logic arstn,

    input  logic         up_valid_i,
    output logic         up_ready_o,
    input  logic [N-1:0] en_i,

    output logic [N-1:0] down_valid_o,
    input  logic [N-1:0] down_ready_i
);

  logic [N-1:0] done_ff;
  logic [N-1:0] done_next;

  assign down_valid_o = {N{up_valid_i}} & en_i & ~done_ff;
  assign done_next    = done_ff | ~en_i | (down_valid_o & down_ready_i);
  assign up_ready_o   = &done_next;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      done_ff <= '0;
    end else if (up_valid_i & ~up_ready_o) begin
      done_ff <= done_next & en_i;
    end else begin
      done_ff <= '0;
    end
  end

endmodule
