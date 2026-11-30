package pipeline_pkg;
  import arx_core_config_pkg::*;
  import ialu_pkg::*;
  import load_store_pkg::*;
  import branch_pkg::*;
  import instr_pkg::*;

  // The instruction itself goes fetch -> decode as a separate response stream
  typedef struct packed {
    logic [EPOCH_WIDTH-1:0] epoch;
    logic [ADDR_WIDTH-1:0]  pc;
    logic [ADDR_WIDTH-1:0]  pred_pc;  // PC fetched after this one, checked in EX
  } if2id_t;

  typedef struct packed {
    logic [EPOCH_WIDTH-1:0] epoch;
    logic [ADDR_WIDTH-1:0]  pc;
  } redir_t;

  // Control signals decoded from the instruction
  typedef struct packed {
    logic rs1_used;
    logic rs2_used;

    logic [XLEN-1:0] imm;

    branch_type_e pc_addr_type;
    logic         pc_jump_en;

    wb_type_e wb_type;
    logic     mem_op;
    ls_type_e mem_op_type;

    logic    alu_en;
    alu_op_e alu_op;
    logic    mdu_en;
    mdu_op_e mdu_op;

    alu_src1_e arg_src_1;
    alu_src2_e arg_src_2;
  } insn_ctrl_t;

  typedef struct packed {
    logic [EPOCH_WIDTH-1:0] epoch;

    logic                  rs1_used;
    logic [PREG_WIDTH-1:0] rs1_tag;
    logic                  rs2_used;
    logic [PREG_WIDTH-1:0] rs2_tag;

    logic [XLEN-1:0] imm;

    logic [4:0]            rd;
    logic [PREG_WIDTH-1:0] rd_tag;
    logic [PREG_WIDTH-1:0] rd_old_tag;
    logic [ADDR_WIDTH-1:0] pc;
    logic [ADDR_WIDTH-1:0] pred_pc;
    branch_type_e          pc_addr_type;
    logic                  pc_jump_en;

    wb_type_e wb_type;
    logic     mem_op;
    ls_type_e mem_op_type;

    logic alu_en;
    alu_op_e alu_op;
    logic mdu_en;
    mdu_op_e mdu_op;

    alu_src1_e arg_src_1;
    alu_src2_e arg_src_2;
  } id2ex_t;

  typedef struct packed {
    logic [XLEN-1:0]       alu_res;
    logic [XLEN-1:0]       rs2;
    logic [4:0]            rd;
    logic [PREG_WIDTH-1:0] rd_tag;
    logic [PREG_WIDTH-1:0] rd_old_tag;

    logic [ADDR_WIDTH-1:0] pc;

    logic     mem_op;
    ls_type_e mem_op_type;

    wb_type_e wb_type;
  } ex2mem_t;

  typedef struct packed {
    wb_type_e wb_type;
    logic mem_op;
    ls_type_e mem_op_type;

    logic [XLEN-1:0] alu_res;

    logic [4:0]            rd;
    logic [PREG_WIDTH-1:0] rd_tag;
    logic [PREG_WIDTH-1:0] rd_old_tag;
    logic [ADDR_WIDTH-1:0] pc;
  } mem2wb_t;

  typedef struct packed {
    logic we;
    logic is_load;  // other results are already in the physical register
    logic [4:0] rd;
    logic [PREG_WIDTH-1:0] rd_tag;
    logic [PREG_WIDTH-1:0] rd_old_tag;
    logic [XLEN-1:0] data;
  } reg_wb_t;

  // Instruction leaving WB (in program order)
  typedef struct packed {
    logic                  valid;
    logic [ADDR_WIDTH-1:0] pc;
    logic                  we;
    logic [4:0]            rd;
    logic [XLEN-1:0]       data;
  } commit_t;

  // Performance events, one bit per cycle. issue, stall_raw, stall_ex and
  // stall_frontend classify every cycle at the ID -> EX boundary.
  typedef struct packed {
    logic issue;           // instruction moves ID -> EX
    logic stall_raw;       // EX waits for a source register
    logic stall_ex;        // ID is ready, EX is busy with something else
    logic stall_frontend;  // ID has no instruction to issue
    logic commit;          // instruction leaves WB
    logic redirect;        // next PC mispredicted
    logic mdu_wait;        // EX waits for MDU
    logic mem_wait;        // MEM request not accepted
    logic wb_wait;         // WB waits for a memory response
  } perf_t;

  // Debug view of the pipeline: PC and valid of every stage
  typedef struct packed {
    logic [ADDR_WIDTH-1:0] pc_if;
    logic                  vld_if;
    logic [ADDR_WIDTH-1:0] pc_id;
    logic                  vld_id;
    logic [ADDR_WIDTH-1:0] pc_ex;
    logic                  vld_ex;
    logic [ADDR_WIDTH-1:0] pc_mem;
    logic                  vld_mem;
    logic [ADDR_WIDTH-1:0] pc_wb;
    logic                  vld_wb;
  } dbg_pipe_t;

endpackage
