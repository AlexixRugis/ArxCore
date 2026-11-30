`timescale 1ns / 1ps

module fifo_tb;
  parameter int DATA_W = 8;
  parameter int DEPTH = 2;
  parameter int CLK_PERIOD = 10;
  parameter int RANDOM_TRANSACTIONS = 200;

  localparam logic [DATA_W-1:0] BASE_A = 8'h10;
  localparam logic [DATA_W-1:0] BASE_B = 8'h60;
  localparam logic [DATA_W-1:0] BASE_R = 8'hA0;

  logic              clk;
  logic              rst_n;

  logic              up_valid;
  logic              up_ready;
  logic [DATA_W-1:0] up_data;

  logic              down_valid;
  logic              down_ready;
  logic [DATA_W-1:0] down_data;

  int                errors = 0;

  fifo #(
      .DATA_W(DATA_W),
      .DEPTH (DEPTH)
  ) dut (
      .clk         (clk),
      .rst_n       (rst_n),
      .up_valid_i  (up_valid),
      .up_ready_o  (up_ready),
      .up_data_i   (up_data),
      .down_valid_o(down_valid),
      .down_ready_i(down_ready),
      .down_data_o (down_data)
  );

  initial clk = 1'b0;
  always begin
    #(CLK_PERIOD / 2) clk = ~clk;
  end

  task automatic check(input bit cond, input string msg);
    if (!cond) begin
      errors++;
      $error("[%0t] %s", $time, msg);
    end
  endtask

  task automatic tick(input int n = 1);
    repeat (n) begin
      @(posedge clk);
      #1;
    end
  endtask

  task automatic reset_dut();
    rst_n      = 1'b0;
    up_valid   = 1'b0;
    up_data    = '0;
    down_ready = 1'b0;
    repeat (3) @(posedge clk);
    @(negedge clk);
    rst_n = 1'b1;
    @(negedge clk);
  endtask

  task automatic push(input logic [DATA_W-1:0] data);
    @(negedge clk);
    up_valid = 1'b1;
    up_data  = data;
    do begin
      @(posedge clk);
    end while (!up_ready);
    @(negedge clk);
    up_valid = 1'b0;
  endtask

  task automatic pop(output logic [DATA_W-1:0] data);
    @(negedge clk);
    down_ready = 1'b1;
    while (!down_valid) @(negedge clk);
    data = down_data;
    @(posedge clk);
    @(negedge clk);
    down_ready = 1'b0;
  endtask

  task automatic fill(input logic [DATA_W-1:0] base);
    for (int i = 0; i < DEPTH; i++) begin
      push(base + i);
    end
  endtask

  task automatic check_full(input logic [DATA_W-1:0] base);
    @(negedge clk);
    check(up_ready === 1'b0, "full: up_ready_o must be low");
    check(down_valid === 1'b1, "full: down_valid_o must be high");
    check(down_data === base, "full: head data mismatch");
  endtask

  task automatic drain_and_check(input logic [DATA_W-1:0] base);
    logic [DATA_W-1:0] data;
    logic [DATA_W-1:0] expected;

    for (int i = 0; i < DEPTH; i++) begin
      pop(data);
      expected = base + i;
      check(data === expected, $sformatf(
            "drain: item %0d mismatch, got %h expected %h", i, data, expected));
      @(negedge clk);
      if (i < DEPTH - 1) begin
        check(down_valid === 1'b1, $sformatf("drain: down_valid_o dropped at item %0d", i));
      end
    end

    @(negedge clk);
    check(down_valid === 1'b0, "empty: down_valid_o must be low");
    check(up_ready === 1'b1, "empty: up_ready_o must be high");
  endtask

  task automatic producer(input int count, input logic [DATA_W-1:0] base);
    for (int i = 0; i < count; i++) begin
      @(negedge clk);
      up_valid = 1'b1;
      up_data  = base + i;
      do begin
        @(posedge clk);
      end while (!up_ready);
      @(negedge clk);
      up_valid = 1'b0;
      repeat ($urandom_range(0, 3)) @(negedge clk);
    end
  endtask

  task automatic consumer(input int count, input logic [DATA_W-1:0] base);
    logic [DATA_W-1:0] data;
    logic [DATA_W-1:0] expected;

    for (int i = 0; i < count; i++) begin
      @(negedge clk);
      down_ready = 1'b1;
      while (!down_valid) @(negedge clk);
      data = down_data;
      expected = base + i;
      check(data === expected, $sformatf(
            "random: order mismatch at item %0d, got %h expected %h", i, data, expected));
      @(posedge clk);
      @(negedge clk);
      down_ready = 1'b0;
      repeat ($urandom_range(0, 3)) @(negedge clk);
    end
  endtask

  initial begin
    $dumpvars;

    $display("Testing FIFO module (DATA_W=%0d, DEPTH=%0d)", DATA_W, DEPTH);
    $display("====================================================");

    reset_dut();
    check(up_ready === 1'b1, "reset: up_ready_o must be high");
    check(down_valid === 1'b0, "reset: down_valid_o must be low");

    fill(BASE_A);
    check_full(BASE_A);

    down_ready = 1'b0;
    tick(3);
    @(negedge clk);
    check(down_valid === 1'b1, "hold: down_valid_o must stay high");
    check(down_data === BASE_A, "hold: data must stay stable while stalled");

    drain_and_check(BASE_A);

    fill(BASE_B);
    check_full(BASE_B);
    drain_and_check(BASE_B);

    reset_dut();
    fork
      producer(RANDOM_TRANSACTIONS, BASE_R);
      consumer(RANDOM_TRANSACTIONS, BASE_R);
    join
    @(negedge clk);

    check(down_valid === 1'b0, "random: FIFO must be empty after all transactions");
    check(up_ready === 1'b1, "random: up_ready_o must be high when empty");

    $display("====================================================");
    if (errors == 0) begin
      $display("FIFO TEST PASSED");
      $finish;
    end else begin
      $fatal(1, "FIFO TEST FAILED with %0d errors", errors);
    end
  end

  parameter int TIMEOUT = 1_000_000;
  initial begin
    #(TIMEOUT);
    $fatal(1, "TIMEOUT");
  end

endmodule
