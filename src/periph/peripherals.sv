// Peripheral registers: out_1 (rw), timer (ro), performance counters;
// offsets in mem_map_pkg.
module peripherals
  import mem_map_pkg::*;
(
    input logic clk,
    input logic arstn,

    mem_req_if.slave   req,
    mem_resp_if.master resp,

    input logic                core_running_i,
    input pipeline_pkg::perf_t perf_events_i,

    output logic [31:0] out_1
);
  logic [31:0] address;
  logic [31:0] data;
  logic [3:0] write_mask;
  logic write_en;

  logic [REGION_OFS_W-1:0] offset;
  logic [31:0] out_data_ff;
  logic [31:0] timer_value;

  simple_dev_port i_dev_port (
      .clk  (clk),
      .arstn(arstn),

      .req (req),
      .resp(resp),

      .dev_addr_o(address),
      .dev_wdata_o(data),
      .dev_we_o(write_en),
      .dev_be_o(write_mask),
      .dev_rdata_i(out_data_ff)
  );

  timer i_timer (
      .clk  (clk),
      .arstn(arstn),

      .value(timer_value)
  );

  assign offset = address[REGION_OFS_W-1:0];

  logic        perf_hit;
  logic [31:0] perf_rdata;

  perf_counters i_perf (
      .clk  (clk),
      .arstn(arstn),

      .running_i(core_running_i),
      .events_i (perf_events_i),

      .offset_i(offset),
      .we_i    (write_en),
      .wdata_i (data),
      .be0_i   (write_mask[0]),
      .hit_o   (perf_hit),
      .rdata_o (perf_rdata)
  );

  always_ff @(posedge clk) begin
    if (perf_hit) begin
      out_data_ff <= perf_rdata;
    end else begin
      case (offset)
        PERIPH_OUT_1_OFS: out_data_ff <= out_1;
        PERIPH_TIMER_OFS: out_data_ff <= timer_value;
        default:          out_data_ff <= '0;
      endcase
    end
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      out_1 <= 32'b0;
    end else if (write_en & (offset == PERIPH_OUT_1_OFS)) begin
      for (int i = 0; i < 4; i++) begin
        if (write_mask[i]) out_1[i*8+:8] <= data[i*8+:8];
      end
    end
  end

endmodule
