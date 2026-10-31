`timescale 1ns / 1ps

module btb_tb;
  import arx_core_config_pkg::*;

  localparam logic [ADDR_WIDTH-1:0] PC_A = 32'h0000_0100;
  localparam logic [ADDR_WIDTH-1:0] PC_ALIAS = PC_A + BTB_ENTRIES * 4;
  localparam logic [ADDR_WIDTH-1:0] PC_B = PC_A + 4;
  localparam logic [ADDR_WIDTH-1:0] TARGET_1 = 32'h0000_0200;
  localparam logic [ADDR_WIDTH-1:0] TARGET_2 = 32'h0000_0300;

  logic clk = 1'b0;
  logic arstn = 1'b0;

  logic lookup_en = 1'b0;
  logic [ADDR_WIDTH-1:0] lookup_pc = '0;
  logic hit;
  logic [ADDR_WIDTH-1:0] target;

  logic upd_valid = 1'b0;
  logic upd_ready;
  logic [ADDR_WIDTH-1:0] upd_pc = '0;
  logic [ADDR_WIDTH-1:0] upd_target = '0;
  logic upd_taken = 1'b0;

  int errors = 0;

  btb i_dut (
      .clk  (clk),
      .arstn(arstn),

      .lookup_en_i(lookup_en),
      .lookup_pc_i(lookup_pc),
      .hit_o      (hit),
      .target_o   (target),

      .upd_valid_i (upd_valid),
      .upd_ready_o (upd_ready),
      .upd_pc_i    (upd_pc),
      .upd_target_i(upd_target),
      .upd_taken_i (upd_taken)
  );

  always #5 clk = ~clk;

  task automatic lookup(input logic [ADDR_WIDTH-1:0] pc);
    @(negedge clk);
    lookup_en = 1'b1;
    lookup_pc = pc;
    @(negedge clk);
    lookup_en = 1'b0;
  endtask

  task automatic update(input logic [ADDR_WIDTH-1:0] pc, input logic [ADDR_WIDTH-1:0] tgt,
                        input logic taken);
    @(negedge clk);
    upd_valid  = 1'b1;
    upd_pc     = pc;
    upd_target = tgt;
    upd_taken  = taken;
    @(negedge clk);
    upd_valid = 1'b0;
  endtask

  task automatic check(input string name, input logic exp_hit,
                       input logic [ADDR_WIDTH-1:0] exp_target);
    if (hit !== exp_hit || (exp_hit && target !== exp_target)) begin
      $display("FAILED %s: hit=%b target=%h", name, hit, target);
      errors++;
    end
  endtask

  initial begin
    repeat (2) @(negedge clk);
    arstn = 1'b1;

    lookup(PC_A);
    check("empty after reset", 1'b0, '0);

    update(PC_A, TARGET_1, 1'b1);
    check("update does not change the last lookup", 1'b0, '0);
    lookup(PC_A);
    check("hit", 1'b1, TARGET_1);

    update(PC_A, TARGET_2, 1'b1);
    check("result stable until the next lookup", 1'b1, TARGET_1);
    lookup(PC_A);
    check("target overwritten", 1'b1, TARGET_2);

    lookup(PC_B);
    check("other index misses", 1'b0, '0);

    lookup(PC_ALIAS);
    check("same index, other tag misses", 1'b0, '0);
    update(PC_ALIAS, TARGET_1, 1'b1);
    lookup(PC_ALIAS);
    check("alias stored", 1'b1, TARGET_1);
    lookup(PC_A);
    check("alias evicted the entry", 1'b0, '0);

    update(PC_ALIAS, '0, 1'b0);
    lookup(PC_ALIAS);
    check("not taken drops the entry", 1'b0, '0);

    update(PC_A, TARGET_1, 1'b1);
    arstn = 1'b0;
    @(negedge clk);
    arstn = 1'b1;
    lookup(PC_A);
    check("reset clears entries", 1'b0, '0);

    if (errors == 0) begin
      $display("BTB TEST PASSED");
    end else begin
      $display("BTB TEST FAILED: %0d errors", errors);
    end
    $finish;
  end

endmodule
