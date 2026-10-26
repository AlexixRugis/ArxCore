// SoC ArxCore для DE1-SoC.
//
// Кроссбар 3 x 4:
//   masters: 0 - выборка инструкций ядра, 1 - данные ядра, 2 - DebugModule (UART)
//   slaves:  0 - ROM       0x0000_0000 (256 КБ, порт B: чтение и запись отладчиком)
//            1 - RAM       0x2000_0000 (128 КБ)
//            2 - периферия 0x4000_0000 (out_1, таймер)
//            3 - JTAG-UART 0x6000_0000 (Avalon, Platform Designer)
//   прочие адреса - error-slave кроссбара.
module top (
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

  // sw[3] = 1 - ядро работает, 0 - новые запросы ядра в память задерживаются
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
  localparam int unsigned XB_N = 4;

  mem_req_if  xb_mst_req  [XB_M] ();
  mem_resp_if xb_mst_resp [XB_M] ();
  mem_req_if  xb_slv_req  [XB_N] ();
  mem_resp_if xb_slv_resp [XB_N] ();

  crossbar #(
      .M(XB_M),
      .N(XB_N),
      .MAX_OUT(4),
      .ADDR_WIDTH(32),
      .XLEN(32),
      .ID_WIDTH(4),
      .BASES({32'h6000_0000, 32'h4000_0000, 32'h2000_0000, 32'h0000_0000}),
      .MASKS({32'hf000_0000, 32'hf000_0000, 32'hf000_0000, 32'hf000_0000})
  ) i_crossbar (
      .clk(clk_50_mhz),
      .rst_n(arstn),
      .mst_req(xb_mst_req),
      .mst_resp(xb_mst_resp),
      .slv_req(xb_slv_req),
      .slv_resp(xb_slv_resp)
  );

  // -----------

  // CORE

  mem_req_if  core_ireq ();
  mem_resp_if core_iresp ();
  mem_req_if  core_dreq ();
  mem_resp_if core_dresp ();

  logic [31:0] dbg_x1;
  logic [31:0] dbg_x2;
  logic [31:0] dbg_x3;
  logic [31:0] dbg_pc_fs1;

  ArxCore p (
      .clk  (clk_50_mhz),
      .arstn(core_reset_n),

      .rom_req (core_ireq),
      .rom_resp(core_iresp),
      .ram_req (core_dreq),
      .ram_resp(core_dresp),

      .halt_req(halt_req),
      .resume_req(resume_req),
      .halted(halted),

      .dbg_x0(),
      .dbg_x1(dbg_x1),
      .dbg_x2(dbg_x2),
      .dbg_x3(dbg_x3),
      .dbg_x4(),
      .dbg_x5(),
      .dbg_x6(),
      .dbg_x7(),
      .dbg_x8(),
      .dbg_x9(),
      .dbg_x10(),
      .dbg_x11(),
      .dbg_x12(),
      .dbg_x13(),
      .dbg_x14(),
      .dbg_x15(),
      .dbg_x16(),
      .dbg_x17(),

      .dbg_pc_fs1(dbg_pc_fs1),
      .dbg_vld_fs1(),
      .dbg_pc_fs2(),
      .dbg_vld_fs2(),
      .dbg_pc_id(),
      .dbg_vld_id(),
      .dbg_pc_ex(),
      .dbg_vld_ex(),
      .dbg_pc_mem(),
      .dbg_vld_mem(),
      .dbg_pc_wb(),
      .dbg_vld_wb()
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

  // ROM (slave 0)

  logic [31:0] rom_addr;
  logic [31:0] rom_wdata;
  logic        rom_we;
  logic [ 3:0] rom_be;
  logic [31:0] rom_rdata;

  simple_dev_port i_rom_port (
      .clk(clk_50_mhz),
      .arstn(arstn),
      .req(xb_slv_req[0]),
      .resp(xb_slv_resp[0]),
      .dev_addr_o(rom_addr),
      .dev_wdata_o(rom_wdata),
      .dev_we_o(rom_we),
      .dev_be_o(rom_be),
      .dev_rdata_i(rom_rdata)
  );

  // Порт A не используется: у него нет byte-enable для записи отладчиком
  rom rom (
      .clock_a(clk_50_mhz),
      .clock_b(clk_50_mhz),
      .address_a('0),
      .data_a('0),
      .q_a(),
      .enable_a(1'b0),
      .wren_a(1'b0),
      .address_b(rom_addr[17:2]),
      .data_b(rom_wdata),
      .q_b(rom_rdata),
      .enable_b(1'b1),
      .wren_b(rom_we),
      .byteena_b(rom_be)
  );

  // -----------

  // RAM (slave 1)

  logic [31:0] ram_addr;
  logic [31:0] ram_wdata;
  logic        ram_we;
  logic [ 3:0] ram_be;
  logic [31:0] ram_rdata;

  simple_dev_port i_ram_port (
      .clk(clk_50_mhz),
      .arstn(arstn),
      .req(xb_slv_req[1]),
      .resp(xb_slv_resp[1]),
      .dev_addr_o(ram_addr),
      .dev_wdata_o(ram_wdata),
      .dev_we_o(ram_we),
      .dev_be_o(ram_be),
      .dev_rdata_i(ram_rdata)
  );

  ram ram (
      .clock(clk_50_mhz),
      .clken(1'b1),
      .address(ram_addr[16:2]),
      .data(ram_wdata),
      .wren(ram_we),
      .byteena(ram_be),
      .q(ram_rdata)
  );

  // -----------

  // PERIPHERALS (slave 2)

  logic [31:0] out_1;

  peripherals periph (
      .clk  (clk_50_mhz),
      .arstn(arstn),
      .req  (xb_slv_req[2]),
      .resp (xb_slv_resp[2]),
      .out_1(out_1)
  );

  // -----------

  // JTAG-UART (slave 3)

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
      .req(xb_slv_req[3]),
      .resp(xb_slv_resp[3]),
      .avalon_address(jtag_uart_address),
      .avalon_byte_enable(jtag_uart_byte_enable),
      .avalon_read(jtag_uart_read),
      .avalon_write(jtag_uart_write),
      .avalon_write_data(jtag_uart_write_data),
      .avalon_acknowledge(jtag_uart_ack),
      .avalon_read_data(jtag_uart_read_data)
  );

  jtag_uart jtag_uart (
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

  // DEBUG MODULE (master 2, UART)

  logic halt_req_debug_mod;
  logic resume_req_debug_mod;

  assign halt_req   = halt_req_debug_mod | ~btnn[1];
  assign resume_req = resume_req_debug_mod | ~btnn[2];

  logic [7:0] from_uart_data;
  logic       from_uart_valid;
  logic       from_uart_ready;
  logic       from_uart_error;
  logic [7:0] to_uart_data;
  logic       to_uart_ready;
  logic       to_uart_valid;

  uart uart (
      .clk_clk(clk_50_mhz),
      .reset_reset_n(arstn),
      .rs232_0_from_uart_ready(from_uart_ready),
      .rs232_0_from_uart_data(from_uart_data),
      .rs232_0_from_uart_valid(from_uart_valid),
      .rs232_0_from_uart_error(from_uart_error),
      .rs232_0_to_uart_data(to_uart_data),
      .rs232_0_to_uart_error(1'b0),
      .rs232_0_to_uart_valid(to_uart_valid),
      .rs232_0_to_uart_ready(to_uart_ready),
      .rs232_0_UART_RXD(uart_rx),
      .rs232_0_UART_TXD(uart_tx)
  );

  logic to_uart_ready_delay;
  logic to_uart_valid_delay;

  ValidReadyDelay #(
      .NUM_TICKS(6000)
  ) valid_ready_delay_inst (
      .clk(clk_50_mhz),
      .arstn(arstn),
      .slave_ready(to_uart_ready),
      .slave_valid(to_uart_valid),
      .master_ready(to_uart_ready_delay),
      .master_valid(to_uart_valid_delay)
  );

  DebugModule debugModule (
      .clk  (clk_50_mhz),
      .arstn(arstn),

      .input_valid(from_uart_valid),
      .input_ready(from_uart_ready),
      .input_error(from_uart_error),
      .input_byte (from_uart_data),

      .send_byte (to_uart_data),
      .send_valid(to_uart_valid_delay),
      .send_ready(to_uart_ready_delay),

      .halt_req  (halt_req_debug_mod),
      .resume_req(resume_req_debug_mod),
      .is_halted (halted),

      .mem_req (xb_mst_req[2]),
      .mem_resp(xb_mst_resp[2]),

      .soft_reset_n(soft_reset_n)
  );

  // -----------

  // INDICATION
  // sw[2:0]: 000 - out_1, 001..011 - x1..x3, 100 - PC (IF1), 101 - данные ROM

  logic [31:0] digit;

  always_comb begin
    case (sw[2:0])
      3'b000:  digit = out_1;
      3'b001:  digit = dbg_x1;
      3'b010:  digit = dbg_x2;
      3'b011:  digit = dbg_x3;
      3'b100:  digit = dbg_pc_fs1;
      3'b101:  digit = rom_rdata;
      default: digit = 32'hffffffff;
    endcase
  end

  SevenSegmentInd ind_0 (
      .digit(digit[3:0]),
      .out  (hex_0)
  );
  SevenSegmentInd ind_1 (
      .digit(digit[7:4]),
      .out  (hex_1)
  );
  SevenSegmentInd ind_2 (
      .digit(digit[11:8]),
      .out  (hex_2)
  );
  SevenSegmentInd ind_3 (
      .digit(digit[15:12]),
      .out  (hex_3)
  );

  assign led_clk     = 1'b0;
  assign led_state_0 = sw[3];
  assign led_state_1 = halted;
  assign led_state_2 = 1'b0;
  assign led_state_3 = 1'b0;

  assign pio_leds = pio_out[3:0];

endmodule
