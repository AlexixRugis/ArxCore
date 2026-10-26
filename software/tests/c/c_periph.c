// Периферия SoC: регистр вывода и таймер.
#include "test.h"

int main(void) {
    // регистр вывода: запись словом и байтами, чтение обратно
    MMIO32(PERIPH_OUT) = 0x12345678;
    CHECK_EQ(1, MMIO32(PERIPH_OUT), 0x12345678);
    *(volatile uint8_t *)(PERIPH_OUT + 1) = 0xab;
    CHECK_EQ(2, MMIO32(PERIPH_OUT), 0x1234ab78);
    *(volatile uint16_t *)(PERIPH_OUT + 2) = 0xcdef;
    CHECK_EQ(3, MMIO32(PERIPH_OUT), 0xcdefab78);

    // таймер растёт (1 тик = 50 тактов)
    uint32_t t0 = MMIO32(PERIPH_TIMER);
    for (volatile int i = 0; i < 100; i++) {
    }
    uint32_t t1 = MMIO32(PERIPH_TIMER);
    CHECK(4, t1 > t0);

    test_puts("c_periph: hello from ArxCore\n");
    return 0;
}
