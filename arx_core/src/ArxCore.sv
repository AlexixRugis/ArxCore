import arx_core_config_pkg::*;
import PipelineTypes::*;
import IALUTypes::*;
import LoadStoreTypes::*;
import BranchTypes::*;
import InstrTypes::*;

module ArxCore (
    input logic clk,
    input logic arstn,

    mem_req_if.master rom_req,
    mem_resp_if.slave rom_resp,

    mem_req_if.master ram_req,
    mem_resp_if.slave ram_resp,

    input  logic halt_req,
    input  logic resume_req,
    output logic halted,

    // input  logic [31:0] mem_debug_addr,
    // input  logic [31:0] mem_debug_write_data,
    // input  logic        mem_debug_wr_enable,
    // input  logic [ 3:0] mem_debug_wr_mask,
    // input  logic        mem_debug_req,
    // output logic [31:0] mem_debug_data,
    // output logic        mem_debug_ack,

    output logic [31:0] dbg_x0,
    output logic [31:0] dbg_x1,
    output logic [31:0] dbg_x2,
    output logic [31:0] dbg_x3,
    output logic [31:0] dbg_x4,
    output logic [31:0] dbg_x5,
    output logic [31:0] dbg_x6,
    output logic [31:0] dbg_x7,
    output logic [31:0] dbg_x8,
    output logic [31:0] dbg_x9,
    output logic [31:0] dbg_x10,
    output logic [31:0] dbg_x11,
    output logic [31:0] dbg_x12,
    output logic [31:0] dbg_x13,
    output logic [31:0] dbg_x14,
    output logic [31:0] dbg_x15,
    output logic [31:0] dbg_x16,
    output logic [31:0] dbg_x17,

    output logic [31:0] dbg_pc_fs1,
    output logic dbg_vld_fs1,
    output logic [31:0] dbg_pc_fs2,
    output logic dbg_vld_fs2,
    output logic [31:0] dbg_pc_id,
    output logic dbg_vld_id,
    output logic [31:0] dbg_pc_ex,
    output logic dbg_vld_ex,
    output logic [31:0] dbg_pc_mem,
    output logic dbg_vld_mem,
    output logic [31:0] dbg_pc_wb,
    output logic dbg_vld_wb
);

  logic fetch_en_ff;

  logic all_busy;
  logic if1_busy;
  logic if2_busy;
  logic id_busy;
  logic ex_busy;
  logic mem_busy;
  logic wb_busy;

  logic if2id_valid;
  logic if2id_ready;
  logic id2ex_valid;
  logic id2ex_ready;
  logic ex2mem_valid;
  logic ex2mem_ready;
  logic mem2wb_valid;
  logic mem2wb_ready;

  logic redirect_req;
  logic [ADDR_WIDTH-1:0] redirect_pc_req;

  logic redirect_resp;
  logic [ADDR_WIDTH-1:0] redirect_pc_resp;
  logic [EPOCH_WIDTH-1:0] redirect_epoch_resp;

  redir_epoch_unit i_redir_epoch_unit (
      .clk(clk),
      .arstn(arstn),
      .redirect_i(redirect_req),
      .pc_i(redirect_pc_req),

      .redirect_o(redirect_resp),
      .epoch_o(redirect_epoch_resp),
      .pc_o(redirect_pc_resp)
  );

  // FETCH STAGE

  if2id_t        if2id_data;
  assign dbg_pc_fs2 = if2id_data.pc;

  InsnFetch i_fetch (
      .clk  (clk),
      .arstn(arstn),

      .fetch_en_i(fetch_en_ff),

      // MEMORY INTERFACE
      .mem_req (rom_req),
      .mem_resp(rom_resp),
      // -----------------

      // PC SETTING
      .redir_i(redirect_resp),
      .redir_pc_i(redirect_pc_resp),
      .epoch_i(redirect_epoch_resp),
      // -----------------

      // OUT DATA
      .down_valid_o(if2id_valid),
      .down_ready_i(if2id_ready),
      .down_data_o (if2id_data),
      // -----------------

      .if1_pc_dbg_o(dbg_pc_fs1),
      .if1_busy_o  (if1_busy),
      .if2_busy_o  (if2_busy)
  );

  // -----------

  id2ex_t id2ex_data;
  assign dbg_pc_id = id2ex_data.pc;

  reg_wb_t            reg_wb;

  logic    [     2:0] id_dbg_used_regs_out[32];
  logic    [XLEN-1:0] id_dbg_x            [18];

  InsnDecodeStage decode_stage (
      .clk  (clk),
      .arstn(arstn),

      .redir_i(redirect_resp),
      .redir_epoch_i(redirect_epoch_resp),

      .up_valid_i(if2id_valid),
      .up_ready_o(if2id_ready),
      .up_data_i (if2id_data),

      .down_valid_o(id2ex_valid),
      .down_ready_i(id2ex_ready),
      .down_data_o (id2ex_data),

      .reg_wb_i(reg_wb),

      .dbg_used_regs_o(id_dbg_used_regs_out),
      .dbg_x_o(id_dbg_x),

      .busy_o(id_busy)
  );

  assign dbg_x0  = id_dbg_x[0];
  assign dbg_x1  = id_dbg_x[1];
  assign dbg_x2  = id_dbg_x[2];
  assign dbg_x3  = id_dbg_x[3];
  assign dbg_x4  = id_dbg_x[4];
  assign dbg_x5  = id_dbg_x[5];
  assign dbg_x6  = id_dbg_x[6];
  assign dbg_x7  = id_dbg_x[7];
  assign dbg_x8  = id_dbg_x[8];
  assign dbg_x9  = id_dbg_x[9];
  assign dbg_x10 = id_dbg_x[10];
  assign dbg_x11 = id_dbg_x[11];
  assign dbg_x12 = id_dbg_x[12];
  assign dbg_x13 = id_dbg_x[13];
  assign dbg_x14 = id_dbg_x[14];
  assign dbg_x15 = id_dbg_x[15];
  assign dbg_x16 = id_dbg_x[16];
  assign dbg_x17 = id_dbg_x[17];

  // EXECUTE STAGE

  ex2mem_t ex2mem_data;
  assign dbg_pc_ex = ex2mem_data.pc;

  ExecStage exec_stage (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(id2ex_valid),
      .up_ready_o(id2ex_ready),
      .up_data_i (id2ex_data),

      .down_valid_o(ex2mem_valid),
      .down_ready_i(ex2mem_ready),
      .down_data_o (ex2mem_data),

      .redir_o(redirect_req),
      .redir_pc_o(redirect_pc_req),

      .busy_o(ex_busy)
  );

  // MEMORY STAGE

  mem2wb_t mem2wb_data;
  assign dbg_pc_mem = mem2wb_data.pc;

  MemStage mem_stage (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(ex2mem_valid),
      .up_ready_o(ex2mem_ready),
      .up_data_i (ex2mem_data),

      .down_valid_o(mem2wb_valid),
      .down_ready_i(mem2wb_ready),
      .down_data_o (mem2wb_data),

      .mem_req(ram_req),

      .busy_o(mem_busy)
  );

  // WRITEBACK STAGE

  logic [ADDR_WIDTH-1:0] wb_pc_out;
  assign dbg_pc_wb = wb_pc_out;

  WriteBackStage writeback_stage (
      .clk  (clk),
      .arstn(arstn),

      .up_valid_i(mem2wb_valid),
      .up_ready_o(mem2wb_ready),
      .up_data_i (mem2wb_data),

      .reg_wb_o(reg_wb),

      .mem_resp(ram_resp),

      .pc_o(wb_pc_out),

      .busy_o(wb_busy)
  );

  // HALT controls

  assign all_busy = if1_busy | if2_busy | id_busy | ex_busy | mem_busy | wb_busy;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      fetch_en_ff <= 1'b0;
    end else begin
      if (halt_req) fetch_en_ff <= 1'b0;
      else if (resume_req) fetch_en_ff <= 1'b1;

      halted <= ~all_busy;
    end
  end

  // MEM connectivity

//   always_comb begin
//     if (~fetch_en_ff && ~all_busy) begin
//     //   ram_addr = mem_debug_addr;
//     //   ram_write_data = mem_debug_write_data;
//     //   ram_we = mem_debug_wr_enable;
//     //   ram_we_mask = mem_debug_wr_mask;
//     //   ram_req = mem_debug_req;
//     //   mem_debug_data = ram_data;
//     //   mem_debug_ack = ram_ack;

//       ram_addr = '0;
//       ram_write_data = '0;
//       ram_we = '0;
//       ram_we_mask = '0;
//       ram_req = '0;
//       mem_debug_data = '0;
//       mem_debug_ack = '0;

//       mem_mem_data_in = '0;
//       mem_mem_ack_in = 1'b0;
//     end else begin
//       ram_addr = mem_mem_addr_out;
//       ram_write_data = mem_mem_write_data_out;
//       ram_we = mem_mem_write_en_out;
//       ram_we_mask = mem_mem_write_mask_out;
//       ram_req = mem_mem_req_out;
//       mem_mem_data_in = ram_data;
//       mem_mem_ack_in = ram_ack;

//       mem_debug_data = '0;
//       mem_debug_ack = 1'b0;
//     end
//   end

  assign dbg_vld_fs1 = if1_busy;
  assign dbg_vld_fs2 = if2_busy;
  assign dbg_vld_id  = id_busy;
  assign dbg_vld_ex  = ex_busy;
  assign dbg_vld_mem = mem_busy;
  assign dbg_vld_wb  = wb_busy;

endmodule
