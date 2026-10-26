# Тесты ядра для регрессии

Короткие самопроверяющиеся программы для симуляции ArxCore.
`sample_apps`, `coremark` и `dhrystone21` предназначены для FPGA и сюда не входят.

## Запуск

```bash
arx_core/tests/run_regression.sh            # все тесты
arx_core/tests/run_regression.sh ldst jump  # выбранные
arx_core/tests/run_arx_core.sh software/build_tests/ldst.elf  # один тест с waveform
```

Каждый тест прогоняется на эталонной модели ISA (`tools/refsim.py`, Unicorn)
и на RTL. Эталон проверяет сами тесты: если он падает, ошибка в тесте.
Установка эталона:

```bash
python3 -m venv tools/.venv
tools/.venv/bin/pip install unicorn pyelftools
```

## Протокол завершения

Тест пишет в `TEST_CTRL` (`0x4000_00F0`) значение `(n << 1) | 1`:
`n = 0` — PASS, иначе номер упавшей проверки. Запись байта в
`TEST_CONSOLE` (`0x4000_00F4`) печатает символ. Обе записи перехватывает
`arx_core_tb`; на FPGA они игнорируются периферией.

## Структура

- `common/crt.S` — старт: стек, `.bss`, `.data`, вызов `main`, выход
- `common/test_macros.h` — макросы для ассемблерных тестов (по мотивам riscv-tests)
- `common/test.h`, `common/lib.c` — `CHECK`, `memcpy`/`memset`, консоль
- `asm/*.S` — тесты ISA: ALU, ветвления, переходы, память, M, зависимости
- `c/*.c` — тесты на C (`-O2`): память, алгоритмы, периферия

Новый тест достаточно положить в `asm/` или `c/`, CMake подхватит его сам.
Номер проверки (`gp` в ассемблере, первый аргумент `CHECK` в C) должен быть
уникален внутри теста, чтобы по логу было видно, что именно сломалось.
