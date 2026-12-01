module rob_storage
  import arx_core_config_pkg::*;
#(
    parameter unsigned DEPTH = 32,
    parameter unsigned CNT_W = $clog2(DEPTH + 1)
) (
    input logic clk,
    input logic arstn,

    input logic wr_en_i,
    input logic [CNT_W-1:0] wr_ptr_i,
    input logic [ADDR_WIDTH-1:0] pc_i,
    input logic [PREG_WIDTH-1:0] target_preg_i,

    input logic fwnet_valid_i,
    input logic [CNT_W-1:0] fwnet_rob_idx_i,

    input logic [CNT_W-1:0] rd_ptr_i,
    output logic head_valid_o,
    output logic [ADDR_WIDTH-1:0] head_pc_o,
    output logic [PREG_WIDTH-1:0] head_target_preg_o
);

  typedef struct packed {
    logic valid;
    logic [ADDR_WIDTH-1:0] pc;
    logic [PREG_WIDTH-1:0] target_preg;
  } rob_entry_t;

  rob_entry_t mem  [DEPTH];

  rob_entry_t tail;
  assign tail = mem[wr_ptr_i];

  rob_entry_t head;
  assign head = mem[rd_ptr_i];

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      for (int i = 0; i < DEPTH; i = i + 1) begin
        mem[i].valid <= 1'b0;
      end
    end else begin
      if (wr_en_i) begin
        tail.valid <= 1'b0;
      end

      if (fwnet_valid_i) begin
        mem[fwnet_rob_idx_i].valid <= 1'b1;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (wr_en) begin
      tail.pc <= pc_i;
      tail.target_preg <= target_preg_i;
    end
  end

  assign head_valid_o = head.valid;
  assign head_pc_o = head.pc;
  assign head_target_preg_o = head.target_preg;

endmodule
