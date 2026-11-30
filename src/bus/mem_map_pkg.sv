
package mem_map_pkg;

  // SoC memory map. Software copies: software/arx_hal/linker.ld, syscalls.c,
  // software/tests/common/test_env.h, tools/refsim.py.
  localparam logic [31:0] REGION_MASK = 32'hF000_0000;
  localparam int unsigned REGION_OFS_W = 28;

  localparam logic [31:0] ROM_BASE = 32'h0000_0000;  // 256 KB
  localparam logic [31:0] RAM_BASE = 32'h2000_0000;  // 128 KB
  localparam logic [31:0] PERIPH_BASE = 32'h4000_0000;
  localparam logic [31:0] JTAG_UART_BASE = 32'h6000_0000;

  // Crossbar slave indices
  localparam int unsigned SLV_ROM = 0;
  localparam int unsigned SLV_RAM = 1;
  localparam int unsigned SLV_PERIPH = 2;
  localparam int unsigned SLV_JTAG_UART = 3;
  localparam int unsigned NUM_SLAVES = 4;

  // Peripheral register offsets
  localparam logic [REGION_OFS_W-1:0] PERIPH_OUT_1_OFS = 'h0;
  localparam logic [REGION_OFS_W-1:0] PERIPH_TIMER_OFS = 'h4;
  // Performance counters: CTRL, then NUM_PERF_CNT counters (see perf_counters)
  localparam logic [REGION_OFS_W-1:0] PERF_CTRL_OFS = 'h100;
  localparam int unsigned NUM_PERF_CNT = 10;
  // Simulation only: watched by testbenches, see software/tests/common/test_env.h
  localparam logic [31:0] TEST_CTRL = PERIPH_BASE + 32'hF0;
  localparam logic [31:0] TEST_CONSOLE = PERIPH_BASE + 32'hF4;

  localparam int unsigned MAX_REGIONS = 4;
  typedef logic [MAX_REGIONS*32-1:0] region_vec_t;

  // Region i: (addr & MASKS[i]) == BASES[i]. Region 0 is in the low 32 bits:
  //   .BASES({32'h8000_0000, 32'h0000_0000}) -> region0 = 0x0000_0000
  // Returns the region index, or n if unmapped. Lower index wins on overlap.
  function automatic int unsigned region_lookup(input logic [31:0] addr, input region_vec_t bases,
                                                input region_vec_t masks, input int unsigned n);
    region_lookup = n;
    for (int i = int'(n) - 1; i >= 0; i--)
    if ((addr & masks[i*32+:32]) == bases[i*32+:32]) region_lookup = i;
  endfunction

endpackage
