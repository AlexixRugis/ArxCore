// Slave mem_req_if/mem_resp_if -> Avalon-MM master с подтверждением
// (External Bus to Avalon Bridge: read/write держатся до acknowledge,
// readdata валидна в такте acknowledge).
//
// На шину Avalon уходит смещение внутри региона: addr & OFFSET_MASK.
// Одновременно обслуживается один запрос.
module mem_if_to_avalon
  import arx_core_config_pkg::*;
#(
    parameter int unsigned AVALON_ADDR_WIDTH = 30,
    parameter logic [ADDR_WIDTH-1:0] OFFSET_MASK = 32'h0FFF_FFFF
) (
    input logic clk,
    input logic arstn,

    mem_req_if.slave   req,
    mem_resp_if.master resp,

    output logic [AVALON_ADDR_WIDTH-1:0] avalon_address,
    output logic [       XLEN_BYTEW-1:0] avalon_byte_enable,
    output logic                         avalon_read,
    output logic                         avalon_write,
    output logic [             XLEN-1:0] avalon_write_data,
    input  logic                         avalon_acknowledge,
    input  logic [             XLEN-1:0] avalon_read_data
);

  typedef enum logic [1:0] {
    S_IDLE,
    S_BUSY,
    S_RESP
  } state_e;

  state_e                  state_ff;

  logic   [ADDR_WIDTH-1:0] addr_ff;
  logic   [XLEN_BYTEW-1:0] be_ff;
  logic                    we_ff;
  logic   [      XLEN-1:0] wdata_ff;
  logic   [      XLEN-1:0] rdata_ff;
  logic   [           3:0] id_ff;

  assign req.ready = (state_ff == S_IDLE);

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      state_ff <= S_IDLE;
    end else begin
      unique case (state_ff)
        S_IDLE:  if (req.valid) state_ff <= S_BUSY;
        S_BUSY:  if (avalon_acknowledge) state_ff <= S_RESP;
        S_RESP:  if (resp.ready) state_ff <= S_IDLE;
        default: state_ff <= S_IDLE;
      endcase
    end
  end

  always_ff @(posedge clk) begin
    if (req.valid & req.ready) begin
      addr_ff  <= req.addr & OFFSET_MASK;
      be_ff    <= req.be;
      we_ff    <= req.we;
      wdata_ff <= req.wdata;
      id_ff    <= req.id;
    end
    if ((state_ff == S_BUSY) & avalon_acknowledge) begin
      rdata_ff <= avalon_read_data;
    end
  end

  assign avalon_address     = addr_ff[AVALON_ADDR_WIDTH-1:0];
  assign avalon_byte_enable = be_ff;
  assign avalon_write_data  = wdata_ff;
  assign avalon_read        = (state_ff == S_BUSY) & ~we_ff;
  assign avalon_write       = (state_ff == S_BUSY) & we_ff;

  assign resp.valid         = (state_ff == S_RESP);
  assign resp.id            = id_ff;
  assign resp.we            = we_ff;
  assign resp.error         = 1'b0;
  assign resp.rdata         = rdata_ff;

endmodule
