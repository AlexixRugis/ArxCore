// Performance counters: invariants that hold on RTL and on the reference model.
#include "test.h"
#include "arx_perf.h"

static volatile uint32_t data[16];

static uint32_t work(void) {
    uint32_t acc = 1;
    for (int i = 0; i < 16; i++) {
        data[i] = acc * 3 + (uint32_t)i;
        acc = data[i] / 5 + acc;
    }
    return acc;
}

int main(void) {
    arx_perf_t p, q;

    arx_perf_reset();
    uint32_t r = work();
    arx_perf_stop();
    arx_perf_read(&p);

    CHECK(1, r != 0);
    CHECK(2, p.cycles > 0);
    // every cycle is classified exactly once at ID -> EX
    CHECK_EQ(3, p.issue + p.stall_raw + p.stall_ex + p.stall_frontend, p.cycles);
    // issued and retired differ only by the instructions in flight
    CHECK(4, p.issue - p.instret + 4 <= 8);
    CHECK(5, p.instret > 100);
    CHECK(6, p.redirect >= 1);  // the first back edge misses the BTB

    // stopped counters do not change
    arx_perf_read(&q);
    CHECK_EQ(7, q.cycles, p.cycles);
    CHECK_EQ(8, q.instret, p.instret);

    // clear
    arx_perf_reset();
    arx_perf_stop();
    arx_perf_read(&q);
    CHECK(9, q.cycles < 16);
    CHECK(10, q.instret < 16);

    arx_perf_start();
    return 0;
}
