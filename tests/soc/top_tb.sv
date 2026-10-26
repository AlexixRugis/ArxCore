`timescale 1ns / 1ps

// Сквозной тест SoC (src/top.sv) с IP Altera, как run_elf_fpga.sh:
// по UART-линии через debug_module останавливаем ядро, загружаем программу
// в ROM, читаем её обратно, проверяем доступ отладчика к RAM и JTAG-UART
// (через mem_if_to_avalon), сбрасываем и запускаем ядро. Программа сообщает
// результат записью в TEST_CTRL (см. software/tests/common/test_env.h).
//
// Плюсарги: +FIRMWARE_PATH=<hex, 1 байт в строке> +FW_SIZE=<байт>
module top_tb;

  localparam int CLK_HALF = 10;  // 50 МГц
  localparam int BIT_TICKS = 434;  // 115200 бод (BAUD_TICK_COUNT в uart_rs232_0)
  localparam int CHUNK = 250;  // как upload_firmware в tools/uart_debug.py
  localparam int TIMEOUT_CYCLES = 20_000_000;

  localparam logic [7:0] CMD_HALT = 8'h00;
  localparam logic [7:0] CMD_RESUME = 8'h01;
  localparam logic [7:0] CMD_READ_PROG = 8'h02;
  localparam logic [7:0] CMD_WRITE_PROG = 8'h03;
  localparam logic [7:0] CMD_READ_DATA = 8'h04;
  localparam logic [7:0] CMD_WRITE_DATA = 8'h05;
  localparam logic [7:0] CMD_RESET = 8'h06;
  localparam logic [7:0] CMD_GET_STATE = 8'h07;

  localparam logic [31:0] TEST_CTRL = 32'h4000_00F0;
  localparam logic [31:0] TEST_CONSOLE = 32'h4000_00F4;

  logic       clk = 1'b0;
  logic       arstn;
  logic       uart_rx = 1'b1;  // tb -> DUT
  logic       uart_tx;  // DUT -> tb
  logic [3:0] btnn = 4'hf;
  logic [3:0] sw = 4'b1000;  // sw[3] = 1: ядро не на паузе

  always #(CLK_HALF) clk = ~clk;

  top dut (
      .clk_50_mhz(clk),
      .arstn(arstn),
      .uart_rx(uart_rx),
      .uart_tx(uart_tx),
      .btnn(btnn),
      .sw(sw),
      .hex_0(),
      .hex_1(),
      .hex_2(),
      .hex_3(),
      .led_clk(),
      .led_state_0(),
      .led_state_1(),
      .led_state_2(),
      .led_state_3(),
      .pio_leds()
  );

  int errors = 0;

  task automatic fail(input string msg);
    $display("ERROR: %s", msg);
    errors++;
  endtask

  // ---------------- UART ----------------

  // Хост шлёт кадр с двумя стоп-битами, как tools/uart_debug.py
  // (STOPBITS_TWO). Это важно: приёмник altera_up_rs232 считает
  // бит за BAUD_TICK_COUNT + 1 = 435 тактов и перезапускается только после
  // полного кадра, поэтому байты вплотную на 434 такта/бит он со временем
  // перестаёт ловить (сдвиг ~11 тактов на байт).
  task automatic uart_send(input logic [7:0] b);
    logic [11:0] frame;
    frame = {2'b11, ^b, b, 1'b0};  // stop x2, even parity, data (LSB first), start
    for (int i = 0; i < 12; i++) begin
      uart_rx <= frame[i];
      repeat (BIT_TICKS) @(posedge clk);
    end
  endtask

  // Приёмник работает постоянно и складывает байты в очередь:
  // DUT может начать ответ, пока хост ещё передаёт стоп-биты.
  mailbox #(logic [7:0]) rx_bytes = new();

  initial begin
    logic [7:0] b;
    forever begin
      @(negedge uart_tx);
      repeat (BIT_TICKS / 2) @(posedge clk);
      if (uart_tx !== 1'b0) begin
        fail("UART: bad start bit");
        continue;
      end
      for (int i = 0; i < 8; i++) begin
        repeat (BIT_TICKS) @(posedge clk);
        b[i] = uart_tx;
      end
      repeat (BIT_TICKS) @(posedge clk);
      if (uart_tx !== ^b) fail("UART: bad parity");
      repeat (BIT_TICKS) @(posedge clk);
      if (uart_tx !== 1'b1) fail("UART: bad stop bit");
      void'(rx_bytes.try_put(b));
    end
  end

  task automatic uart_recv(output logic [7:0] b);
    rx_bytes.get(b);
  endtask

  // ---------------- протокол отладчика ----------------

  logic [7:0] next_id = 8'h10;

  task automatic command(input logic [7:0] cmd, input logic [7:0] data[$], output logic [7:0] resp[$]);
    logic [7:0] id, status, rid, len, b;
    id = next_id++;
    uart_send(cmd);
    uart_send(id);
    uart_send(8'(data.size()));
    foreach (data[i]) uart_send(data[i]);

    uart_recv(status);
    uart_recv(rid);
    uart_recv(len);
    resp = {};
    for (int i = 0; i < len; i++) begin
      uart_recv(b);
      resp.push_back(b);
    end
    if (status !== 8'h00) fail($sformatf("cmd 0x%02h: status 0x%02h", cmd, status));
    if (rid !== id) fail($sformatf("cmd 0x%02h: id 0x%02h, expected 0x%02h", cmd, rid, id));
  endtask

  function automatic void push_addr(ref logic [7:0] q[$], input logic [31:0] addr);
    q.push_back(addr[31:24]);
    q.push_back(addr[23:16]);
    q.push_back(addr[15:8]);
    q.push_back(addr[7:0]);
  endfunction

  // ---------------- монитор результата ----------------

  logic periph_wr;
  assign periph_wr = dut.xb_slv_req[2].valid && dut.xb_slv_req[2].ready && dut.xb_slv_req[2].we;

  logic   test_done = 1'b0;
  logic [31:0] test_result;

  always @(posedge clk) begin
    if (arstn && periph_wr) begin
      if (dut.xb_slv_req[2].addr == TEST_CONSOLE) begin
        $write("%c", dut.xb_slv_req[2].wdata[7:0]);
      end else if (dut.xb_slv_req[2].addr == TEST_CTRL) begin
        test_result <= dut.xb_slv_req[2].wdata;
        test_done   <= 1'b1;
      end
    end
  end

  // байты, которые UART-ядро приняло с ошибкой
  always @(posedge clk) begin
    if (dut.from_uart_valid && dut.from_uart_ready && dut.from_uart_error)
      fail($sformatf("UART RX error flag on byte 0x%02h", dut.from_uart_data));
  end

  initial begin
    int timeout_cycles;
    if (!$value$plusargs("TIMEOUT_CYCLES=%d", timeout_cycles)) timeout_cycles = TIMEOUT_CYCLES;
    repeat (timeout_cycles) @(posedge clk);
    $display("SOC TEST TIMEOUT");
    $display("  debug: state=%s parser=%s ptr=%0d len=%0d prog_copier=%s ptr=%0d",
             dut.i_debug_module.cur_state.name(), dut.i_debug_module.i_packet_parser.cur_state.name(),
             dut.i_debug_module.i_packet_parser.data_ptr, dut.i_debug_module.i_packet_parser.res_len,
             dut.i_debug_module.i_prog_mem_copier.cur_state.name(), dut.i_debug_module.i_prog_mem_copier.data_ptr);
    $finish;
  end

  // ---------------- сценарий ----------------

  logic [7:0] fw[0:65535];
  int fw_size;
  string fw_path;

  initial begin
    logic [7:0] req[$];
    logic [7:0] resp[$];
    int n;

    if (!$value$plusargs("FIRMWARE_PATH=%s", fw_path)) $fatal(1, "+FIRMWARE_PATH not set");
    if (!$value$plusargs("FW_SIZE=%d", fw_size)) $fatal(1, "+FW_SIZE not set");
    $readmemh(fw_path, fw);

    arstn = 1'b0;
    repeat (20) @(posedge clk);
    arstn = 1'b1;
    repeat (100) @(posedge clk);

    $display("[1] HALT, GET_STATE");
    command(CMD_HALT, {}, resp);
    command(CMD_GET_STATE, {}, resp);
    if (resp.size() != 1 || resp[0] !== 8'h01) fail("core is not halted");

    $display("[2] WRITE_PROG %0d bytes", fw_size);
    for (int off = 0; off < fw_size; off += CHUNK) begin
      n = (fw_size - off < CHUNK) ? fw_size - off : CHUNK;
      req = {};
      push_addr(req, off);
      for (int i = 0; i < n; i++) req.push_back(fw[off+i]);
      command(CMD_WRITE_PROG, req, resp);
    end

    $display("[3] READ_PROG back");
    n = (fw_size < 64) ? fw_size : 64;
    req = {};
    push_addr(req, 0);
    req.push_back(8'(n));
    command(CMD_READ_PROG, req, resp);
    if (resp.size() != n) fail($sformatf("READ_PROG: %0d bytes, expected %0d", resp.size(), n));
    foreach (resp[i]) if (resp[i] !== fw[i]) fail($sformatf("READ_PROG[%0d] = %02h, expected %02h", i, resp[i], fw[i]));

    $display("[4] WRITE_DATA / READ_DATA RAM");
    req = {};
    push_addr(req, 32'h2001_0000);
    req.push_back(8'hde); req.push_back(8'had); req.push_back(8'hbe); req.push_back(8'hef);
    command(CMD_WRITE_DATA, req, resp);
    req = {};
    push_addr(req, 32'h2001_0000);
    req.push_back(8'd4);
    command(CMD_READ_DATA, req, resp);
    if (resp.size() != 4 || resp[0] !== 8'hde || resp[1] !== 8'had || resp[2] !== 8'hbe || resp[3] !== 8'hef)
      fail($sformatf("READ_DATA RAM mismatch: %p", resp));

    $display("[5] READ_DATA JTAG-UART control register");
    req = {};
    push_addr(req, 32'h6000_0004);
    req.push_back(8'd4);
    command(CMD_READ_DATA, req, resp);
    // WSPACE - биты 31:16 регистра control
    if (resp.size() != 4 || {resp[3], resp[2]} == 16'h0)
      fail($sformatf("JTAG-UART control: WSPACE = 0 (%p)", resp));
    else $display("    JTAG-UART WSPACE = %0d", {resp[3], resp[2]});

    $display("[6] RESET, RESUME");
    command(CMD_RESET, {}, resp);
    command(CMD_RESUME, {}, resp);

    wait (test_done);
    if (test_result == 32'd1) $display("[7] program: TEST PASSED");
    else fail($sformatf("program: TEST FAILED, check %0d", test_result >> 1));

    if (errors == 0) $display("SOC TEST PASSED");
    else $display("SOC TEST FAILED: %0d errors", errors);
    $finish;
  end

endmodule
