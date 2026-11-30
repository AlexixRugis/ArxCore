// ArxCore SoC for DE1-SoC. Memory map and slave indices: mem_map_pkg.
// Crossbar 3 x 4:
//   masters: 0 - core fetch, 1 - core data, 2 - UART debugger
//   slaves:  ROM, RAM, peripherals (out_1, timer), JTAG-UART (Avalon)
//   other addresses - crossbar error slave
module top
  import mem_map_pkg::*;
(
    input logic clk_50_mhz,
    input logic arstn,

    input  logic uart_rx,
    output logic uart_tx,

    input  logic [3:0] btnn,
    input  logic [3:0] sw,
    output logic [6:0] hex_0,
    output logic [6:0] hex_1,
    output logic [6:0] hex_2,
    output logic [6:0] hex_3,

    output logic led_clk,
    output logic led_state_0,
    output logic led_state_1,
    output logic led_state_2,
    output logic led_state_3,

    output logic [3:0] pio_leds
);

  // sw[3] = 0 pauses core memory requests
  logic clk_en;
  assign clk_en = sw[3];

  logic halted;
  logic halt_req;
  logic resume_req;
  logic soft_reset_n;
  logic core_reset_n;

  assign core_reset_n = soft_reset_n & arstn;

  // CROSSBAR

  localparam int unsigned XB_M = 3;

  mem_req_if xb_mst_req[XB_M] ();
  mem_resp_if xb_mst_resp[XB_M] ();
  mem_req_if xb_slv_req[NUM_SLAVES] ();
  mem_resp_if xb_slv_resp[NUM_SLAVES] ();

  crossbar #(
      .M(XB_M),
      .N(NUM_SLAVES),
      .MAX_OUT(4),
      .ADDR_WIDTH(32),
      .XLEN(32),
      .ID_WIDTH(4),
      .BASES({JTAG_UART_BASE, PERIPH_BASE, RAM_BASE, ROM_BASE}),
      .MASKS({REGION_MASK, REGION_MASK, REGION_MASK, REGION_MASK})
  ) i_crossbar (
      .clk(clk_50_mhz),
      .rst_n(arstn),
      .mst_req(xb_mst_req),
      .mst_resp(xb_mst_resp),
      .slv_req(xb_slv_req),
      .slv_resp(xb_slv_resp)
  );

  // -----------

  // CORE (masters 0, 1)

  mem_req_if core_ireq ();
  mem_resp_if core_iresp ();
  mem_req_if core_dreq ();
  mem_resp_if core_dresp ();

  logic                    [31:0] dbg_x      [18];
  pipeline_pkg::dbg_pipe_t        dbg_pipe;
  pipeline_pkg::commit_t          dbg_commit;
  pipeline_pkg::perf_t            dbg_perf;

  arx_core i_core (
      .clk  (clk_50_mhz),
      .arstn(core_reset_n),

      .rom_req (core_ireq),
      .rom_resp(core_iresp),
      .ram_req (core_dreq),
      .ram_resp(core_dresp),

      .halt_req(halt_req),
      .resume_req(resume_req),
      .halted(halted),

      .dbg_x   (dbg_x),
      .dbg_pipe  (dbg_pipe),
      .dbg_commit(dbg_commit),
      .dbg_perf  (dbg_perf)
  );

  mem_if_gate i_core_igate (
      .en_i   (clk_en),
      .up_req (core_ireq),
      .up_resp(core_iresp),
      .dn_req (xb_mst_req[0]),
      .dn_resp(xb_mst_resp[0])
  );

  mem_if_gate i_core_dgate (
      .en_i   (clk_en),
      .up_req (core_dreq),
      .up_resp(core_dresp),
      .dn_req (xb_mst_req[1]),
      .dn_resp(xb_mst_resp[1])
  );

  // -----------

  // UART DEBUGGER (master 2)

  logic halt_req_debug;
  logic resume_req_debug;

  assign halt_req   = halt_req_debug | ~btnn[1];
  assign resume_req = resume_req_debug | ~btnn[2];

  debug_uart i_debug_uart (
      .clk  (clk_50_mhz),
      .arstn(arstn),

      .uart_rx(uart_rx),
      .uart_tx(uart_tx),

      .halt_req  (halt_req_debug),
      .resume_req(resume_req_debug),
      .is_halted (halted),

      .mem_req (xb_mst_req[2]),
      .mem_resp(xb_mst_resp[2]),

      .soft_reset_n(soft_reset_n)
  );

  // -----------

  // MEMORY

  logic [31:0] rom_rdata;

  rom_slave i_rom (
      .clk        (clk_50_mhz),
      .arstn      (arstn),
      .req        (xb_slv_req[SLV_ROM]),
      .resp       (xb_slv_resp[SLV_ROM]),
      .dbg_rdata_o(rom_rdata)
  );

  ram_slave i_ram (
      .clk  (clk_50_mhz),
      .arstn(arstn),
      .req  (xb_slv_req[SLV_RAM]),
      .resp (xb_slv_resp[SLV_RAM])
  );

  // -----------

  // PERIPHERALS

  logic [31:0] out_1;

  peripherals i_periph (
      .clk(clk_50_mhz),
      .arstn(arstn),
      .req(xb_slv_req[SLV_PERIPH]),
      .resp(xb_slv_resp[SLV_PERIPH]),
      .core_running_i(~halted),
      .perf_events_i(dbg_perf),
      .out_1(out_1)
  );

  // -----------

  // JTAG-UART (Platform Designer system behind an Avalon bridge)

  logic [29:0] jtag_uart_address;
  logic [ 3:0] jtag_uart_byte_enable;
  logic        jtag_uart_read;
  logic        jtag_uart_write;
  logic [31:0] jtag_uart_write_data;
  logic [31:0] jtag_uart_read_data;
  logic        jtag_uart_ack;
  logic [ 7:0] pio_out;

  mem_if_to_avalon i_jtag_uart_port (
      .clk(clk_50_mhz),
      .arstn(arstn),
      .req(xb_slv_req[SLV_JTAG_UART]),
      .resp(xb_slv_resp[SLV_JTAG_UART]),
      .avalon_address(jtag_uart_address),
      .avalon_byte_enable(jtag_uart_byte_enable),
      .avalon_read(jtag_uart_read),
      .avalon_write(jtag_uart_write),
      .avalon_write_data(jtag_uart_write_data),
      .avalon_acknowledge(jtag_uart_ack),
      .avalon_read_data(jtag_uart_read_data)
  );

  jtag_uart i_jtag_uart (
      .clk_clk(clk_50_mhz),
      .reset_reset_n(arstn),
      .bridge_address(jtag_uart_address),
      .bridge_byte_enable(jtag_uart_byte_enable),
      .bridge_read(jtag_uart_read),
      .bridge_write(jtag_uart_write),
      .bridge_write_data(jtag_uart_write_data),
      .bridge_acknowledge(jtag_uart_ack),
      .bridge_read_data(jtag_uart_read_data),
      .pio_export(pio_out)
  );

  // -----------

  // INDICATION
  // sw[2:0]: 000 out_1, 001..011 x1..x3, 100 fetch PC, 101 ROM data

  logic [31:0] digit;
  logic [ 6:0] hex   [4];

  always_comb begin
    case (sw[2:0])
      3'b000:  digit = out_1;
      3'b001:  digit = dbg_x[1];
      3'b010:  digit = dbg_x[2];
      3'b011:  digit = dbg_x[3];
      3'b100:  digit = dbg_pipe.pc_if;
      3'b101:  digit = rom_rdata;
      default: digit = 32'hffffffff;
    endcase
  end

  hex_display #(
      .NUM_DIGITS(4)
  ) i_hex_display (
      .value(digit[15:0]),
      .hex  (hex)
  );

  assign hex_0       = hex[0];
  assign hex_1       = hex[1];
  assign hex_2       = hex[2];
  assign hex_3       = hex[3];

  assign led_clk     = 1'b0;
  assign led_state_0 = sw[3];
  assign led_state_1 = halted;
  assign led_state_2 = 1'b0;
  assign led_state_3 = 1'b0;

  assign pio_leds    = pio_out[3:0];

endmodule
