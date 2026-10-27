// Demux: the input token goes to the one output selected by sel_i.
// Data is not routed here: outputs read the source data directly.
//   sel_i - output index; must not depend on the ready signals
module eb_demux #(
    parameter int unsigned N     = 2,
    parameter int unsigned SEL_W = (N > 1) ? $clog2(N) : 1
) (
    input  logic             up_valid_i,
    output logic             up_ready_o,
    input  logic [SEL_W-1:0] sel_i,

    output logic [N-1:0] down_valid_o,
    input  logic [N-1:0] down_ready_i
);

  always_comb begin
    down_valid_o        = '0;
    down_valid_o[sel_i] = up_valid_i;
  end

  assign up_ready_o = down_ready_i[sel_i];

endmodule
