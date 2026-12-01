module fifo_ptr_ctrl #(
    parameter unsigned DEPTH = 8,
    parameter unsigned CNT_W   = $clog2(DEPTH + 1)
) (
    input logic clk,
    input logic rst_n,

    input logic rd_en_i,
    input logic wr_en_i,

    output logic [CNT_W-1:0] cnt_o,
    output logic [CNT_W-1:0] rd_ptr_o,
    output logic [CNT_W-1:0] wr_ptr_o,
    output logic full_o,
    output logic empty_o
);
  localparam unsigned CNT_MAX = DEPTH;
  localparam unsigned PTR_MAX = DEPTH - 1;

  logic [CNT_W-1:0] cnt_ff;
  logic [CNT_W-1:0] rd_ptr_ff;
  logic [CNT_W-1:0] wr_ptr_ff;

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      cnt_ff <= '0;
    end else begin
      if (rd_en_i && ~wr_en_i) begin
        cnt_ff <= cnt_ff - 1'b1;
      end else if (~rd_en_i && wr_en_i) begin
        cnt_ff <= cnt_ff + 1'b1;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      rd_ptr_ff <= '0;
    end else begin
      if (rd_en_i) begin
        rd_ptr_ff <= (rd_ptr_ff == PTR_MAX) ? '0 : rd_ptr_ff + 1'b1;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      wr_ptr_ff <= '0;
    end else begin
      if (wr_en_i) begin
        wr_ptr_ff <= (wr_ptr_ff == PTR_MAX) ? '0 : wr_ptr_ff + 1'b1;
      end
    end
  end

  assign cnt_o = cnt_ff;
  assign rd_ptr_o = rd_ptr_ff;
  assign wr_ptr_o = wr_ptr_ff;

  assign full_o = (cnt_ff == CNT_MAX);
  assign empty_o = ~|cnt_ff;

endmodule
