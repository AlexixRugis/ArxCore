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

## Производительность: IF2 объединена с ID

Предложение: IF2 только принимала ответ памяти и склеивала его с pc/epoch —
лишний такт в штрафе за переход.

- Fetch — одна стадия IF; наружу два потока: `{pc, epoch}` (в такте, когда
  память приняла запрос) и ответы памяти через FIFO.
- В регистре ID — `{pc, epoch}`, инструкция декодируется прямо из ответа.
  `stall` ID = нет ответа или конфликт по scoreboard. Запись устаревшей
  эпохи не уходит в EX, но ждёт свой ответ и забирает его из FIFO
  (соответствие запрос/ответ 1:1).
- `if2id_t` без поля `insn`; отладочные `dbg_*_fs1/fs2` → `dbg_*_if`;
  трасса `trace.log` — 5 колонок, `pipe2konata.py` по умолчанию `IF ID EX MEM WB`.

Результат: переход в EX → новая инструкция в EX за 3 такта вместо 4.
Такты регрессии: c_memops −8.2%, c_algo −6.4%, branch −6.2%, c_periph −6.1%,
jump −4.5%; линейный код — около −11 тактов (старт). Quartus: циклов нет,
Fmax `CLOCK_50` ~70 → 66.3 МГц (slack +4.91 нс), критический путь RAM →
WB → scoreboard Decode. Сквозной тест SoC проходит.

## Документация: стиль кода и тестирование

- `docs/codestyle.md`: форматирование (`verible-verilog-format` по умолчанию,
  как в VS Code), lint (`.rules.verible_lint`: параметры в `ALL_CAPS`),
  имена, шаблоны регистров, ограничения Quartus, правила рукопожатий, коммиты.
- `docs/testing.md`: все виды тестов, опции, чтение результатов, логи,
  проверка сборки в Quartus.
- RTL отформатирован Verible (только пробелы и переносы строк; регрессия,
  тесты DebugModule и синтез в Quartus проходят). Оставшиеся замечания
  lint в старых модулях перечислены в `codestyle.md`.

## snake_case и английские комментарии

- Модули, пакеты, файлы, каталоги и экземпляры переименованы в `snake_case`:
  стадии `fetch_stage`, `decode_stage`, `exec_stage`, `mem_stage`,
  `writeback_stage`; ядро `arx_core`; пакеты `*_pkg`; `src/debug_module`,
  `tests/debug_module`; экземпляры `i_*`. Поведение не изменилось: такты
  регрессии те же, юнит-тесты, тесты отладчика, тест SoC и синтез проходят.
  Записи выше в журнале используют старые имена.
- Комментарии в коде, docstring'и и сообщения скриптов — на английском,
  без пересказа кода. `software/sample_apps` не трогались.
- `codestyle.md` обновлён: snake_case для всех имён, комментарии на английском.

## Раскладка по папкам и выделение модулей

- Ядро: `arx_core/src/{include,common,units,stages}`; SoC:
  `src/{bus,mem,periph,debug_module}`, список исходников SoC — `src/files.f`
  (тесты подключают оба списка через `vlog -F`, `.qsf` перечисляет те же
  файлы). Тесты ядра — `tests/core`, юнит-тесты — `tests/units`;
  `Report.pdf` → `docs/`. Файлы Quartus и IP остались в корне.
- Ядро: из `decode_stage` выделены `scoreboard` и `ctrl_decoder`
  (`insn_ctrl_t`, опкоды — константы `OPC_*` в `instr_pkg`); из `exec_stage`
  — `operand_mux` и `branch_unit`; общий для IF и MEM `mem_req_hold`;
  `halt_ctrl`. Отладочные порты ядра — `dbg_x[18]` и `dbg_pipe_t`. Такты
  регрессии не изменились.
- Ложные зависимости: scoreboard проверяет только реально читаемые `rs`
  (`rs1_used`/`rs2_used`), запись в `x0` не отслеживается. Такты: branch
  623 → 577, alu_rr 1218 → 1138, jump 361 → 337, hazard 5890 → 5817,
  c_algo 22972 → 22953, c_memops 7827 → 7809.
- SoC: `debug_module` — один `debug_mem_copier` на `*_PROG` и `*_DATA`
  (адреса абсолютные), заголовок ответа формируется в одном месте;
  `debug_uart` (uart IP + задержка + debug_module), `rom_slave`, `ram_slave`,
  `hex_display`; адреса, номера slave'ов и смещения периферии — в
  `mem_map_pkg`.
- Lint Verible чистый (default в `case`, метки generate в `fifo`, типы
  параметров в `valid_ready_delay`).
- Не тронуты: `stp1.stp` (SignalTap, ссылается на старую иерархию),
  `avalon_mm_master_hw.tcl`, расположение проекта Quartus и IP.

## Перенос проекта Quartus и IP

- Проект — `quartus/` (`.qpf`, `.qsf`, `.sdc`, `.cdf`, `DE1_SOC_golden_top.v`,
  `stp1.stp`); пути в `.qsf` относительно `quartus/`. IP — `ip/` (`rom`,
  `ram`, `rom.mif`, `uart.qsys` и `jtag_uart.qsys` с сгенерированными
  каталогами). Неиспользуемый `avalon_mm_master_hw.tcl` удалён.
- `uart` подключён так же, как `jtag_uart`: только `.qip`/`.sip`, без
  `QSYS_FILE`. С `QSYS_FILE` Quartus при каждой сборке заново разбирал
  систему и писал `uart.sopcinfo` в каталог проекта.
- Полная компиляция из `quartus/` проходит, `rom.mif` находится, Fmax
  `CLOCK_50` 70.1 МГц (slack +5.74 нс), комбинационных циклов нет.
  Тест SoC проходит.
- Осталось: Critical Warning 127005 — глубина `rom.mif` 8192 слова при ROM
  65536 (остаток заполняется нулями, было и до переноса).

## Средства отладки

- Трасса коммитов: выход ядра `dbg_commit`; `arx_core_tb +COMMIT_TRACE=<файл>`
  (по умолчанию выключена); `refsim.py --compare` показывает первое
  расхождение с эталоном (чтения таймера и счётчиков берутся из трассы RTL).
  Регрессия: `--compare` для всех тестов, упавшие тесты сверяются
  автоматически.
- Счётчики производительности (`0x4000_0100`): такты, выданные/завершённые
  инструкции, переходы, простои; CPI-стек на границе ID → EX
  (`issue + stall_raw + stall_ex + stall_frontend = cycles`). На `c_perf`:
  CPI ≈ 2.5, больше половины тактов — RAW-простои (нет пересылки).
  `arx_hal/arx_perf.h`, `uart_debug.py --perf`.

## Branch target buffer

- `units/btb.sv` в `fetch_stage`: кеш прямого отображения на 64 записи
  (`BTB_ENTRIES`), полный тег, чтение синхронное — массив ложится в блочную память.
  Следующий PC: попадание — цель из BTB, промах — `pc + 4`.
- Предсказание идёт с инструкцией (`pred_pc`), EX сверяет его с фактическим
  следующим PC у каждой инструкции. Redirect и обновление BTB (новый канал
  EX → IF, выход `i_out_fork`) — только при ошибке. Счётчик `redirect` теперь
  считает ошибки предсказания, а не все переходы; `c_perf` исправлен под это.
- Проверено: регрессия с `--compare` (новый тест `btb.S`), `btb_tb`, тест SoC.
  Такты: c_algo 22953 → 20807 (−9.3%), c_memops 7809 → 6511 (−16.6%),
  c_periph 2163 → 1913 (−11.6%), branch 577 → 559, hazard 5817 → 5625.
- Quartus: циклов нет, setup slack `CLOCK_50` +4.64 нс (Fmax ~65.4 МГц; сборка
  27.10 до BTB: +6.06 нс, ~71.7 МГц, между ними есть и другие коммиты).

## Embench

- `software/embench`: Embench IoT (коммит `09c2ed8`), по ELF на бенчмарк, порт
  `arx/arx_main.c`; `tools/run_embench_fpga.py` запускает их на плате и считает оценку.
- На плате с BTB: 19 из 19 проходят самопроверку, Embench speed/MHz 0.798.
- `docs/benchmarks.md`: таблицы результатов и сравнение с другими ядрами. Для него
  прогнан ещё тег `embench-0.5` с `-O2`: 0.626 (RI5CY 0.93, Cortex-M4 1.00).

## Переименование регистров

- Ветка `register-rename`. `rename_table`, `free_list` и `phys_reg_file` (36 регистров
  с битами готовности) заменили `scoreboard` и `reg_file`. Откат не нужен: устаревшие
  инструкции отбрасываются до переименования.
- Три шага: переименование без смены поведения (такты регрессии совпали точно) →
  ожидание операндов в EX (простой 3 → 2 такта) → запись результата ALU/MDU при выходе
  из EX (простой 0). `stall_raw` теперь считается в EX.
- Проверено: регрессия `--compare` с новым тестом `rename.S`, `free_list_tb`, тест SoC,
  плата. Такты: c_algo 20807 → 13762, c_memops 6511 → 3964.
- На плате: Embench 0.5 0.626 → 0.988, Embench 2.0 0.798 → 1.291, CoreMark/МГц 1.73 →
  2.78, DMIPS/МГц 0.674 → 1.088. Fmax ~65.4 → ~58.4 МГц, циклов нет.
- CoreMark: `ITERATIONS` 1000 → 2000, прогон стал короче обязательных 10 секунд.
  Оценка считается по `Total ticks`: `Iterations/Sec` делит на целые секунды и завышает.
