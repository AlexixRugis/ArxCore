module imdu
  import ialu_pkg::*;
#(
    parameter int unsigned XLEN = 32
) (
    input logic clk,
    input logic arstn,

    input  logic valid_in,
    output logic ready_in,

    input logic    [XLEN-1:0] arg_1_in,
    input logic    [XLEN-1:0] arg_2_in,
    input mdu_op_e            opcode_in,

    output logic [XLEN-1:0] res_out,
    output logic            valid_out,
    input  logic            ready_out
);

  logic mul_op;

  always_comb begin
    case (opcode_in)
      IMDU_MUL, IMDU_MULH, IMDU_MULHU, IMDU_MULHSU: begin
        mul_op = 1'b1;
      end
      IMDU_DIV, IMDU_DIVU, IMDU_REM, IMDU_REMU: begin
        mul_op = 1'b0;
      end
      default: begin
        mul_op = 1'b0;
      end
    endcase
  end

  // ROUTE: request -> demux by op -> divider
  //                               -> join with "divider idle" -> multiplier
  // The multiplier is combinational: a mul is accepted only when the divider is
  // idle, so unit outputs never overlap and results stay in order.

  logic [1:0] route_valid;
  logic [1:0] route_ready;
  logic [1:0] mul_join_ready;
  logic       div_idle;

  el_demux #(
      .N(2)
  ) i_route (
      .up_valid_i(valid_in),
      .up_ready_o(ready_in),
      .sel_i     (mul_op),

      .down_valid_o(route_valid),
      .down_ready_i(route_ready)
  );

  logic            mul_valid_in;
  logic            mul_ready_in;
  logic            mul_valid_out;
  logic            mul_ready_out;
  logic [XLEN-1:0] mul_res_out;

  el_join #(
      .N(2)
  ) i_mul_join (
      .up_valid_i({div_idle, route_valid[1]}),
      .up_ready_o(mul_join_ready),
      .en_i      (2'b11),

      .down_valid_o(mul_valid_in),
      .down_ready_i(mul_ready_in)
  );

  assign route_ready[1] = mul_join_ready[0];

  imul #(XLEN) i_imul (
      .valid_in(mul_valid_in),
      .ready_in(mul_ready_in),

      .arg_1_in (arg_1_in),
      .arg_2_in (arg_2_in),
      .opcode_in(opcode_in),

      .res_out  (mul_res_out),
      .valid_out(mul_valid_out),
      .ready_out(mul_ready_out)
  );

  logic            div_ready_in;
  logic            div_valid_out;
  logic            div_ready_out;
  logic [XLEN-1:0] div_res_out;

  idiv #(XLEN) i_idiv (
      .clk  (clk),
      .arstn(arstn),

      .valid_in(route_valid[0]),
      .ready_in(div_ready_in),

      .arg_1_in (arg_1_in),
      .arg_2_in (arg_2_in),
      .opcode_in(opcode_in),

      .res_out  (div_res_out),
      .valid_out(div_valid_out),
      .ready_out(div_ready_out)
  );

  assign route_ready[0] = div_ready_in;
  assign div_idle       = div_ready_in & ~div_valid_out;

  // RESULT: merge of the unit outputs (they never overlap)

  logic res_sel;

  el_merge #(
      .N(2)
  ) i_res_merge (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i({div_valid_out, mul_valid_out}),
      .up_ready_o({div_ready_out, mul_ready_out}),

      .down_valid_o(valid_out),
      .down_ready_i(ready_out),
      .sel_o       (res_sel)
  );

  assign res_out = res_sel ? div_res_out : mul_res_out;

endmodule
