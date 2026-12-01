module fifo #(
    parameter unsigned DATA_W = 32,
    parameter unsigned DEPTH = 2,
    parameter bit BYPASS_EN = 1,
    // 1: when full, up_ready_o follows down_ready_i (combinational path)
    // 0: up_ready_o depends on fill level only
    parameter bit FULL_PASS_EN = 1
) (
    // Clocks and Resets
    input  logic              clk,
    input  logic              rst_n,
    // Up link
    input  logic              up_valid_i,
    output logic              up_ready_o,
    input  logic [DATA_W-1:0] up_data_i,
    // Down Link
    output logic              down_valid_o,
    input  logic              down_ready_i,
    output logic [DATA_W-1:0] down_data_o
    // ---
);

  localparam unsigned CNT_W   = $clog2(DEPTH + 1);
  localparam unsigned CNT_MAX = DEPTH;
  localparam unsigned PTR_MAX = DEPTH - 1;

  logic bypass;
  logic buf_rd_en;
  logic buf_wr_en;

  logic [CNT_W-1:0] cnt;
  logic [CNT_W-1:0] rd_ptr;
  logic [CNT_W-1:0] wr_ptr;
  logic full;
  logic empty;

  fifo_ptr_ctrl #(
      .DEPTH(DEPTH)
  ) i_fifo_ptr_ctrl (
      .clk(clk),
      .rst_n(rst_n),
      .rd_en_i(buf_rd_en),
      .wr_en_i(buf_wr_en),
      .cnt_o(cnt),
      .rd_ptr_o(rd_ptr),
      .wr_ptr_o(wr_ptr),
      .full_o(full),
      .empty_o(empty)
  );

  logic [DATA_W-1:0] mem[DEPTH];

  assign buf_wr_en = ~bypass && up_valid_i && up_ready_o;
  assign buf_rd_en = ~bypass && down_valid_o && down_ready_i;

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      for (int i = 0; i < DEPTH; i = i + 1) begin
        mem[i] <= '0;
      end
    end else begin
      if (buf_wr_en) begin
        mem[wr_ptr] <= up_data_i;
      end
    end
  end

  generate
    if (BYPASS_EN) begin : g_bypass
      assign up_ready_o = !full || (FULL_PASS_EN && down_ready_i);
      assign down_valid_o = !empty || up_valid_i;
      assign down_data_o = !empty ? mem[rd_ptr] : up_data_i;

      assign bypass = empty && down_valid_o && down_ready_i;
    end else begin : g_no_bypass
      assign bypass = 1'b0;
      assign up_ready_o = !full;
      assign down_data_o = mem[rd_ptr];
      assign down_valid_o = !empty;
    end
  endgenerate
endmodule
