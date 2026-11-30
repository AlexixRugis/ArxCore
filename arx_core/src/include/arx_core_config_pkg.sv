package arx_core_config_pkg;
  parameter int unsigned ADDR_WIDTH = 32;
  parameter int unsigned INSN_WIDTH = 32;

  parameter int unsigned XLEN = 32;
  parameter int unsigned XLEN_BYTEW = XLEN / 8;

  parameter int unsigned EPOCH_WIDTH = 3;

  parameter int unsigned BTB_ENTRIES = 64;  // power of two

  // 32 architectural + a power of two; 4 extra cover one writer per stage and
  // one being issued, so issue never waits for a free tag
  parameter int unsigned PREG_COUNT = 36;
  parameter int unsigned PREG_WIDTH = $clog2(PREG_COUNT);
endpackage
