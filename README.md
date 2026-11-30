# ArxCore

Собственное ядро RISC-V для диплома: RV32IM, 5-стадийный конвейер, SoC для
платы Terasic DE1-SoC (Cyclone V 5CSEMA5F31C6).

- RV32IM, 5 стадий (Fetch, Decode, Exec, Mem, WriteBack), с переименованием регистров:
  инструкция ждёт операнды в Exec, результат ALU доступен сразу после Exec.
- Гарвардская архитектура на физическом уровне (отдельные порты выборки и
  данных ядра), фон Неймана — на логическом: обе шины видят одну карту памяти
  через кроссбар.
- Загрузка программ, дамп памяти и управление ядром — по UART через debug_module.
- 50 МГц на плате (Fmax ~70 МГц).

Документация:

- [docs/architecture.md](docs/architecture.md) — SoC, шина, карта памяти, конвейер
- [docs/testing.md](docs/testing.md) — все тесты и как их запускать
- [docs/benchmarks.md](docs/benchmarks.md) — результаты бенчмарков и сравнение с другими ядрами
- [docs/codestyle.md](docs/codestyle.md) — стиль кода, форматирование, lint
- [docs/WORKLOG.md](docs/WORKLOG.md) — журнал изменений

## Структура

```
arx_core/src/        ядро RISC-V
  include/           пакеты (конфигурация, типы конвейера, коды операций)
  common/            FIFO, регистр стадии, эластичные примитивы el_*, интерфейсы mem_req_if/mem_resp_if
  units/             ALU, MDU, физические регистры, переименование, декодеры, branch_unit
  stages/            стадии конвейера IF, ID, EX, MEM, WB
  files.f            список исходников ядра в порядке компиляции
src/                 SoC: top.sv и files.f (список исходников SoC)
  bus/               кроссбар, карта памяти (mem_map_pkg), порты устройств, мосты
  mem/               ROM и RAM на портах кроссбара
  periph/            периферия: таймер, регистр вывода, hex_display
  debug_module/      отладчик по UART (debug_uart): парсер пакетов, копировщик памяти, сброс
tests/core/          тестбенч ядра (arx_core_tb) и регрессия
tests/units/         юнит-тесты ialu, imdu, fifo
tests/debug_module/  юнит-тесты отладочного модуля
tests/soc/           сквозной тест всей SoC с IP Altera
software/arx_hal/    стартовый код, syscalls, linker.ld
software/tests/      короткие самопроверяющиеся тесты для регрессии
software/sample_apps, coremark, dhrystone21, embench   программы для запуска на FPGA
tools/               загрузка на плату, эталонная модель ISA, конвертер трасс
quartus/             проект Quartus: .qpf, .qsf, .sdc, верхний модуль платы, SignalTap
ip/                  IP: rom, ram (altsyncram), uart и jtag_uart (Platform Designer)
```

## Требования

- `riscv64-unknown-elf-gcc` (сборка с `-march=rv32im -mabi=ilp32`), CMake ≥ 3.10
- Questa (Altera Starter FPGA Edition) — симуляция
- Quartus Prime 25.1 Lite — сборка под FPGA
- Python 3: `pyserial` для `tools/uart_debug.py`; для эталонной модели —
  venv с `unicorn` и `pyelftools`:

  ```bash
  python3 -m venv tools/.venv
  tools/.venv/bin/pip install unicorn pyelftools
  ```

## Тестирование

```bash
tests/core/run_regression.sh            # все тесты software/tests: эталон + RTL
tests/core/run_regression.sh ldst jump  # выбранные
tests/debug_module/run_tests.sh              # юнит-тесты debug_module
tests/soc/run_test.sh [elf]                 # вся SoC: загрузка по UART и запуск (~30 с)
```

Регрессия собирает `software/tests`, прогоняет каждый ELF на эталонной модели
ISA (`tools/refsim.py`) и на RTL и печатает сводку с числом тактов. Если тест
падает на эталоне — ошибка в тесте, если только на RTL — в ядре. Подробно —
[docs/testing.md](docs/testing.md); как писать тесты —
[software/tests/README.md](software/tests/README.md).

Один ELF с waveform и трассой конвейера (`trace.log`):

```bash
tests/core/run_arx_core.sh software/build_tests/ldst.elf
tools/pipe2konata.py tests/core/trace.log out.kanata --elf software/build_tests/ldst.elf
```

## Сборка программ

```bash
cmake -S software/sample_apps -B software/build_apps && cmake --build software/build_apps
cmake -S software/coremark    -B software/build_coremark && cmake --build software/build_coremark
cmake -S software/dhrystone21 -B software/build_dhrystone && cmake --build software/build_dhrystone
cmake -S software/embench    -B software/build_embench   && cmake --build software/build_embench
```

## Запуск на FPGA

1. Собрать проект в Quartus (`quartus/DE1_SOC_golden_top.qpf`, полная компиляция)
   и прошить плату.
2. Подключить USB-UART к `GPIO_0[1]` (RX платы) и `GPIO_0[3]` (TX платы).
3. Загрузить и запустить программу:

   ```bash
   tools/run_elf_fpga.sh software/build_apps/sample_app_main.elf
   ```

   Скрипт останавливает ядро, пишет программу в ROM, делает мягкий сброс и
   запускает ядро (порт `/dev/ttyUSB0` задан в скрипте). Прочие команды —
   `tools/uart_debug.py --help`; `tools/read_out_buf_fpga.sh <elf>` читает
   буфер `out_buf` программы из RAM.

4. Счётчики производительности (такты, инструкции, CPI, причины простоев):

   ```bash
   tools/uart_debug.py --port /dev/ttyUSB0 --perf-reset   # обнулить и запустить
   tools/uart_debug.py --port /dev/ttyUSB0 --perf         # прочитать
   ```

   Из программы — `software/arx_hal/arx_perf.h` (`arx_perf_reset`,
   `arx_perf_stop`, `arx_perf_read`).

Органы управления на плате:

| | |
|---|---|
| `KEY[0]` | сброс всей системы |
| `KEY[1]` / `KEY[2]` | halt / resume ядра |
| `SW[3]` | 1 — ядро работает, 0 — пауза (запросы ядра в память задерживаются) |
| `SW[2:0]` | что показывать на `HEX3..HEX0`: `000` out_1, `001`–`011` x1–x3, `100` PC, `101` данные ROM |
| `LEDR[0]` / `LEDR[1]` | `SW[3]` / ядро остановлено |
| `LEDR[7:4]` | PIO (`0x6000_0010`) |
