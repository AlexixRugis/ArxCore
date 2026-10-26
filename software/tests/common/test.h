// C test helpers. main() returns 0 on success or the failed check number.
#ifndef TEST_H
#define TEST_H

#include <stdint.h>
#include <stddef.h>
#include "test_env.h"

#define MMIO32(addr) (*(volatile uint32_t *)(addr))

// Return n from the test if cond is false
#define CHECK(n, cond)          \
    do {                        \
        if (!(cond)) return (n); \
    } while (0)

#define CHECK_EQ(n, a, b) CHECK(n, (a) == (b))

void test_putc(char c);
void test_puts(const char *s);

void *memcpy(void *dst, const void *src, size_t n);
void *memset(void *dst, int c, size_t n);
int memcmp(const void *a, const void *b, size_t n);

#endif
