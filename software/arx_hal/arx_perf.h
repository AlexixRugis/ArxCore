// ArxCore performance counters (src/periph/perf_counters.sv).
// Counters are 32 bit and run while enabled and the core is not halted.
// issue + stall_raw + stall_ex + stall_frontend == cycles.
#ifndef ARX_PERF_H
#define ARX_PERF_H

#include <stdint.h>

#define ARX_PERF_BASE 0x40000100u

#define ARX_PERF_CTRL_EN    0x1u
#define ARX_PERF_CTRL_CLEAR 0x2u

// Same order as the counter registers after CTRL
typedef struct {
    uint32_t cycles;
    uint32_t issue;           // instructions issued ID -> EX
    uint32_t stall_raw;       // EX waits for a source register
    uint32_t stall_ex;        // ID ready, EX busy with MDU or memory
    uint32_t stall_frontend;  // ID has nothing to issue (fetch, redirect)
    uint32_t instret;         // instructions retired
    uint32_t redirect;        // mispredicted next PC
    uint32_t mdu_wait;        // EX waits for MDU
    uint32_t mem_wait;        // MEM request not accepted
    uint32_t wb_wait;         // WB waits for a load response
} arx_perf_t;

#define ARX_PERF_REG(i) (((volatile uint32_t *)ARX_PERF_BASE)[i])

// Clear all counters and start counting
static inline void arx_perf_reset(void) {
    ARX_PERF_REG(0) = ARX_PERF_CTRL_EN | ARX_PERF_CTRL_CLEAR;
}

static inline void arx_perf_start(void) { ARX_PERF_REG(0) = ARX_PERF_CTRL_EN; }
static inline void arx_perf_stop(void) { ARX_PERF_REG(0) = 0; }

// Read all counters; stop them first for a consistent snapshot
static inline void arx_perf_read(arx_perf_t *p) {
    uint32_t *dst = (uint32_t *)p;
    for (unsigned i = 0; i < sizeof(*p) / sizeof(uint32_t); i++) {
        dst[i] = ARX_PERF_REG(i + 1);
    }
}

#endif
