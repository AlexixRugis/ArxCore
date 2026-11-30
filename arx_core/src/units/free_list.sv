// Free physical registers as a token queue: issue takes a tag, commit returns
// the old tag of rd. After reset it holds the tags above the architectural ones.
// PREG_COUNT - 32 must be a power of two.
module free_list
  import arx_core_config_pkg::*;
(
    input logic clk,
    input logic arstn,

    output logic                  alloc_valid_o,
    input  logic                  alloc_ready_i,
    output logic [PREG_WIDTH-1:0] alloc_tag_o,

    input  logic                  free_valid_i,
    output logic                  free_ready_o,
    input  logic [PREG_WIDTH-1:0] free_tag_i
);

  localparam int unsigned SLOTS = PREG_COUNT - 32;
  localparam int unsigned PTR_W = $clog2(SLOTS);

  logic [PREG_WIDTH-1:0] slots_ff[SLOTS];
  logic [PTR_W-1:0] head_ff;
  logic [PTR_W-1:0] tail_ff;
  logic [PTR_W:0] count_ff;

  logic alloc_fire;
  logic free_fire;

  assign alloc_valid_o = count_ff != '0;
  assign free_ready_o  = count_ff != (PTR_W + 1)'(SLOTS);
  assign alloc_tag_o   = slots_ff[head_ff];

  assign alloc_fire    = alloc_valid_o & alloc_ready_i;
  assign free_fire     = free_valid_i & free_ready_o;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      for (int i = 0; i < SLOTS; i++) begin
        slots_ff[i] <= PREG_WIDTH'(32 + i);
      end
      head_ff  <= '0;
      tail_ff  <= '0;
      count_ff <= (PTR_W + 1)'(SLOTS);
    end else begin
      if (alloc_fire) begin
        head_ff <= head_ff + 1'b1;
      end
      if (free_fire) begin
        slots_ff[tail_ff] <= free_tag_i;
        tail_ff           <= tail_ff + 1'b1;
      end
      count_ff <= count_ff + (PTR_W + 1)'(free_fire) - (PTR_W + 1)'(alloc_fire);
    end
  end

  // synthesis translate_off
  always @(posedge clk) begin
    if (arstn & free_valid_i & ~free_ready_o) begin
      $fatal(1, "free_list: more tags returned than allocated");
    end
  end
  // synthesis translate_on

endmodule
