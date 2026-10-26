// Стартовый код для тестов: стек, .bss, .data, вызов main и выход
// через _test_exit(a0). Код 0 - PASS, иначе номер упавшей проверки.
#include "test_env.h"

.section .text.boot
.globl _start
_start:
    la sp, _stack_top

    la a0, _sbss_start
    la a1, _sbss_end
    call zero_words
    la a0, _bss_start
    la a1, _bss_end
    call zero_words

    la a0, _sdata_start
    la a1, _sdata_load
    la a2, _sdata_end
    call copy_words
    la a0, _data_start
    la a1, _data_load
    la a2, _data_end
    call copy_words

    call main
    // fallthrough: a0 = код возврата main

.globl _test_exit
_test_exit:
    slli a0, a0, 1
    ori a0, a0, 1
    li t0, TEST_CTRL
    sw a0, 0(t0)
1:
    j 1b

// a0 = начало, a1 = конец (выровнены на 4)
zero_words:
    bgeu a0, a1, 2f
1:
    sw zero, 0(a0)
    addi a0, a0, 4
    bltu a0, a1, 1b
2:
    ret

// a0 = dst, a1 = src, a2 = конец dst (выровнены на 4)
copy_words:
    bgeu a0, a2, 2f
1:
    lw t0, 0(a1)
    sw t0, 0(a0)
    addi a0, a0, 4
    addi a1, a1, 4
    bltu a0, a2, 1b
2:
    ret
