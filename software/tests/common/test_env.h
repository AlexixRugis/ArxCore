// Общие константы тестового окружения (C и ассемблер).
#ifndef TEST_ENV_H
#define TEST_ENV_H

// Регистры симуляционного окружения. Лежат в регионе периферии,
// запись перехватывает ArxCore_tb, на FPGA запись игнорируется.
//   TEST_CTRL:    1 - PASS, (n << 1) | 1 - FAIL, n - номер проверки
//   TEST_CONSOLE: младший байт печатается в консоль симулятора
#define TEST_CTRL    0x400000F0
#define TEST_CONSOLE 0x400000F4

// Периферия SoC
#define PERIPH_OUT   0x40000000
#define PERIPH_TIMER 0x40000004

#endif
