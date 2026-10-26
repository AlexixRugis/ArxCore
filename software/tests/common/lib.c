// Минимальная библиотека для тестов (без newlib).
#include "test.h"

void test_putc(char c) {
    MMIO32(TEST_CONSOLE) = (uint8_t)c;
}

void test_puts(const char *s) {
    while (*s) test_putc(*s++);
}

void *memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = dst;
    const uint8_t *s = src;
    while (n--) *d++ = *s++;
    return dst;
}

void *memset(void *dst, int c, size_t n) {
    uint8_t *d = dst;
    while (n--) *d++ = (uint8_t)c;
    return dst;
}

int memcmp(const void *a, const void *b, size_t n) {
    const uint8_t *x = a, *y = b;
    for (; n; n--, x++, y++)
        if (*x != *y) return *x - *y;
    return 0;
}
