package branch_pkg;
  import arx_core_config_pkg::*;

  typedef enum logic {
    BRANCH_PC_IMM  = 1'b0,
    BRANCH_REG_IMM = 1'b1
  } branch_type_e;

  typedef struct packed {
    logic [ADDR_WIDTH-1:0] src_pc;
    logic [ADDR_WIDTH-1:0] tgt_pc;
    logic branch_taken;
  } redir_fields_t;

endpackage
