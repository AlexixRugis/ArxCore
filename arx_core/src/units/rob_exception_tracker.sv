module rob_exception_tracker
  import arx_core_config_pkg::*;
#(
    parameter unsigned DEPTH = 32,
    parameter unsigned CNT_W = $clog2(DEPTH + 1)
) (
    input logic clk,
    input logic arstn,

    input logic                  exc_valid_i,
    input logic [     CNT_W-1:0] exc_rob_idx_i,
    input logic [ADDR_WIDTH-1:0] exc_pc_i,
    input logic                  clear_i,

    input logic [CNT_W-1:0] rob_head_i,

    output logic                  present_o,
    output logic [ADDR_WIDTH-1:0] pc_o
);


  logic present_ff;
  logic rob_idx_ff;
  logic pc_ff;

  logic [CNT_W-1:0] cur_age;
  logic [CNT_W-1:0] next_age;
  logic exc_earlier;

  assign cur_age = (rob_idx_ff >= rob_head_i)
                    ? (rob_idx_ff - rob_head_i)
                    : (rob_idx_ff + DEPTH - rob_head_i);
  assign next_age = (exc_rob_idx_i >= rob_head_i)
                    ? (exc_rob_idx_i - rob_head_i)
                    : (exc_rob_idx_i + DEPTH - rob_head_i);
  assign exc_earlier = !present_ff || (next_age <= cur_age);

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      present_ff <= 1'b0;
    end else begin
      if (clear_i) begin
        present_ff <= 1'b0;
      end else begin
        present_ff <= exc_valid_i;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (exc_valid_i) begin
      rob_idx_ff <= exc_earlier ? exc_rob_idx_i : rob_idx_ff;
      pc_ff <= exc_earlier ? exc_pc_i : pc_ff;
    end
  end

  assign present_o = present_ff && (rob_head_i == rob_idx_ff);
  assign pc_o = pc_ff;

endmodule
