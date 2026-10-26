module mem_op_req_decoder
  import arx_core_config_pkg::*,
         LoadStoreTypes::*;
(
    input logic [ADDR_WIDTH-1:0] addr_i,
    input ls_type_e op_i,
    input logic [XLEN-1:0] wdata_i,

    output logic [ADDR_WIDTH-1:0] addr_o,
    output logic we_o,
    output logic [XLEN_BYTEW-1:0] be_o,
    output logic [XLEN-1:0] wdata_o
);

  assign addr_o = {addr_i[ADDR_WIDTH-1:2], 2'b00};
  assign we_o   = (op_i == STORE_BYTE) | (op_i == STORE_HALFWORD) | (op_i == STORE_WORD);

  always_comb begin
    case (op_i)
      LOAD_BYTE, LOAD_BYTE_UNSIGNED, STORE_BYTE: begin
        be_o = addr_i[1] ? (addr_i[0] ? 4'b1000 : 4'b0100) : (addr_i[0] ? 4'b0010 : 4'b0001);
      end
      LOAD_HALFWORD, LOAD_HALFWORD_UNSIGNED, STORE_HALFWORD: begin
        be_o = addr_i[1] ? 4'b1100 : 4'b0011;
      end
      LOAD_WORD, STORE_WORD: begin
        be_o = '1;
      end
      default: begin
        be_o = '0;
      end
    endcase
  end

  always_comb begin
    case (op_i)
      STORE_BYTE: begin
        wdata_o = {4{wdata_i[7:0]}};
      end
      STORE_HALFWORD: begin
        wdata_o = {2{wdata_i[15:0]}};
      end
      STORE_WORD: begin
        wdata_o = wdata_i;
      end
      default: begin
        wdata_o = wdata_i;
      end
    endcase
  end

endmodule
