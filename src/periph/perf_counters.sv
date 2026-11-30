// Performance counters (32 bit, read only) behind a CTRL register:
//   CTRL bit 0 - enable (1 after reset), bit 1 - clear all counters (write 1)
// Counters run while enabled and the core is not halted. Order of the counters
// after CTRL (one word each): cycles, then the perf_t events from issue down.
module perf_counters
  import mem_map_pkg::*;
(
    input logic clk,
    input logic arstn,

    input logic                running_i,
    input pipeline_pkg::perf_t events_i,

    input  logic [REGION_OFS_W-1:0] offset_i,
    input  logic                    we_i,
    input  logic [            31:0] wdata_i,
    input  logic                    be0_i,
    output logic                    hit_o,
    output logic [            31:0] rdata_o
);

  localparam int unsigned IDX_W = $clog2(NUM_PERF_CNT + 1);

  logic                    en_ff;
  logic [            31:0] cnt_ff  [NUM_PERF_CNT];
  logic [NUM_PERF_CNT-1:0] inc;
  logic                    ctrl_we;
  logic [       IDX_W-1:0] idx;

  // MSB first: cycles, then perf_t fields in declaration order;
  // NUM_PERF_CNT must be $bits(perf_t) + 1
  assign inc = {1'b1, events_i};

  assign hit_o = (offset_i >= PERF_CTRL_OFS) && (offset_i < PERF_CTRL_OFS + 4 * (NUM_PERF_CNT + 1));
  assign idx = IDX_W'((offset_i - PERF_CTRL_OFS) >> 2);
  assign ctrl_we = we_i & be0_i & (offset_i == PERF_CTRL_OFS);

  always_comb begin
    if (idx == '0) rdata_o = {31'b0, en_ff};
    else rdata_o = cnt_ff[idx-1];
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      en_ff <= 1'b1;
    end else if (ctrl_we) begin
      en_ff <= wdata_i[0];
    end
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      for (int i = 0; i < NUM_PERF_CNT; i++) cnt_ff[i] <= '0;
    end else if (ctrl_we & wdata_i[1]) begin
      for (int i = 0; i < NUM_PERF_CNT; i++) cnt_ff[i] <= '0;
    end else if (en_ff & running_i) begin
      for (int i = 0; i < NUM_PERF_CNT; i++) begin
        if (inc[NUM_PERF_CNT-1-i]) cnt_ff[i] <= cnt_ff[i] + 1'b1;
      end
    end
  end

endmodule
