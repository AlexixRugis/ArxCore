// Test environment constants (C and assembly).
#ifndef TEST_ENV_H
#define TEST_ENV_H

// Simulation-only registers in the peripheral region: arx_core_tb intercepts
// the writes, on the FPGA they are ignored.
//   TEST_CTRL:    1 - PASS, (n << 1) | 1 - FAIL at check n
//   TEST_CONSOLE: low byte is printed to the simulator console
#define TEST_CTRL    0x400000F0
#define TEST_CONSOLE 0x400000F4

// SoC peripherals
#define PERIPH_OUT   0x40000000
#define PERIPH_TIMER 0x40000004

#endif
