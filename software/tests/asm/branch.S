// Условные ветвления: срабатывание, несрабатывание, отмена инструкций в тени.
#include "test_macros.h"

TEST_BEGIN

    // BEQ / BNE
    TEST_BR_TAKEN    ( 2, beq,  0, 0)
    TEST_BR_TAKEN    ( 3, beq,  -1, -1)
    TEST_BR_NOT_TAKEN( 4, beq,  0, 1)
    TEST_BR_NOT_TAKEN( 5, beq,  0x80000000, 0)
    TEST_BR_TAKEN    ( 6, bne,  0, 1)
    TEST_BR_TAKEN    ( 7, bne,  0x80000000, 0)
    TEST_BR_NOT_TAKEN( 8, bne,  5, 5)
    TEST_BR_NOT_TAKEN( 9, bne,  -1, -1)

    // BLT / BGE (знаковые)
    TEST_BR_TAKEN    (10, blt,  0, 1)
    TEST_BR_TAKEN    (11, blt,  -1, 1)
    TEST_BR_TAKEN    (12, blt,  -2, -1)
    TEST_BR_TAKEN    (13, blt,  0x80000000, 0x7fffffff)
    TEST_BR_NOT_TAKEN(14, blt,  1, 0)
    TEST_BR_NOT_TAKEN(15, blt,  1, -1)
    TEST_BR_NOT_TAKEN(16, blt,  5, 5)
    TEST_BR_NOT_TAKEN(17, blt,  0x7fffffff, 0x80000000)
    TEST_BR_TAKEN    (20, bge,  0, 0)
    TEST_BR_TAKEN    (21, bge,  1, 0)
    TEST_BR_TAKEN    (22, bge,  1, -1)
    TEST_BR_TAKEN    (23, bge,  0x7fffffff, 0x80000000)
    TEST_BR_NOT_TAKEN(24, bge,  0, 1)
    TEST_BR_NOT_TAKEN(25, bge,  -1, 1)
    TEST_BR_NOT_TAKEN(26, bge,  0x80000000, 0x7fffffff)

    // BLTU / BGEU (беззнаковые)
    TEST_BR_TAKEN    (30, bltu, 0, 1)
    TEST_BR_TAKEN    (31, bltu, 1, -1)
    TEST_BR_TAKEN    (32, bltu, 0x7fffffff, 0x80000000)
    TEST_BR_NOT_TAKEN(33, bltu, -1, 1)
    TEST_BR_NOT_TAKEN(34, bltu, 0x80000000, 0x7fffffff)
    TEST_BR_NOT_TAKEN(35, bltu, 7, 7)
    TEST_BR_TAKEN    (40, bgeu, 7, 7)
    TEST_BR_TAKEN    (41, bgeu, -1, 1)
    TEST_BR_TAKEN    (42, bgeu, 0x80000000, 0x7fffffff)
    TEST_BR_NOT_TAKEN(43, bgeu, 1, -1)
    TEST_BR_NOT_TAKEN(44, bgeu, 0, 1)

    // Ветвление назад: цикл на 10 итераций
    TEST_CASE(50, x14, 10,
        li x14, 0;
        li x1, 10;
    1:  addi x14, x14, 1;
        addi x1, x1, -1;
        bne x1, zero, 1b)

    // Подряд идущие ветвления, обе ветки сработавшие
    TEST_CASE(51, x10, 0,
        li x10, 0;
        li x1, 1;
        beq x1, x1, 1f;
        addi x10, x10, 1;
    1:  bne x1, zero, 2f;
        addi x10, x10, 1;
    2:  nop)

    // Несработавшее ветвление сразу за сработавшим
    TEST_CASE(52, x10, 1,
        li x10, 0;
        li x1, 1;
        bne x1, x1, fail;
        addi x10, x10, 1;
        beq x1, zero, fail)

    // Ветвление по значению, вычисленному непосредственно перед ним
    TEST_CASE(53, x10, 0,
        li x10, 0;
        li x1, 3;
        addi x2, x1, -3;
        beq x2, zero, 1f;
        addi x10, x10, 1;
    1:  nop)

TEST_END
