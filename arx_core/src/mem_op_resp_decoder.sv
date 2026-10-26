module mem_op_resp_decoder
  import arx_core_config_pkg::*,
         LoadStoreTypes::*;
(
    input ls_type_e op_i,
    input logic [ADDR_WIDTH-1:0] addr_i,
    input logic [XLEN-1:0] rdata_i,

    output logic [XLEN-1:0] rdata_o
);

  always_comb begin
    case (op_i)
      LOAD_WORD: begin
        rdata_o = rdata_i;
      end
      LOAD_HALFWORD: begin
        rdata_o = addr_i[1] ?
                {{16{rdata_i[31]}}, rdata_i[31:16]} :
                {{16{rdata_i[15]}}, rdata_i[15:0]};
      end
      LOAD_HALFWORD_UNSIGNED: begin
        rdata_o = addr_i[1] ? {16'b0, rdata_i[31:16]} : {16'b0, rdata_i[15:0]};
      end
      LOAD_BYTE: begin
        unique case (addr_i[1:0])
          2'b00: rdata_o = {{24{rdata_i[7]}}, rdata_i[7:0]};
          2'b01: rdata_o = {{24{rdata_i[15]}}, rdata_i[15:8]};
          2'b10: rdata_o = {{24{rdata_i[23]}}, rdata_i[23:16]};
          2'b11: rdata_o = {{24{rdata_i[31]}}, rdata_i[31:24]};
        endcase
      end
      LOAD_BYTE_UNSIGNED: begin
        unique case (addr_i[1:0])
          2'b00: rdata_o = {24'b0, rdata_i[7:0]};
          2'b01: rdata_o = {24'b0, rdata_i[15:8]};
          2'b10: rdata_o = {24'b0, rdata_i[23:16]};
          2'b11: rdata_o = {24'b0, rdata_i[31:24]};
        endcase
      end
      default: begin
        rdata_o = rdata_i;
      end
    endcase
  end

endmodule
