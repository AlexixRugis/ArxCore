// Halt/resume: fetch is enabled by resume_i and disabled by halt_i;
// halted_o is set once the pipeline is empty.
module halt_ctrl (
    input logic clk,
    input logic arstn,

    input logic halt_i,
    input logic resume_i,
    input logic busy_i,

    output logic fetch_en_o,
    output logic halted_o
);

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      fetch_en_o <= 1'b0;
      halted_o   <= 1'b1;
    end else begin
      if (halt_i) fetch_en_o <= 1'b0;
      else if (resume_i) fetch_en_o <= 1'b1;

      halted_o <= ~busy_i;
    end
  end

endmodule
