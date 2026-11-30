# Тестирование

Все команды запускаются из корня репозитория.

| Что проверяет | Команда | Время |
|---|---|---|
| ядро на всех тестах `software/tests` (эталон + RTL, сверка трассы) | `tests/core/run_regression.sh` | ~20 с |
| одна программа на ядре, waveform и трасса | `tests/core/run_arx_core.sh <elf>` | секунды |
| юнит-тесты ialu, imdu, fifo, btb, free_list | `vsim -c -do "do <tb>.do; quit -f"` в `tests/units` | секунды |
| debug_module | `tests/debug_module/run_tests.sh` | секунды |
| вся SoC с IP Altera, загрузка по UART | `tests/soc/run_test.sh [elf]` | ~30 с |
| сборка под FPGA, тайминг | `quartus_map` / `quartus_fit` / `quartus_sta` в `quartus/` | ~3 мин |

Минимум перед коммитом изменений RTL ядра — регрессия; изменений SoC
(`src/`) — ещё сквозной тест SoC и сборка в Quartus.

## Окружение

- `riscv64-unknown-elf-gcc`, CMake ≥ 3.10, `xxd`
- Questa (Altera Starter FPGA Edition): `vlib`, `vlog`, `vsim` в `PATH`;
  для теста SoC — предкомпилированная `altera_mf_ver` (идёт с Questa из
  комплекта Quartus)
- эталонная модель ISA:

  ```bash
  python3 -m venv tools/.venv
  tools/.venv/bin/pip install unicorn pyelftools
  ```

  Без неё регрессия выполняется только на RTL (с предупреждением).

## Регрессия ядра

```bash
tests/core/run_regression.sh                 # все тесты
tests/core/run_regression.sh ldst jump       # выбранные (имя ELF без .elf)
tests/core/run_regression.sh --no-ref        # без эталонной модели
tests/core/run_regression.sh --compare       # сверка трассы коммитов для всех тестов
tests/core/run_regression.sh --timeout 500000 c_algo   # таймаут в тактах
```

Скрипт:

1. собирает `software/tests` в `software/build_tests`;
2. компилирует `arx_core_tb` (`tests/core/compile.do`) и оптимизирует
   дизайн один раз;
3. для каждого теста запускает эталон (`tools/refsim.py`) и RTL;
4. если тест упал на RTL, перезапускает его с трассой коммитов и сверяет её
   с эталоном (см. ниже); с `--compare` трасса пишется и сверяется для всех
   тестов;
5. печатает сводку и первое расхождение трасс, завершается с кодом 1, если
   хоть что-то не прошло.

```
test           ref              rtl              cycles   trace
alu_imm        PASS             PASS             857      -
alu_rr         PASS             FAIL(check 72)   1004     MISMATCH
== alu_rr: tests/core/tmp/regress/alu_rr.cmp.log
TRACE MISMATCH at commit 422
       420  000006b8 x1=80000000     cycle      975  <main+0x604>
       421  000006bc x2=00000000     cycle      976  <main+0x608>
       422  ref 000006c0 x14=00000000  <main+0x60c>
            rtl 000006c0 x14=00000001  cycle 980
  insn 0020b733: sltu a4,ra,sp
```

- `ref` — эталонная модель ISA, `rtl` — ядро в `arx_core_tb`. Вердикты:
  `PASS`, `FAIL(check N)` (номер упавшей проверки в тесте), `TIMEOUT`,
  `ERROR` (не удалось запустить — смотреть лог).
- `ref` FAIL — ошибка в самом тесте; `ref` PASS и `rtl` FAIL — ошибка в ядре.
- `cycles` — такт завершения (включая 10 тактов сброса); удобно для оценки
  изменений производительности.
- `trace` — сверка трассы коммитов: `MATCH`, `MISMATCH` или `-` (не
  сверялась).
- Логи: `tests/core/tmp/regress/` — `<test>.ref.log`, `<test>.rtl.log`,
  `<test>.trace` и `<test>.cmp.log` (если писалась трасса), `compile.log`,
  `cmake.log`.

### Трасса коммитов

Ядро выводит `dbg_commit` — инструкцию, покидающую WB (в порядке программы):
PC, запись в `rd` и значение. Тестбенч пишет её только с плюсаргом
`+COMMIT_TRACE=<файл>`, по строке на инструкцию:

```
00000130 x15 00000030 929      # pc, rd, значение, такт
0000012c - - 928               # без записи в регистр (store, branch)
```

`tools/refsim.py --compare <файл> <elf>` выполняет программу на эталоне и
сравнивает каждую инструкцию: PC, `rd` и значение. Печатает первое
расхождение с несколькими предыдущими коммитами, символом и
дизассемблированием (код выхода 3). Чтения таймера эталон берёт из трассы
RTL, поэтому программы с таймером тоже сверяются. Трасса RTL может быть на
несколько инструкций короче: тестбенч останавливается, когда запись в
`TEST_CTRL` выходит на шину.

Как устроены тесты и как добавить новый: [software/tests/README.md](../software/tests/README.md).

## Одна программа на ядре

```bash
tests/core/run_arx_core.sh software/build_tests/ldst.elf
tests/core/run_arx_core.sh software/build_apps/sample_app_main.elf +TIMEOUT_CYCLES=1000000
```

Компилирует `arx_core_tb` и запускает ELF с записью waveform
(`arx_core_tb.vcd`, `vsim.wlf`) и трассы конвейера (`trace.log`, первые
10000 тактов) в `tests/core/`. Дополнительные плюсарги передаются в
симулятор:

| Плюсарг | Значение |
|---|---|
| `+TIMEOUT_CYCLES=<n>` | таймаут в тактах (по умолчанию 200000) |
| `+NOTRACE` | не писать `trace.log` |
| `+COMMIT_TRACE=<файл>` | писать трассу коммитов (по умолчанию выключена) |

Тестбенч печатает записи в регистр `out_1` (`OUT: …`) и символы
`TEST_CONSOLE`, завершается по записи в `TEST_CTRL` (`TEST PASSED` /
`TEST FAILED: check N`) или по таймауту. Программы из `sample_apps` и
бенчмарки `TEST_CTRL` не пишут и всегда заканчиваются таймаутом — для них
смотреть вывод `OUT:` и waveform.

Трасса в формате Konata:

```bash
tools/pipe2konata.py tests/core/trace.log out.kanata --elf software/build_tests/ldst.elf
```

## Эталонная модель отдельно

```bash
tools/.venv/bin/python tools/refsim.py software/build_tests/ldst.elf
tools/.venv/bin/python tools/refsim.py --max-insns 10000000 software/build_tests/c_algo.elf
```

Unicorn (RV32), та же карта памяти и тот же протокол `TEST_CTRL`, что у
`arx_core_tb`; таймер возвращает монотонный счётчик. Код выхода: 0 — PASS,
1 — FAIL, 2 — таймаут или исключение, 3 — расхождение трасс.

```bash
tools/.venv/bin/python tools/refsim.py --trace ref.trace <elf>      # своя трасса
tools/.venv/bin/python tools/refsim.py --compare rtl.trace <elf>    # сверка с RTL
```

## Юнит-тесты

```bash
cd tests/units
vsim -c -do "do ialu_tb.do; quit -f"   # печатает PASSED/FAILED по каждой проверке
vsim -c -do "do imdu_tb.do; quit -f"   # при ошибке печатает "Res mismatch", иначе Errors: 0
vsim -c -do "do fifo_tb.do; quit -f"   # FIFO TEST PASSED
vsim -c -do "do btb_tb.do; quit -f"    # BTB TEST PASSED
vsim -c -do "do free_list_tb.do; quit -f"   # FREE LIST TEST PASSED
```

debug_module (packet_parser, packet_buffer, debug_mem_copier, debug_module):

```bash
tests/debug_module/run_tests.sh                  # все
tests/debug_module/run_tests.sh debug_module_tb   # один
```

Логи — `tests/debug_module/tmp/<tb>.log`.

## Сквозной тест SoC

```bash
tests/soc/run_test.sh                                   # software/build_tests/c_periph.elf
tests/soc/run_test.sh software/build_tests/ldst.elf
```

Симулирует `src/top.sv` с настоящими IP (`rom`/`ram` на altsyncram, UART,
JTAG-UART) и по UART-линии повторяет `tools/run_elf_fpga.sh`: HALT,
GET_STATE, загрузка программы в ROM, чтение назад, запись и чтение RAM,
чтение регистра JTAG-UART, RESET, RESUME — затем ждёт результат программы
в `TEST_CTRL`. Итог — `SOC TEST PASSED`; логи — `tests/soc/tmp/compile.log`,
`tests/soc/tmp/sim.log`.

Программа должна быть из `software/tests` (пишет `TEST_CTRL`). Загрузка
идёт со скоростью UART (~5200 тактов на байт), поэтому маленькие тесты
быстрее: `c_periph` ~30 с.

## Сборка в Quartus

Проект Quartus — в `quartus/`, команды запускаются оттуда:

```bash
cd quartus
quartus_map DE1_SOC_golden_top    # анализ и синтез
quartus_fit DE1_SOC_golden_top    # размещение
quartus_sta DE1_SOC_golden_top    # временной анализ
```

На что смотреть:

- `Worst-case setup slack` для `CLOCK_50` положительный (текущий запас
  ~+5.7 нс, Fmax ~70 МГц);
- нет `Warning (332125): Found combinational loop` в логах fitter/STA;
- для прошивки платы нужна полная компиляция (с assembler) — проще из GUI
  Quartus, либо `quartus_sh --flow compile DE1_SOC_golden_top`.

Отчёты, `db/` и `.sof` появляются в `quartus/` (в `.gitignore`). Quartus при
каждой сборке переставляет две последние строки `.qsf` — это не коммитить.

IP Platform Designer (`ip/uart.qsys`, `ip/jtag_uart.qsys`) подключены
сгенерированными `.qip`/`.sip`; после правки системы в Platform Designer её
нужно перегенерировать (Generate HDL) и закоммитить результат.
