module fifo #(
    parameter unsigned DATA_W = 32,
    parameter unsigned DEPTH = 2,
    parameter bit BYPASS_EN = 1,
    // 1: в полном состоянии up_ready_o = down_ready_i (приём одновременно
    //    с выдачей), ready зависит от выхода комбинационно;
    // 0: up_ready_o зависит только от заполненности (рвёт цепочки ready).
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

  logic [CNT_W-1:0] cnt_ff;
  logic [CNT_W-1:0] rd_ptr_ff;
  logic [CNT_W-1:0] wr_ptr_ff;

  logic [DATA_W-1:0] mem[DEPTH];

  assign buf_wr_en = ~bypass && up_valid_i && up_ready_o;
  assign buf_rd_en = ~bypass && down_valid_o && down_ready_i;

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      cnt_ff <= '0;
    end else begin
      if (buf_rd_en && ~buf_wr_en) begin
        cnt_ff <= cnt_ff - 1'b1;
      end else if (~buf_rd_en && buf_wr_en) begin
        cnt_ff <= cnt_ff + 1'b1;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      rd_ptr_ff <= '0;
    end else begin
      if (buf_rd_en) begin
        rd_ptr_ff <= (rd_ptr_ff == PTR_MAX) ? '0 : rd_ptr_ff + 1'b1;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      wr_ptr_ff <= '0;
    end else begin
      if (buf_wr_en) begin
        wr_ptr_ff <= (wr_ptr_ff == PTR_MAX) ? '0 : wr_ptr_ff + 1'b1;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      for (int i = 0; i < DEPTH; i = i + 1) begin
        mem[i] <= '0;
      end
    end else begin
      if (buf_wr_en) begin
        mem[wr_ptr_ff] <= up_data_i;
      end
    end
  end

  generate
    if (BYPASS_EN) begin : bypass_en
      assign up_ready_o = (cnt_ff < CNT_MAX) || (FULL_PASS_EN && down_ready_i);
      assign down_valid_o = (|cnt_ff) || up_valid_i;
      assign down_data_o = (|cnt_ff) ? mem[rd_ptr_ff] : up_data_i;

      assign bypass = (~|cnt_ff) && down_valid_o && down_ready_i;
    end else begin : bypass_dis
      assign bypass = 1'b0;
      assign up_ready_o = cnt_ff < CNT_MAX;
      assign down_data_o = mem[rd_ptr_ff];
      assign down_valid_o = |cnt_ff;
    end
  endgenerate
endmodule
