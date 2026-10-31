// Embench entry point for ArxCore: replaces support/main.c and the board files.
// The perf counters are stopped after the run, so the debugger can read them.
#include <stdio.h>
#include "arx_perf.h"
#include "support.h"

#define OUT_REG (*(volatile uint32_t *)0x40000000u)

// tools/run_embench_fpga.py waits for this in out_1; bit 0 - result verified
#define DONE_MAGIC 0xE0B00000u

int main(void) {
    arx_perf_t p;
    volatile int result;
    int correct;

    initialise_benchmark();
    warm_caches(WARMUP_HEAT);

    arx_perf_reset();
    result = benchmark();
    arx_perf_stop();

    correct = verify_benchmark(result) == 1;
    arx_perf_read(&p);

    // before printf: JTAG output blocks if no terminal reads it
    OUT_REG = DONE_MAGIC | (uint32_t)correct;

    printf("%s: %s cycles=%lu instret=%lu\n", BENCH_NAME, correct ? "OK" : "FAIL",
           (unsigned long)p.cycles, (unsigned long)p.instret);
    return !correct;
}
