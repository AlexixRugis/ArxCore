`timescale 1ns / 1ps

module free_list_tb;
  import arx_core_config_pkg::*;

  localparam int unsigned SLOTS = PREG_COUNT - 32;

  logic clk = 1'b0;
  logic arstn = 1'b0;

  logic alloc_valid;
  logic alloc_ready = 1'b0;
  logic [PREG_WIDTH-1:0] alloc_tag;

  logic free_valid = 1'b0;
  logic free_ready;
  logic [PREG_WIDTH-1:0] free_tag = '0;

  int errors = 0;

  free_list i_dut (
      .clk  (clk),
      .arstn(arstn),

      .alloc_valid_o(alloc_valid),
      .alloc_ready_i(alloc_ready),
      .alloc_tag_o  (alloc_tag),

      .free_valid_i(free_valid),
      .free_ready_o(free_ready),
      .free_tag_i  (free_tag)
  );

  always #5 clk = ~clk;

  task automatic expect_alloc(input logic [PREG_WIDTH-1:0] tag);
    if (alloc_valid !== 1'b1 || alloc_tag !== tag) begin
      $display("FAILED alloc: valid=%b tag=%0d, expected %0d", alloc_valid, alloc_tag, tag);
      errors++;
    end
    alloc_ready = 1'b1;
    @(negedge clk);
    alloc_ready = 1'b0;
  endtask

  task automatic give_back(input logic [PREG_WIDTH-1:0] tag);
    free_valid = 1'b1;
    free_tag   = tag;
    @(negedge clk);
    free_valid = 1'b0;
  endtask

  initial begin
    repeat (2) @(negedge clk);
    arstn = 1'b1;

    if (free_ready !== 1'b0) begin
      $display("FAILED: full after reset must not accept tags");
      errors++;
    end

    for (int i = 0; i < SLOTS; i++) begin
      expect_alloc(PREG_WIDTH'(32 + i));
    end
    if (alloc_valid !== 1'b0) begin
      $display("FAILED: empty list must not offer a tag");
      errors++;
    end

    // Tags return in order; old architectural tags join the pool
    give_back(PREG_WIDTH'(5));
    give_back(PREG_WIDTH'(33));
    expect_alloc(PREG_WIDTH'(5));

    // Allocation and return in one cycle keep the count
    free_valid  = 1'b1;
    free_tag    = PREG_WIDTH'(7);
    alloc_ready = 1'b1;
    if (alloc_tag !== PREG_WIDTH'(33)) begin
      $display("FAILED: simultaneous alloc tag=%0d", alloc_tag);
      errors++;
    end
    @(negedge clk);
    free_valid  = 1'b0;
    alloc_ready = 1'b0;
    expect_alloc(PREG_WIDTH'(7));
    if (alloc_valid !== 1'b0) begin
      $display("FAILED: count is wrong after simultaneous alloc and free");
      errors++;
    end

    if (errors == 0) begin
      $display("FREE LIST TEST PASSED");
    end else begin
      $display("FREE LIST TEST FAILED: %0d errors", errors);
    end
    $finish;
  end

endmodule
