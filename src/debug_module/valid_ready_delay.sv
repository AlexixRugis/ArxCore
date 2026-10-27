module valid_ready_delay #(
    parameter int unsigned NUM_TICKS = 10
) (
    input logic clk,
    input logic arstn,

    input  logic master_valid,
    output logic master_ready,

    output logic slave_valid,
    input  logic slave_ready
);

  generate
    if (NUM_TICKS == 0) begin : gen_no_delay
      assign slave_valid  = master_valid;
      assign master_ready = slave_ready;
    end else begin : gen_delay
      localparam int unsigned COUNTER_WIDTH = $clog2(NUM_TICKS + 1);
      logic [COUNTER_WIDTH-1:0] counter;
      logic                     pass_en;

      assign pass_en = ~|counter;

      always_ff @(posedge clk or negedge arstn) begin
        if (~arstn) begin
          counter <= '0;
        end else begin
          if (pass_en) begin
            if (master_ready & master_valid) begin
              counter <= NUM_TICKS[COUNTER_WIDTH-1:0];
            end
          end else begin
            counter <= counter - 1'b1;
          end
        end
      end

      // Join with the "delay elapsed" token
      logic [1:0] gate_ready;

      eb_join #(
          .N(2)
      ) i_gate (
          .up_valid_i({pass_en, master_valid}),
          .up_ready_o(gate_ready),
          .en_i      (2'b11),

          .down_valid_o(slave_valid),
          .down_ready_i(slave_ready)
      );

      assign master_ready = gate_ready[0];
    end
  endgenerate

endmodule
