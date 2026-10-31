package arx_core_config_pkg;
  parameter int unsigned ADDR_WIDTH = 32;
  parameter int unsigned INSN_WIDTH = 32;

  parameter int unsigned XLEN = 32;
  parameter int unsigned XLEN_BYTEW = XLEN / 8;

  parameter int unsigned EPOCH_WIDTH = 3;

  parameter int unsigned BTB_ENTRIES = 64;  // power of two
endpackage
