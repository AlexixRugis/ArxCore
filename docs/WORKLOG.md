# Журнал работ

Хронология изменений по приведению репозитория в порядок: что сделано,
почему, что проверено и что осталось. Новые записи — внизу.

## Исходное состояние (2026-10-26)

- Ядро RV32IM, 5 стадий, уже выставляет наружу `mem_req_if`/`mem_resp_if`
  (ROM и RAM). Системная симуляция `ArxCore_tb` собрана на `crossbar` +
  `simple_dev_port` + `peripherals`.
- FPGA-обвязка (`src/top.sv`, `MemoryInterconnect`, `RamArbiter2to1`,
  `RomPort`, `ArxToAvalon`, `DebugModule`) — на старой шине req/ack,
  `top.sv` подключает `ArxCore` по несуществующим портам: Quartus-сборка сломана.
- Стадии конвейера написаны по-разному (имена портов, логика регистра стадии).
- Юнит-тесты стадий не компилировались, системный тест ждал `out_1 == 16`.

## Этап 0. Гигиена репозитория

- `.gitignore` для Quartus (`db/`, отчёты, `greybox_tmp/`, `simulation/`,
  `.qsys_edit/`) и артефактов симуляции; 84 сгенерированных файла убраны из индекса.
- Удалены `*.bak` и неиспользуемый `LoadStoreUnit.sv`.
- `arx_core/src/files.f` — единый список исходников ядра (`vlog -F`).

Оставлено в git: сгенерированные IP `uart/`, `jtag_uart/`, `*.sopcinfo`
(на них ссылается `.qsf`), `Report.pdf`.

## Этап 1. Регрессия

- `software/tests/` — короткие самопроверяющиеся тесты: asm (ALU, ветвления,
  переходы, загрузки/сохранения, M, зависимости) и C (`-O2`).
  Протокол: запись `(n << 1) | 1` в `TEST_CTRL = 0x4000_00F0`
  (1 — PASS), символы — в `TEST_CONSOLE = 0x4000_00F4`.
- `tools/refsim.py` — эталонная модель ISA на Unicorn (venv в `tools/.venv`),
  гоняет те же ELF. Симулятор из gdb отклонён: в режиме rv32 он считает
  с 64-битными регистрами.
- `ArxCore_tb`: монитор `TEST_CTRL`, таймаут в тактах, `+NOTRACE`;
  компиляция вынесена в `compile.do`.
- `arx_core/tests/run_regression.sh` — сборка тестов, эталон, RTL, сводка.

Найдено и исправлено:
- `IDIV`: `div x, 0` при отрицательном `x` давал 1 вместо -1.
- HAL `linker.ld`: `.eh_frame` из libgcc налезал на LMA `.sdata`
  (бинарники существующих приложений не изменились).

## Этап 2. Стандартизация стадий

- `pipe_stage_ctrl` — общий контроллер регистра стадии (valid/ready),
  стадия задаёт только `stall`/`flush`.
- Порты стадий: `up_valid_i/up_ready_o/up_data_i`,
  `down_valid_o/down_ready_i/down_data_o` (как в `fifo.sv`), импорты пакетов
  в заголовках модулей, `busy_o` = в стадии есть инструкция.
- Exec: IALU и IMUL комбинационные от регистра стадии, IMDU выдаётся из
  регистра стадии один раз на инструкцию. Деление стартует на такт позже.
- Decode: при редиректе устаревшая инструкция сразу принимается и отбрасывается.

Найдено и исправлено:
- `jalr` не обнулял бит 0 цели (тест `jump.S` проверка 10).

Удалены устаревшие юнит-тесты стадий (`InsnFetch_tb`, `DecodeStage_tb`,
`MemStage_tb`); стадии покрывает системная регрессия. Работают `IALU_tb`,
`IMDU_tb`, `fifo_tb`.

## Этап 3. SoC на новую шину

План:
1. DebugModule — master кроссбара.
2. Адаптер `mem_if` → Avalon для JTAG-UART.
3. `top.sv` на `crossbar`: masters — fetch, data, debug; slaves — ROM, RAM,
   периферия, JTAG-UART.
4. Удалить старые `MemoryInterconnect`, `RamArbiter2to1`, `RomPort`,
   `RamPort`, `ArxToAvalon`, `MemReqJoiner`, `MemReqSplitter`, `DebugMemoryBridge`.
5. Обновить `.qsf`, собрать в Quartus.

### 3.1 DebugModule на кроссбар

- Внешние порты `prog_*`/`data_*` заменены одной парой `mem_req`/`mem_resp`.
  Копировщики prog/data не работают одновременно и объединены мультиплексором
  перед адаптером `req_ack_to_mem_if` (req/ack → новая шина).
- Обе команды используют абсолютные адреса. Prog-адреса совпадают с ROM
  (ROM с нуля), data-адреса и раньше были абсолютными (`read_out_buf_fpga.sh`
  читает `out_buf` по `0x2000_xxxx`). Протокол хост-утилиты не меняется.
- Запись в ROM теперь идёт через кроссбар в порт B ROM (у порта A нет byte-enable).
- `DebugModule_tb`: модель памяти на новой шине со случайными задержками;
  11/11 тестов. `tests/DebugModule/run_tests.sh` прогоняет все 4 тестбенча.
- Удалены `tests/Processor/` (пустой тестбенч) и PowerShell-скрипты.

### 3.2 SoC на кроссбаре

- `src/top.sv` переписан на `crossbar` 3 x 4 (fetch, data, debug →
  ROM, RAM, периферия, JTAG-UART). Порты `top` не менялись.
- Новые модули: `mem_if_to_avalon` (slave → Avalon с acknowledge для моста
  JTAG-UART; на Avalon уходит смещение в регионе, как раньше), `mem_if_gate`
  (переключатель `sw[3]` теперь задерживает новые запросы ядра, отладчик работает).
- ROM подключён через порт B (byte-enable для записи отладчиком), порт A не
  используется. RAM — напрямую `ram` за `simple_dev_port` (`mmio` удалён).
- Удалены модули старой шины: `MemoryInterconnect`, `RamArbiter2to1`,
  `RomPort`, `RamPort`, `ArxToAvalon`, `MemReqJoiner`, `MemReqSplitter`,
  `DebugMemoryBridge`, `mmio`, `UartMemInit` (не использовался).
- Исправлено: в `peripherals` пропущенный `else` в блоке со сбросом,
  `always_ff` с `negedge arstn` без ветки сброса в `simple_dev_port` и
  `peripherals`; `halted` в `ArxCore` не сбрасывался; из `ArxCore` убран
  закомментированный порт `mem_debug_*`.
- `.qsf`: список исходников переписан в порядке компиляции (пакеты первыми),
  исправлен регистр `src/Peripherals.sv` → `peripherals.sv`, удалены
  NativeLink-секции несуществующих тестбенчей.

Совместимость с Quartus Prime Standard (Questa и Verilator это принимали):
- несколько `import` подряд в заголовке модуля не поддерживаются —
  используется один оператор `import a::*, b::*;`;
- `for (genvar i = ...)` не поддерживается — `genvar` объявляется отдельно.

Результат сборки (Quartus 25.1 Lite, 5CSEMA5F31C6): синтез, размещение и
тайминг проходят, Fmax `CLOCK_50` = 55.5 МГц (slack +1.98 нс). Критический
путь: арбитраж кроссбара (`scnt_q`) → `we` порта B ROM.

### 3.3 Сквозной тест SoC

- `tests/soc/run_test.sh [elf]` — Questa + `altera_mf_ver`, реальные IP
  (`rom`/`ram` altsyncram, UART, JTAG-UART). Тестбенч повторяет
  `run_elf_fpga.sh` по UART-линии: HALT, GET_STATE, WRITE_PROG, READ_PROG,
  WRITE_DATA/READ_DATA в RAM, READ_DATA регистра JTAG-UART (через
  `mem_if_to_avalon`), RESET, RESUME — затем ждёт `TEST_CTRL` от программы.
  Проходит для `c_periph`, `ldst`, `c_memops` (~30 с).
- Найдено: приёмник `altera_up_rs232` считает бит за 435 тактов и
  перезапускается только после полного кадра, поэтому байты вплотную на
  434 такта/бит (115200 бод) он постепенно перестаёт ловить. Хост
  (`tools/uart_debug.py`) уже открывает порт с `STOPBITS_TWO`, поэтому на
  плате проблемы нет; тестбенч теперь тоже шлёт 2 стоп-бита. Важно не менять
  это в хост-утилите.
- Найдено (не исправлено): `PacketParser` хранит флаг ошибки только
  последнего байта пакета (`res_error` перезаписывается на каждом байте).

### 3.4 Комбинационный цикл через кроссбар (после проверки на плате)

Quartus (fitter/STA, Warning 332125) нашёл цикл из 25 узлов:
`fifo.up_ready_o` (Fetch, bypass: зависит от `down_ready_i`, т.е. от
готовности Decode → Exec → Mem) → `slv_resp.ready` кроссбара →
`simple_dev_port.req.ready` (`!op_valid || resp.ready`) → `mq_ready`
master'а данных → `stall` MemStage → `up_ready_o` стадий → обратно в FIFO.
Логически не срабатывает, но структурно существует.

Исправление: у `fifo` параметр `FULL_PASS_EN` (по умолчанию 1, прежнее
поведение); Fetch использует 0 — ready ответа памяти зависит только от
заполненности FIFO. В полёте не больше 2 запросов при глубине 4, такты в
регрессии не изменились.

Результат: циклов нет, setup slack `CLOCK_50` +1.98 → +5.61 нс
(Fmax ~70 МГц), предупреждений fitter 39 → 13.

## Этап 4. Документация

- `README.md`: назначение, структура репозитория, требования, тестирование,
  сборка программ, запуск на FPGA, органы управления платы.
- `docs/architecture.md`: SoC и кроссбар (mermaid), протокол шины, карта
  памяти, протокол отладчика, конвейер и шаблон стадии.
- `docs/ArxCore.drawio` не обновлялся: страница SoC описывает старую шину.

Замечание: Quartus при каждой сборке переставляет местами две последние
строки `.qsf` (`PARTITION_HIERARCHY` и `SLD_FILE`) — это шум, не коммитить.
