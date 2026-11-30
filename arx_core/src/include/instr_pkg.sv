package instr_pkg;

  // Major opcodes
  localparam logic [6:0] OPC_LOAD = 7'b0000011;
  localparam logic [6:0] OPC_OP_IMM = 7'b0010011;
  localparam logic [6:0] OPC_AUIPC = 7'b0010111;
  localparam logic [6:0] OPC_STORE = 7'b0100011;
  localparam logic [6:0] OPC_OP = 7'b0110011;
  localparam logic [6:0] OPC_LUI = 7'b0110111;
  localparam logic [6:0] OPC_BRANCH = 7'b1100011;
  localparam logic [6:0] OPC_JALR = 7'b1100111;
  localparam logic [6:0] OPC_JAL = 7'b1101111;

  typedef struct packed {
    logic [6:0] opcode;
    logic [4:0] rs_1;
    logic [4:0] rs_2;
    logic [4:0] rd;

    logic [2:0] funct_3;
    logic [6:0] funct_7;

    logic [31:0] imm_i;
    logic [31:0] imm_s;
    logic [31:0] imm_b;
    logic [31:0] imm_u;
    logic [31:0] imm_j;
  } instr_fields_t;

  typedef enum logic [1:0] {
    WB_NONE,
    WB_EX_RES,
    WB_MEM_RES
  } wb_type_e;

endpackage
