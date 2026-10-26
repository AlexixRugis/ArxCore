// Зависимости по данным в конвейере: RAW на разных расстояниях,
// WAW, длинные цепочки, зависимость ветвления/перехода от результата.
#include "test_macros.h"

TEST_BEGIN

    // RAW по результату: чтение через 0..4 инструкции
    TEST_RR_DEST_BYPASS( 2, 0, add, 24, 13, 11)
    TEST_RR_DEST_BYPASS( 3, 1, add, 24, 13, 11)
    TEST_RR_DEST_BYPASS( 4, 2, add, 24, 13, 11)
    TEST_RR_DEST_BYPASS( 5, 3, add, 24, 13, 11)
    TEST_RR_DEST_BYPASS( 6, 4, add, 24, 13, 11)
    TEST_RR_DEST_BYPASS( 7, 0, sll, 0x00002000, 1, 13)
    TEST_RR_DEST_BYPASS( 8, 0, mul, 143, 13, 11)
    TEST_RR_DEST_BYPASS( 9, 1, mul, 143, 13, 11)
    TEST_RR_DEST_BYPASS(10, 0, div, 2, 27, 13)
    TEST_RR_DEST_BYPASS(11, 2, rem, 1, 27, 13)
    TEST_IMM_DEST_BYPASS(12, 0, addi, 24, 13, 11)
    TEST_IMM_DEST_BYPASS(13, 1, srai, 0xfffffff8, -64, 3)

    // RAW по операндам на разных расстояниях
    TEST_RR_SRC_BYPASS(20, 0, 0, add, 24, 13, 11)
    TEST_RR_SRC_BYPASS(21, 0, 1, add, 24, 13, 11)
    TEST_RR_SRC_BYPASS(22, 0, 2, add, 24, 13, 11)
    TEST_RR_SRC_BYPASS(23, 1, 0, sub, 2, 13, 11)
    TEST_RR_SRC_BYPASS(24, 2, 0, sub, 2, 13, 11)
    TEST_RR_SRC_BYPASS(25, 1, 1, mul, 143, 13, 11)
    TEST_RR_SRC_BYPASS(26, 0, 0, divu, 1, 13, 11)

    // Цепочка из зависимых инструкций
    TEST_CASE(30, x14, 10,
        li x14, 0;
        addi x14, x14, 1;
        addi x14, x14, 2;
        addi x14, x14, 3;
        addi x14, x14, 4)

    // Цепочка через несколько регистров
    TEST_CASE(31, x14, 0x00000040,
        li x10, 1;
        slli x11, x10, 1;
        add x12, x11, x11;
        add x13, x12, x12;
        add x10, x13, x13;
        add x14, x10, x10;
        add x14, x14, x14)

    // WAW: последняя запись побеждает
    TEST_CASE(32, x14, 7,
        li x14, 1;
        li x14, 2;
        addi x14, x0, 7)
    TEST_CASE(33, x14, 5,
        li x1, 100;
        li x2, 10;
        div x14, x1, x2;
        addi x14, x0, 5)
    TEST_CASE(34, x14, 0x0ff00ff0,
        la x1, hdat;
        li x14, 3;
        lw x14, 0(x1))
    TEST_CASE(35, x14, 3,
        la x1, hdat;
        lw x14, 0(x1);
        li x14, 3)

    // Чтение регистра, который пишется в той же инструкции
    TEST_CASE(36, x14, 0x000000ff,
        li x14, 0x0f;
        slli x14, x14, 4;
        ori x14, x14, 0x0f)

    // Ветвление по результату загрузки / деления
    TEST_CASE(40, x10, 0,
        li x10, 0;
        la x1, hdat;
        lw x2, 0(x1);
        li x6, 0x0ff00ff0;
        beq x2, x6, 1f;
        addi x10, x10, 1;
    1:  nop)
    TEST_CASE(41, x10, 0,
        li x10, 0;
        li x1, 42;
        li x2, 6;
        div x5, x1, x2;
        addi x5, x5, -7;
        beq x5, zero, 1f;
        addi x10, x10, 1;
    1:  nop)

    // Переход по адресу из памяти
    TEST_CASE(42, x10, 0,
        li x10, 0;
        la x1, hjmp;
        lw x2, 0(x1);
        jalr x0, 0(x2);
        addi x10, x10, 1;
        j fail;
    hjmp_target:
        nop)

    // Использование x0 не создаёт ложных зависимостей
    TEST_CASE(43, x14, 5,
        li x1, 5;
        add x0, x1, x1;
        add x14, x0, x1)

    // Сумма 1..100 в цикле с mul/div внутри
    TEST_CASE(44, x14, 5050,
        li x14, 0;
        li x1, 1;
        li x2, 101;
        li x6, 3;
    1:  mul x10, x1, x6;
        divu x10, x10, x6;
        add x14, x14, x10;
        addi x1, x1, 1;
        bne x1, x2, 1b)

TEST_END

    .data
    .balign 4
hdat:
    .word 0x0ff00ff0
hjmp:
    .word hjmp_target
