// Physical registers with a ready bit: a tag is not ready from its allocation
// until its value is written. Tag 0 is x0: never allocated or written.
module phys_reg_file
  import arx_core_config_pkg::*;
(
    input logic clk,
    input logic arstn,

    input  logic [PREG_WIDTH-1:0] rs_1_tag_i,
    output logic [      XLEN-1:0] rs_1_data_o,
    output logic                  rs_1_ready_o,
    input  logic [PREG_WIDTH-1:0] rs_2_tag_i,
    output logic [      XLEN-1:0] rs_2_data_o,
    output logic                  rs_2_ready_o,

    input logic                  alloc_i,
    input logic [PREG_WIDTH-1:0] alloc_tag_i,

    // EX result: written as it leaves EX, so the next instruction reads it
    input logic                  ex_wr_en_i,
    input logic [PREG_WIDTH-1:0] ex_wr_tag_i,
    input logic [      XLEN-1:0] ex_wr_data_i,

    // Loaded value
    input logic                  wb_wr_en_i,
    input logic [PREG_WIDTH-1:0] wb_wr_tag_i,
    input logic [      XLEN-1:0] wb_wr_data_i,

    input  logic [PREG_WIDTH-1:0] dbg_tag_i[18],
    output logic [      XLEN-1:0] dbg_x_o  [18]
);

  logic [XLEN-1:0] regs_ff[PREG_COUNT];
  logic [PREG_COUNT-1:0] ready_ff;

  assign rs_1_data_o  = regs_ff[rs_1_tag_i];
  assign rs_1_ready_o = ready_ff[rs_1_tag_i];
  assign rs_2_data_o  = regs_ff[rs_2_tag_i];
  assign rs_2_ready_o = ready_ff[rs_2_tag_i];

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      for (int i = 0; i < PREG_COUNT; i++) begin
        regs_ff[i] <= '0;
      end
      ready_ff <= '1;
    end else begin
      if (alloc_i) begin
        ready_ff[alloc_tag_i] <= 1'b0;
      end
      if (ex_wr_en_i) begin
        regs_ff[ex_wr_tag_i]  <= ex_wr_data_i;
        ready_ff[ex_wr_tag_i] <= 1'b1;
      end
      if (wb_wr_en_i) begin
        regs_ff[wb_wr_tag_i]  <= wb_wr_data_i;
        ready_ff[wb_wr_tag_i] <= 1'b1;
      end
    end
  end

  always_comb begin
    for (int i = 0; i < 18; i++) begin
      dbg_x_o[i] = regs_ff[dbg_tag_i[i]];
    end
  end

endmodule
