// JAL / JALR: адрес возврата, цель перехода, отмена инструкций в тени.
#include "test_macros.h"

TEST_BEGIN

    // JAL: ra = адрес следующей инструкции
    TEST_CASE(2, x14, 0,
        li x10, 0;
        jal x1, 1f;
    2:  addi x10, x10, 1;
        addi x10, x10, 1;
        j fail;
    1:  la x2, 2b;
        sub x14, x1, x2;
        or x14, x14, x10)

    // JAL x0 (j): не пишет в x0
    TEST_CASE(3, x0, 0,
        j 1f;
        j fail;
    1:  nop)

    // JALR: переход по регистру со смещением
    TEST_CASE(4, x14, 0,
        li x10, 0;
        la x2, 1f;
        addi x2, x2, -8;
        jalr x1, 8(x2);
    2:  addi x10, x10, 1;
        j fail;
    1:  la x2, 2b;
        sub x14, x1, x2;
        or x14, x14, x10)

    // JALR: младший бит цели обнуляется
    TEST_CASE(5, x10, 0,
        li x10, 0;
        la x2, 1f;
        jalr x0, 1(x2);
        addi x10, x10, 1;
        j fail;
    1:  nop)

    // JALR: rd == rs1 (цель читается до записи ra)
    TEST_CASE(6, x14, 0,
        la x1, 1f;
        jalr x1, 0(x1);
    2:  j fail;
    1:  la x2, 2b;
        sub x14, x1, x2)

    // JALR с отрицательным смещением
    TEST_CASE(7, x10, 0,
        li x10, 0;
        la x2, 1f;
        addi x2, x2, 16;
        jalr x0, -16(x2);
        addi x10, x10, 1;
        j fail;
    1:  nop)

    // Вызов функции и возврат, вложенный вызов
    TEST_CASE(8, x14, 3,
        li x14, 0;
        jal x1, func_a;
        addi x14, x14, 1)

    // JALR с нечётной целью: PC после перехода чётный, auipc и ra от него верны
    TEST_CASE(10, x14, 0,
        la x2, 1f;
        jalr x1, 1(x2);
    3:  j fail;
    1:  auipc x14, 0;
        la x6, 1b;
        sub x14, x14, x6;
        la x6, 3b;
        sub x6, x1, x6;
        or x14, x14, x6)

    // Цель перехода по только что вычисленному адресу
    TEST_CASE(9, x10, 0,
        li x10, 0;
        la x2, 1f;
        jalr x0, 0(x2);
        addi x10, x10, 1;
    1:  nop)

TEST_END

func_a:
    mv x5, x1
    jal x1, func_b
    addi x14, x14, 1
    jalr x0, 0(x5)

func_b:
    addi x14, x14, 1
    ret
