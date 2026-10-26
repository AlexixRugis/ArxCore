// Управление регистром стадии конвейера (valid/ready).
//
// Стадия хранит одну инструкцию во входном регистре. Регистр данных
// стадия держит сама и обновляет по load_o:
//   always_ff @(posedge clk) if (load_o) data_ff <= up_data_i;
//
// stall_i - инструкция в стадии не может уйти в этом такте
// flush_i - инструкция в стадии отменяется (входящая принимается как обычно;
//           фильтровать её, если нужно, стадия должна через up_valid_i)
module pipe_stage_ctrl (
    input logic clk,
    input logic arstn,

    input  logic up_valid_i,
    output logic up_ready_o,

    output logic down_valid_o,
    input  logic down_ready_i,

    input logic stall_i,
    input logic flush_i,

    output logic load_o,   // приём новой инструкции в регистр стадии
    output logic fire_o,   // передача инструкции дальше
    output logic valid_o   // в стадии есть инструкция
);

  logic valid_ff;

  assign down_valid_o = valid_ff & ~stall_i & ~flush_i;
  assign up_ready_o   = ~valid_ff | flush_i | (~stall_i & down_ready_i);

  assign load_o  = up_valid_i & up_ready_o;
  assign fire_o  = down_valid_o & down_ready_i;
  assign valid_o = valid_ff;

  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      valid_ff <= 1'b0;
    end else if (up_ready_o) begin
      valid_ff <= up_valid_i;
    end
  end

endmodule
