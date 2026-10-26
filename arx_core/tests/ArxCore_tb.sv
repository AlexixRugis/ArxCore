`timescale 1ns / 100ps

module ArxCore_tb;

  logic [31:0] out_1;

  // Parameters
  parameter ADDR_WIDTH = 32;
  parameter XLEN = 32;
  parameter INSN_WIDTH = 32;
  parameter CLK_PERIOD = 10;  // ns
  parameter TIMEOUT_CYCLES = 200000;  // переопределяется +TIMEOUT_CYCLES=<n>
  parameter TRACE_TIMEOUT = 10000;

  // Регистры тестового окружения (см. software/tests/common/test_env.h)
  localparam logic [31:0] TEST_CTRL = 32'h4000_00F0;
  localparam logic [31:0] TEST_CONSOLE = 32'h4000_00F4;

  // CLOCK AND RESET
  logic            clk;
  logic            arstn;

  logic [    31:0] prog_memory[0:262143];
  logic [XLEN-1:0] memory     [0:262143];

  initial begin
    clk <= 1'b0;
    forever begin
      #(CLK_PERIOD / 2) clk <= ~clk;
    end
  end

  initial begin
    arstn <= 1'b0;
    repeat (10) @(posedge clk);
    arstn <= 1'b1;

    $monitor("OUT: %0d (0x%08h)", out_1, out_1);
  end

  initial begin
    int timeout_cycles;

    if (!$value$plusargs("TIMEOUT_CYCLES=%d", timeout_cycles)) timeout_cycles = TIMEOUT_CYCLES;

    repeat (timeout_cycles) @(posedge clk);
    $display("TEST TIMEOUT: no result after %0d cycles", timeout_cycles);
    $finish();
  end

  // -----------

  // TEST MONITOR: запись программы в TEST_CTRL завершает симуляцию,
  // запись в TEST_CONSOLE печатает символ.

  logic periph_wr;
  assign periph_wr = xb_slv_req[2].valid && xb_slv_req[2].ready && xb_slv_req[2].we;

  always_ff @(posedge clk) begin
    if (arstn && periph_wr) begin
      if (xb_slv_req[2].addr == TEST_CONSOLE) begin
        $write("%c", xb_slv_req[2].wdata[7:0]);
      end else if (xb_slv_req[2].addr == TEST_CTRL) begin
        if (xb_slv_req[2].wdata == 32'd1) begin
          $display("TEST PASSED");
        end else begin
          $display("TEST FAILED: check %0d", xb_slv_req[2].wdata >> 1);
        end
        $finish();
      end
    end
  end

  // -----------

  logic clk_en;
  always_comb clk_en = 1'b1;

  logic        halted;
  logic        halt_req;
  logic        resume_req;

  logic [31:0] rom_addr;
  logic [31:0] rom_val;

  logic [31:0] ram_addr;
  logic [31:0] ram_val;
  logic [31:0] ram_write_data;
  logic        ram_we;
  logic [ 3:0] ram_mask;

  mem_req_if xb_mst_req[2] ();
  mem_resp_if xb_mst_resp[2] ();
  mem_req_if xb_slv_req[3] ();
  mem_resp_if xb_slv_resp[3] ();

  crossbar #(
      .M(2),
      .N(3),
      .MAX_OUT(4),
      .ADDR_WIDTH(32),
      .XLEN(32),
      .ID_WIDTH(4),
      .BASES({32'h4000_0000, 32'h2000_0000, 32'h0000_0000}),
      .MASKS({32'hf000_0000, 32'hf000_0000, 32'hf000_0000})
  ) i_crossbar (
      .clk(clk),
      .rst_n(arstn),
      .mst_req(xb_mst_req),
      .mst_resp(xb_mst_resp),
      .slv_req(xb_slv_req),
      .slv_resp(xb_slv_resp)
  );

  simple_dev_port i_rom_port (
      .clk(clk),
      .arstn(arstn),
      .req(xb_slv_req[0]),
      .resp(xb_slv_resp[0]),
      .dev_addr_o(rom_addr),
      .dev_wdata_o(),
      .dev_we_o(),
      .dev_be_o(),
      .dev_rdata_i(rom_val)
  );

  simple_dev_port i_ram_port (
      .clk(clk),
      .arstn(arstn),
      .req(xb_slv_req[1]),
      .resp(xb_slv_resp[1]),
      .dev_addr_o(ram_addr),
      .dev_wdata_o(ram_write_data),
      .dev_we_o(ram_we),
      .dev_be_o(ram_mask),
      .dev_rdata_i(ram_val)
  );

  peripherals periph (
      .clk  (clk),
      .arstn(arstn),
      .req  (xb_slv_req[2]),
      .resp (xb_slv_resp[2]),
      .out_1(out_1)
  );

  logic [31:0] dbg_x0;
  logic [31:0] dbg_x1;
  logic [31:0] dbg_x2;
  logic [31:0] dbg_x3;
  logic [31:0] dbg_x4;
  logic [31:0] dbg_x5;
  logic [31:0] dbg_x6;
  logic [31:0] dbg_x7;
  logic [31:0] dbg_x8;
  logic [31:0] dbg_x9;
  logic [31:0] dbg_x10;
  logic [31:0] dbg_x11;
  logic [31:0] dbg_x12;
  logic [31:0] dbg_x13;
  logic [31:0] dbg_x14;
  logic [31:0] dbg_x15;
  logic [31:0] dbg_x16;
  logic [31:0] dbg_x17;
  logic [31:0] dbg_pc_fs1;
  logic        dbg_vld_fs1;
  logic [31:0] dbg_pc_fs2;
  logic        dbg_vld_fs2;
  logic [31:0] dbg_pc_id;
  logic        dbg_vld_id;
  logic [31:0] dbg_pc_ex;
  logic        dbg_vld_ex;
  logic [31:0] dbg_pc_mem;
  logic        dbg_vld_mem;
  logic [31:0] dbg_pc_wb;
  logic        dbg_vld_wb;


  // logic [31:0] mem_debug_addr;
  // logic [31:0] mem_debug_write_data;
  // logic        mem_debug_wr_enable;
  // logic [ 3:0] mem_debug_wr_mask;
  // logic        mem_debug_req;
  // logic [31:0] mem_debug_data;
  // logic        mem_debug_ack;

  ArxCore p (
      .clk  (clk),
      .arstn(arstn),

      .rom_req (xb_mst_req[0]),
      .rom_resp(xb_mst_resp[0]),
      .ram_req (xb_mst_req[1]),
      .ram_resp(xb_mst_resp[1]),

      .halt_req(halt_req),
      .resume_req(resume_req),
      .halted(halted),

      // .mem_debug_addr(mem_debug_addr),
      // .mem_debug_write_data(mem_debug_write_data),
      // .mem_debug_wr_enable(mem_debug_wr_enable),
      // .mem_debug_wr_mask(mem_debug_wr_mask),
      // .mem_debug_req(mem_debug_req),
      // .mem_debug_data(mem_debug_data),
      // .mem_debug_ack(mem_debug_ack),

      .dbg_x0(dbg_x0),
      .dbg_x1(dbg_x1),
      .dbg_x2(dbg_x2),
      .dbg_x3(dbg_x3),
      .dbg_x4(dbg_x4),
      .dbg_x5(dbg_x5),
      .dbg_x6(dbg_x6),
      .dbg_x7(dbg_x7),
      .dbg_x8(dbg_x8),
      .dbg_x9(dbg_x9),
      .dbg_x10(dbg_x10),
      .dbg_x11(dbg_x11),
      .dbg_x12(dbg_x12),
      .dbg_x13(dbg_x13),
      .dbg_x14(dbg_x14),
      .dbg_x15(dbg_x15),
      .dbg_x16(dbg_x16),
      .dbg_x17(dbg_x17),
      .dbg_pc_fs1(dbg_pc_fs1),
      .dbg_vld_fs1(dbg_vld_fs1),
      .dbg_pc_fs2(dbg_pc_fs2),
      .dbg_vld_fs2(dbg_vld_fs2),
      .dbg_pc_id(dbg_pc_id),
      .dbg_vld_id(dbg_vld_id),
      .dbg_pc_ex(dbg_pc_ex),
      .dbg_vld_ex(dbg_vld_ex),
      .dbg_pc_mem(dbg_pc_mem),
      .dbg_vld_mem(dbg_vld_mem),
      .dbg_pc_wb(dbg_pc_wb),
      .dbg_vld_wb(dbg_vld_wb)
  );

  // -----------

  initial begin
    halt_req   <= 1'b0;
    resume_req <= 1'b1;

    //mem_debug_req <= 1'b0;
  end

  // ROM emul

  initial begin
    string filename;

    if (!$value$plusargs("FIRMWARE_PATH=%s", filename)) begin
      $fatal(1, "No firmware path provided with +FIRMWARE_PATH.");
    end

    $display(filename);
    $readmemh(filename, prog_memory);
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
    end else begin
      rom_val <= prog_memory[rom_addr[19:2]];
    end
  end
  // -----------

  // RAM EMUL


  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      for (int i = 0; i <= 262143; i = i + 1) begin
        memory[i] <= '0;
      end
    end else begin
      ram_val <= memory[ram_addr[19:2]];
      if (ram_we) begin
        //$display("RAM WRITE: *%h = %h, mask = %b", ram_addr[19:2], ram_write_data, ram_mask);
        if (ram_mask[0]) memory[ram_addr[19:2]][7:0] <= ram_write_data[7:0];
        if (ram_mask[1]) memory[ram_addr[19:2]][15:8] <= ram_write_data[15:8];
        if (ram_mask[2]) memory[ram_addr[19:2]][23:16] <= ram_write_data[23:16];
        if (ram_mask[3]) memory[ram_addr[19:2]][31:24] <= ram_write_data[31:24];
      end
    end
  end

  // -----------

  // DBG

  initial begin : trace_block
    int fd;
    int cycle;

    if ($test$plusargs("NOTRACE")) disable trace_block;

    fd = $fopen("trace.log", "w");

    cycle = 0;
    while (cycle < TRACE_TIMEOUT) begin
      @(posedge clk);
      $fdisplay(fd, "%d: %d %d %d %d %d %d", cycle, dbg_vld_fs1 ? dbg_pc_fs1 : 'x,
                dbg_vld_fs2 ? dbg_pc_fs2 : 'x, dbg_vld_id ? dbg_pc_id : 'x,
                dbg_vld_ex ? dbg_pc_ex : 'x, dbg_vld_mem ? dbg_pc_mem : 'x,
                dbg_vld_wb ? dbg_pc_wb : 'x);
      cycle++;
    end

    $fclose(fd);
  end

  // -----------

endmodule
