// Операции с памятью в коде, сгенерированном компилятором.
#include "test.h"

struct rec {
    uint8_t  a;
    uint16_t b;
    uint32_t c;
    int8_t   d;
    int16_t  e;
};

static volatile uint8_t  bytes[16];
static volatile uint16_t halves[8];
static uint32_t words[32];
static const struct rec rec_init = {0x81, 0x8182, 0x81828384, -5, -1234};
static struct rec recs[4];

// Четыре подряд lbu разных байт регистра периферии (из sample_apps/main.c)
static int t_llb_diff(void) {
    volatile uint32_t *out = (volatile uint32_t *)PERIPH_OUT;
    uint32_t a0 = PERIPH_OUT + 0, a1 = PERIPH_OUT + 1;
    uint32_t a2 = PERIPH_OUT + 2, a3 = PERIPH_OUT + 3;
    uint32_t v0, v1, v2, v3;

    *out = 0x03020100;
    __asm__ volatile(
        "lbu %0, 0(%4)\n\t"
        "lbu %1, 0(%5)\n\t"
        "lbu %2, 0(%6)\n\t"
        "lbu %3, 0(%7)\n\t"
        : "=&r"(v0), "=&r"(v1), "=&r"(v2), "=&r"(v3)
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3)
        : "memory");

    CHECK_EQ(1, v0, 0);
    CHECK_EQ(2, v1, 1);
    CHECK_EQ(3, v2, 2);
    CHECK_EQ(4, v3, 3);
    CHECK_EQ(5, *out, 0x03020100);
    return 0;
}

static int t_bytes(void) {
    for (int i = 0; i < 16; i++) bytes[i] = (uint8_t)(i * 17 + 3);
    uint32_t sum = 0;
    for (int i = 0; i < 16; i++) sum += bytes[i];
    CHECK_EQ(10, sum, 1832);  // (i * 17 + 3) mod 256

    // знаковое чтение
    int32_t ssum = 0;
    for (int i = 0; i < 16; i++) ssum += (int8_t)bytes[i];
    CHECK_EQ(11, ssum, 40);

    for (int i = 0; i < 8; i++) halves[i] = (uint16_t)(0x8000u + i * 0x1111u);
    int32_t hsum = 0;
    for (int i = 0; i < 8; i++) hsum += (int16_t)halves[i];
    CHECK_EQ(12, hsum, 8 * -32768 + 0x1111 * 28);
    return 0;
}

static int t_words(void) {
    memset(words, 0xa5, sizeof(words));
    for (int i = 0; i < 32; i++) CHECK_EQ(20, words[i], 0xa5a5a5a5u);

    for (int i = 0; i < 32; i++) words[i] = (uint32_t)i * 0x01010101u;
    // байтовый доступ к словам (little endian)
    const uint8_t *p = (const uint8_t *)words;
    for (int i = 0; i < 32 * 4; i++) CHECK_EQ(21, p[i], (uint8_t)(i / 4));

    // копирование с перекрытием вперёд через memcpy по частям
    memcpy(&words[16], &words[0], 16 * sizeof(uint32_t));
    for (int i = 0; i < 16; i++) CHECK_EQ(22, words[16 + i], words[i]);
    CHECK(23, memcmp(&words[0], &words[16], 64) == 0);
    words[31] ^= 1;
    CHECK(24, memcmp(&words[0], &words[16], 64) != 0);
    return 0;
}

static int t_structs(void) {
    for (int i = 0; i < 4; i++) {
        recs[i] = rec_init;
        recs[i].c += (uint32_t)i;
    }
    CHECK_EQ(30, recs[3].a, 0x81);
    CHECK_EQ(31, recs[3].b, 0x8182);
    CHECK_EQ(32, recs[3].c, 0x81828387u);
    CHECK_EQ(33, recs[3].d, -5);
    CHECK_EQ(34, recs[3].e, -1234);

    struct rec tmp = recs[1];
    recs[1] = recs[2];
    recs[2] = tmp;
    CHECK_EQ(35, recs[1].c, 0x81828386u);
    CHECK_EQ(36, recs[2].c, 0x81828385u);
    return 0;
}

// Данные на стеке, передача через указатели
static void __attribute__((noinline)) fill(uint16_t *dst, int n, uint16_t v) {
    for (int i = 0; i < n; i++) dst[i] = (uint16_t)(v + i);
}

static int t_stack(void) {
    uint16_t buf[24];
    fill(buf, 24, 0xfff0);
    uint32_t sum = 0;
    for (int i = 0; i < 24; i++) sum += buf[i];
    // 0xfff0..0xffff (16 шт), затем 0..7
    CHECK_EQ(40, sum, 16 * 0xfff0u + 120 + 28);
    return 0;
}

int main(void) {
    int r;
    if ((r = t_llb_diff())) return r;
    if ((r = t_bytes())) return r;
    if ((r = t_words())) return r;
    if ((r = t_structs())) return r;
    if ((r = t_stack())) return r;
    return 0;
}
