// UART debugger: uart IP (RS-232) + TX pacing + debug_module.
module debug_uart #(
    parameter int unsigned TX_DELAY_TICKS = 6000
) (
    input logic clk,
    input logic arstn,

    input  logic uart_rx,
    output logic uart_tx,

    output logic halt_req,
    output logic resume_req,
    input  logic is_halted,

    mem_req_if.master mem_req,
    mem_resp_if.slave mem_resp,

    output logic soft_reset_n
);

  logic [7:0] from_uart_data;
  logic       from_uart_valid;
  logic       from_uart_ready;
  logic       from_uart_error;
  logic [7:0] to_uart_data;
  logic       to_uart_ready;
  logic       to_uart_valid;

  uart i_uart (
      .clk_clk(clk),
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

  valid_ready_delay #(
      .NUM_TICKS(TX_DELAY_TICKS)
  ) i_tx_delay (
      .clk(clk),
      .arstn(arstn),
      .slave_ready(to_uart_ready),
      .slave_valid(to_uart_valid),
      .master_ready(to_uart_ready_delay),
      .master_valid(to_uart_valid_delay)
  );

  debug_module i_debug_module (
      .clk  (clk),
      .arstn(arstn),

      .input_valid(from_uart_valid),
      .input_ready(from_uart_ready),
      .input_error(from_uart_error),
      .input_byte (from_uart_data),

      .send_byte (to_uart_data),
      .send_valid(to_uart_valid_delay),
      .send_ready(to_uart_ready_delay),

      .halt_req  (halt_req),
      .resume_req(resume_req),
      .is_halted (is_halted),

      .mem_req (mem_req),
      .mem_resp(mem_resp),

      .soft_reset_n(soft_reset_n)
  );

endmodule
