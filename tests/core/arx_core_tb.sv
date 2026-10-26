`timescale 1ns / 100ps
`default_nettype none

module arx_core_tb;

  logic [31:0] out_1;

  // Parameters
  parameter ADDR_WIDTH = 32;
  parameter XLEN = 32;
  parameter INSN_WIDTH = 32;
  parameter CLK_PERIOD = 10;  // ns
  parameter TIMEOUT_CYCLES = 200000;  // +TIMEOUT_CYCLES=<n>
  parameter TRACE_TIMEOUT = 10000;

  // See software/tests/common/test_env.h
  localparam logic [31:0] TEST_CTRL = mem_map_pkg::TEST_CTRL;
  localparam logic [31:0] TEST_CONSOLE = mem_map_pkg::TEST_CONSOLE;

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

  // TEST MONITOR: TEST_CTRL write ends the simulation, TEST_CONSOLE prints a char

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
      .BASES({mem_map_pkg::PERIPH_BASE, mem_map_pkg::RAM_BASE, mem_map_pkg::ROM_BASE}),
      .MASKS({3{mem_map_pkg::REGION_MASK}})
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

  pipeline_pkg::perf_t dbg_perf;

  peripherals periph (
      .clk(clk),
      .arstn(arstn),
      .req(xb_slv_req[2]),
      .resp(xb_slv_resp[2]),
      .core_running_i(~halted),
      .perf_events_i(dbg_perf),
      .out_1(out_1)
  );

  logic                    [31:0] dbg_x      [18];
  pipeline_pkg::dbg_pipe_t        dbg_pipe;
  pipeline_pkg::commit_t          dbg_commit;

  arx_core i_core (
      .clk  (clk),
      .arstn(arstn),

      .rom_req (xb_mst_req[0]),
      .rom_resp(xb_mst_resp[0]),
      .ram_req (xb_mst_req[1]),
      .ram_resp(xb_mst_resp[1]),

      .halt_req(halt_req),
      .resume_req(resume_req),
      .halted(halted),

      .dbg_x   (dbg_x),
      .dbg_pipe  (dbg_pipe),
      .dbg_commit(dbg_commit),
      .dbg_perf  (dbg_perf)
  );

  // -----------

  initial begin
    halt_req   <= 1'b0;
    resume_req <= 1'b1;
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
      $fdisplay(fd, "%d: %d %d %d %d %d", cycle, dbg_pipe.vld_if ? dbg_pipe.pc_if : 'x,
                dbg_pipe.vld_id ? dbg_pipe.pc_id : 'x, dbg_pipe.vld_ex ? dbg_pipe.pc_ex : 'x,
                dbg_pipe.vld_mem ? dbg_pipe.pc_mem : 'x, dbg_pipe.vld_wb ? dbg_pipe.pc_wb : 'x);
      cycle++;
    end

    $fclose(fd);
  end

  // COMMIT TRACE: +COMMIT_TRACE=<file>, one line per instruction leaving WB:
  //   <pc> <rd>|- <value>|- <cycle>   (compared by tools/refsim.py --compare)

  int commit_fd = 0;

  initial begin : commit_trace_block
    string filename;
    int cycle;

    if (!$value$plusargs("COMMIT_TRACE=%s", filename)) disable commit_trace_block;

    commit_fd = $fopen(filename, "w");
    if (commit_fd == 0) $fatal(1, "Cannot open %s", filename);

    cycle = 0;
    forever begin
      @(posedge clk);
      if (arstn && dbg_commit.valid) begin
        if (dbg_commit.we) begin
          $fdisplay(commit_fd, "%08x x%0d %08x %0d", dbg_commit.pc, dbg_commit.rd, dbg_commit.data,
                    cycle);
        end else begin
          $fdisplay(commit_fd, "%08x - - %0d", dbg_commit.pc, cycle);
        end
      end
      cycle++;
    end
  end

  final begin
    if (commit_fd != 0) $fclose(commit_fd);
  end

  // -----------

endmodule

`default_nettype wire
