// Join: one output token from one token of every enabled input. Inputs are
// consumed together with the output. Data is not merged here: the consumer
// reads the inputs directly.
//   en_i - inputs this token needs; must not depend on the ready signals
module el_join #(
    parameter int unsigned N = 2
) (
    input  logic [N-1:0] up_valid_i,
    output logic [N-1:0] up_ready_o,
    input  logic [N-1:0] en_i,

    output logic down_valid_o,
    input  logic down_ready_i
);

  assign down_valid_o = &(up_valid_i | ~en_i);
  assign up_ready_o   = {N{down_valid_o & down_ready_i}} & en_i;

endmodule
