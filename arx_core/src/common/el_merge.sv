// Merge: one of the valid inputs goes to the output, the lowest index wins.
// Data is not routed here: the consumer selects it by sel_o. While the output
// waits (valid & ~ready) the choice is locked, so a newly valid input with a
// higher priority cannot change the output data. No fairness: use where inputs
// never compete or the priority is intended.
module el_merge #(
    parameter int unsigned N     = 2,
    parameter int unsigned SEL_W = (N > 1) ? $clog2(N) : 1
) (
    input logic clk,
    input logic arstn,

    input  logic [N-1:0] up_valid_i,
    output logic [N-1:0] up_ready_o,

    output logic             down_valid_o,
    input  logic             down_ready_i,
    output logic [SEL_W-1:0] sel_o
);

  logic             lock_ff;
  logic [SEL_W-1:0] sel_ff;
  logic [SEL_W-1:0] sel_prio;

  always_comb begin
    sel_prio = '0;
    for (int i = N - 1; i >= 0; i--) begin
      if (up_valid_i[i]) begin
        sel_prio = SEL_W'(i);
      end
    end
  end

  // A locked input keeps its valid until it fires (valid/ready rule)
  assign sel_o        = lock_ff ? sel_ff : sel_prio;
  assign down_valid_o = |up_valid_i;

  always_comb begin
    up_ready_o        = '0;
    up_ready_o[sel_o] = down_ready_i;
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      lock_ff <= 1'b0;
    end else begin
      lock_ff <= down_valid_o & ~down_ready_i;
    end
  end

  always_ff @(posedge clk) begin
    sel_ff <= sel_o;
  end

endmodule
