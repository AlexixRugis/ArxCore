module peripherals (
    input logic clk,
    input logic arstn,

    mem_req_if.slave   req,
    mem_resp_if.master resp,

    output logic [31:0] out_1
);
  logic [31:0] address;
  logic [31:0] data;
  logic [3:0] write_mask;
  logic write_en;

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

  Timer timer (
      .clk  (clk),
      .arstn(arstn),

      .value(timer_value)
  );

  always_ff @(posedge clk or negedge arstn) begin
    case (address[27:0])
      28'd0:   out_data_ff <= out_1;
      28'd4:   out_data_ff <= timer_value;
      default: out_data_ff <= '0;
    endcase
  end

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      out_1 <= 32'b0;
    end
    begin
      // TODO: make address calc more clean
      if (write_en & (address[27:0] == 28'b0)) begin
        if (write_mask[0]) out_1[7:0] <= data[7:0];
        if (write_mask[1]) out_1[15:8] <= data[15:8];
        if (write_mask[2]) out_1[23:16] <= data[23:16];
        if (write_mask[3]) out_1[31:24] <= data[31:24];
      end
    end
  end

endmodule
