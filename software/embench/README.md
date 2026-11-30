# Embench IoT на ArxCore

Исходники — [embench-iot](https://github.com/embench/embench-iot), коммит `09c2ed8`
(`src/`, `support/beebsc.*`, `support/support.h`, `speed.json`), без изменений.
Лицензия Embench — GPL-3.0-or-later (`COPYING`). Порт для ArxCore — `arx/arx_main.c`.

```bash
cmake -S software/embench -B software/build_embench && cmake --build software/build_embench
tools/run_embench_fpga.py              # все бенчмарки: загрузка на плату, счётчики, оценка
tools/run_embench_fpga.py crc32 ud     # выбранные
```

На каждый бенчмарк — свой ELF. Такты и инструкции считаются счётчиками
производительности только вокруг `benchmark()`, после одного прогрева
(`WARMUP_HEAT=1`). Сборка: флаги HAL (`-O3`), `GLOBAL_SCALE_FACTOR=16`.

Оценка бенчмарка: `speed.json[имя] * 16 * 1000 / такты` — скорость на МГц
относительно эталона Embench (1.0). Итог — среднее геометрическое. Эта формула
повторяет `benchmark_speed.py` (`speed / cpu_mhz`). Сравнение с опубликованными
результатами корректно только при тех же версии и флагах компилятора.

Каждый бенчмарк также печатает результат в JTAG-UART (`nios2-terminal`).

Результаты и сравнение с другими ядрами: [docs/benchmarks.md](../../docs/benchmarks.md).
