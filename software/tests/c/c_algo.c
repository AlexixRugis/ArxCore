// Небольшие алгоритмы: рекурсия, косвенные вызовы, switch,
// 64-битная арифметика (libgcc), сортировка, CRC32.
#include "test.h"

static uint32_t __attribute__((noinline)) fib(uint32_t n) {
    return n < 2 ? n : fib(n - 1) + fib(n - 2);
}

static uint32_t crc32(const uint8_t *p, size_t n) {
    uint32_t crc = 0xffffffffu;
    while (n--) {
        crc ^= *p++;
        for (int k = 0; k < 8; k++) crc = (crc >> 1) ^ (0xedb88320u & -(crc & 1));
    }
    return ~crc;
}

static uint32_t op_add(uint32_t a, uint32_t b) { return a + b; }
static uint32_t op_sub(uint32_t a, uint32_t b) { return a - b; }
static uint32_t op_mul(uint32_t a, uint32_t b) { return a * b; }
static uint32_t op_div(uint32_t a, uint32_t b) { return a / b; }

static uint32_t (*const ops[4])(uint32_t, uint32_t) = {op_add, op_sub, op_mul, op_div};

static int __attribute__((noinline)) classify(int x) {
    switch (x) {
        case 0: return 11;
        case 1: return 22;
        case 2: return 33;
        case 3: return 44;
        case 4: return 55;
        case 5: return 66;
        case 6: return 77;
        case 7: return 88;
        default: return -1;
    }
}

static uint32_t lcg_state = 12345;
static uint32_t lcg(void) {
    lcg_state = lcg_state * 1103515245u + 12345u;
    return lcg_state >> 8;
}

static int32_t arr[48];

int main(void) {
    // рекурсия
    CHECK_EQ(1, fib(12), 144);

    // CRC32 эталонной строки
    static const char s[] = "123456789";
    CHECK_EQ(2, crc32((const uint8_t *)s, 9), 0xcbf43926u);

    // косвенные вызовы
    uint32_t acc = 100;
    for (int i = 0; i < 8; i++) acc = ops[i & 3](acc, (uint32_t)(i + 3));
    CHECK_EQ(3, acc, 72);

    // switch с таблицей переходов
    int csum = 0;
    for (int i = -1; i < 9; i++) csum += classify(i);
    CHECK_EQ(4, csum, 11 + 22 + 33 + 44 + 55 + 66 + 77 + 88 - 2);

    // 64-битная арифметика
    volatile uint64_t a = 0x123456789abcdef0ull;
    volatile uint64_t b = 12345;
    CHECK_EQ(5, a / b, 0x000060a45f5207dbull);
    CHECK_EQ(6, a % b, 3885);
    CHECK_EQ(7, a * b, 0xdddddddddddaa370ull);
    volatile int64_t c = -0x123456789ll;
    CHECK_EQ(8, c >> 7, -0x2468acfll - 1);
    CHECK_EQ(9, (uint64_t)c >> 60, 0xf);

    // сортировка вставками; сумма и xor должны сохраниться
    int32_t sum0 = 0, xor0 = 0;
    for (int i = 0; i < 48; i++) {
        arr[i] = (int32_t)lcg() - 0x400000;
        sum0 += arr[i];
        xor0 ^= arr[i];
    }
    for (int i = 1; i < 48; i++) {
        int32_t v = arr[i];
        int j = i - 1;
        while (j >= 0 && arr[j] > v) {
            arr[j + 1] = arr[j];
            j--;
        }
        arr[j + 1] = v;
    }
    int32_t sum1 = 0, xor1 = 0;
    for (int i = 0; i < 48; i++) {
        if (i > 0) CHECK(10, arr[i - 1] <= arr[i]);
        sum1 += arr[i];
        xor1 ^= arr[i];
    }
    CHECK_EQ(11, sum1, sum0);
    CHECK_EQ(12, xor1, xor0);

    return 0;
}
