// Merge: one of the valid inputs goes to the output, the lowest index wins.
// Data is not routed here: the consumer selects it by sel_o. No fairness:
// use where inputs never compete or the priority is intended.
module el_merge #(
    parameter int unsigned N     = 2,
    parameter int unsigned SEL_W = (N > 1) ? $clog2(N) : 1
) (
    input  logic [N-1:0] up_valid_i,
    output logic [N-1:0] up_ready_o,

    output logic             down_valid_o,
    input  logic             down_ready_i,
    output logic [SEL_W-1:0] sel_o
);

  always_comb begin
    sel_o = '0;
    for (int i = N - 1; i >= 0; i--) begin
      if (up_valid_i[i]) begin
        sel_o = SEL_W'(i);
      end
    end
  end

  assign down_valid_o = |up_valid_i;

  always_comb begin
    up_ready_o        = '0;
    up_ready_o[sel_o] = down_ready_i;
  end

endmodule
