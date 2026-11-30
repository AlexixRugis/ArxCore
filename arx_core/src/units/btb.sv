// Branch target buffer: direct-mapped cache pc -> next pc, read by fetch.
// A lookup is synchronous so the array fits block RAM; the result stays stable
// until the next lookup. Only taken control flow is stored, so a hit means
// "predict taken". A prediction may be stale: EX checks every one of them.
module btb
  import arx_core_config_pkg::*;
(
    input logic clk,
    input logic arstn,

    // LOOKUP: result is for the pc of the last accepted lookup
    input  logic                  lookup_en_i,
    input  logic [ADDR_WIDTH-1:0] lookup_pc_i,
    output logic                  hit_o,
    output logic [ADDR_WIDTH-1:0] target_o,
    // -----------------

    // UPDATE CHANNEL: taken stores the target, not taken drops the entry
    input  logic                  upd_valid_i,
    output logic                  upd_ready_o,
    input  logic [ADDR_WIDTH-1:0] upd_pc_i,
    input  logic [ADDR_WIDTH-1:0] upd_target_i,
    input  logic                  upd_taken_i
    // -----------------
);

  localparam int unsigned INDEX_W = $clog2(BTB_ENTRIES);
  localparam int unsigned TAG_W = ADDR_WIDTH - INDEX_W - 2;
  localparam int unsigned TARGET_W = ADDR_WIDTH - 2;

  logic [BTB_ENTRIES-1:0] valid_ff;
  logic [TAG_W+TARGET_W-1:0] mem[BTB_ENTRIES];

  logic [INDEX_W-1:0] lookup_index;
  logic [INDEX_W-1:0] upd_index;
  logic upd_fire;

  logic entry_valid_ff;
  logic [TAG_W+TARGET_W-1:0] entry_ff;
  logic [TAG_W-1:0] lookup_tag_ff;

  assign lookup_index = lookup_pc_i[INDEX_W+1:2];
  assign upd_index    = upd_pc_i[INDEX_W+1:2];

  assign upd_ready_o  = 1'b1;
  assign upd_fire     = upd_valid_i & upd_ready_o;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      valid_ff <= '0;
    end else if (upd_fire) begin
      valid_ff[upd_index] <= upd_taken_i;
    end
  end

  always_ff @(posedge clk) begin
    if (upd_fire & upd_taken_i) begin
      mem[upd_index] <= {upd_pc_i[ADDR_WIDTH-1:INDEX_W+2], upd_target_i[ADDR_WIDTH-1:2]};
    end
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      entry_valid_ff <= 1'b0;
    end else if (lookup_en_i) begin
      entry_valid_ff <= valid_ff[lookup_index];
    end
  end

  always_ff @(posedge clk) begin
    if (lookup_en_i) begin
      entry_ff      <= mem[lookup_index];
      lookup_tag_ff <= lookup_pc_i[ADDR_WIDTH-1:INDEX_W+2];
    end
  end

  assign hit_o    = entry_valid_ff & (entry_ff[TAG_W+TARGET_W-1:TARGET_W] == lookup_tag_ff);
  assign target_o = {entry_ff[TARGET_W-1:0], 2'b00};

endmodule
