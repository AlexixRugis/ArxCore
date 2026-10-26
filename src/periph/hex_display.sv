// NUM_DIGITS seven-segment digits showing value in hex, digit 0 is the lowest nibble.
module hex_display #(
    parameter int unsigned NUM_DIGITS = 4
) (
    input  logic [4*NUM_DIGITS-1:0] value,
    output logic [             6:0] hex  [NUM_DIGITS]
);

  genvar i;
  generate
    for (i = 0; i < NUM_DIGITS; i++) begin : g_digit
      seven_seg_ind i_ind (
          .digit(value[i*4+:4]),
          .out  (hex[i])
      );
    end
  endgenerate

endmodule
