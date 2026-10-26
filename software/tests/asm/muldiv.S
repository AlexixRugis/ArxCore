// Расширение M: умножение, деление, граничные случаи.
#include "test_macros.h"

TEST_BEGIN

    // MUL
    TEST_RR( 2, mul, 0x00000000, 0x00000000, 0x00000000)
    TEST_RR( 3, mul, 0x00000001, 0x00000001, 0x00000001)
    TEST_RR( 4, mul, 0x00000015, 0x00000003, 0x00000007)
    TEST_RR( 5, mul, 0x00000000, 0x00000000, 0xffff8000)
    TEST_RR( 6, mul, 0x00000000, 0x80000000, 0x00000000)
    TEST_RR( 7, mul, 0x00000000, 0x80000000, 0xffff8000)
    TEST_RR( 8, mul, 0x0000ff7f, 0xaaaaaaab, 0x0002fe7d)
    TEST_RR( 9, mul, 0x00000001, 0xffffffff, 0xffffffff)
    TEST_RR(10, mul, 0xffffffff, 0xffffffff, 0x00000001)
    TEST_RR(11, mul, 0x80000000, 0x80000000, 0xffffffff)

    // MULH (знак x знак)
    TEST_RR(20, mulh, 0x00000000, 0x00000000, 0x00000000)
    TEST_RR(21, mulh, 0x00000000, 0x00000003, 0x00000007)
    TEST_RR(22, mulh, 0xffffffff, 0xffffffff, 0x00000001)
    TEST_RR(23, mulh, 0x00000000, 0xffffffff, 0xffffffff)
    TEST_RR(24, mulh, 0x00000000, 0x80000000, 0xffffffff)
    TEST_RR(25, mulh, 0x40000000, 0x80000000, 0x80000000)
    TEST_RR(26, mulh, 0xffff0081, 0xaaaaaaab, 0x0002fe7d)
    TEST_RR(27, mulh, 0x3fffffff, 0x7fffffff, 0x7fffffff)

    // MULHSU (знак x беззнак)
    TEST_RR(30, mulhsu, 0x00000000, 0x00000003, 0x00000007)
    TEST_RR(31, mulhsu, 0xffffffff, 0xffffffff, 0x00000001)
    TEST_RR(32, mulhsu, 0xffffffff, 0xffffffff, 0xffffffff)
    TEST_RR(33, mulhsu, 0x80000000, 0x80000000, 0xffffffff)
    TEST_RR(34, mulhsu, 0x7ffffffe, 0x7fffffff, 0xffffffff)
    TEST_RR(35, mulhsu, 0xffff0081, 0xaaaaaaab, 0x0002fe7d)

    // MULHU (беззнак x беззнак)
    TEST_RR(40, mulhu, 0x00000000, 0x00000003, 0x00000007)
    TEST_RR(41, mulhu, 0x00000000, 0xffffffff, 0x00000001)
    TEST_RR(42, mulhu, 0xfffffffe, 0xffffffff, 0xffffffff)
    TEST_RR(43, mulhu, 0x7fffffff, 0x80000000, 0xffffffff)
    TEST_RR(44, mulhu, 0x0001fefe, 0xaaaaaaab, 0x0002fe7d)

    // DIV / DIVU
    TEST_RR(50, div,  3, 20, 6)
    TEST_RR(51, div,  -3, -20, 6)
    TEST_RR(52, div,  -3, 20, -6)
    TEST_RR(53, div,  3, -20, -6)
    TEST_RR(54, div,  0, 5, 7)
    TEST_RR(55, div,  0x80000000, 0x80000000, 1)
    TEST_RR(56, div,  0x80000000, 0x80000000, -1)   // переполнение
    TEST_RR(57, div,  -1, 0x80000000, 0)            // деление на 0
    TEST_RR(58, div,  -1, 1, 0)
    TEST_RR(59, div,  -1, 0, 0)
    TEST_RR(60, divu, 3, 20, 6)
    TEST_RR(61, divu, 715827879, -20, 6)
    TEST_RR(62, divu, 0, 20, -6)
    TEST_RR(63, divu, 0, -20, -6)
    TEST_RR(64, divu, 0x80000000, 0x80000000, 1)
    TEST_RR(65, divu, 0, 0x80000000, -1)
    TEST_RR(66, divu, -1, 0x80000000, 0)
    TEST_RR(67, divu, -1, 1, 0)
    TEST_RR(68, divu, -1, 0, 0)
    TEST_RR(69, divu, 1, 0xffffffff, 0xffffffff)

    // REM / REMU
    TEST_RR(70, rem,  2, 20, 6)
    TEST_RR(71, rem,  -2, -20, 6)
    TEST_RR(72, rem,  2, 20, -6)
    TEST_RR(73, rem,  -2, -20, -6)
    TEST_RR(74, rem,  0, 0x80000000, 1)
    TEST_RR(75, rem,  0, 0x80000000, -1)            // переполнение
    TEST_RR(76, rem,  0x80000000, 0x80000000, 0)    // деление на 0
    TEST_RR(77, rem,  1, 1, 0)
    TEST_RR(78, rem,  0, 0, 0)
    TEST_RR(80, remu, 2, 20, 6)
    TEST_RR(81, remu, 2, -20, 6)
    TEST_RR(82, remu, 20, 20, -6)
    TEST_RR(83, remu, -20, -20, -6)
    TEST_RR(84, remu, 0, 0x80000000, 1)
    TEST_RR(85, remu, 0x80000000, 0x80000000, -1)
    TEST_RR(86, remu, 0x80000000, 0x80000000, 0)
    TEST_RR(87, remu, 1, 1, 0)
    TEST_RR(88, remu, 0, 0, 0)

    // rd совпадает с источниками
    TEST_RR_SRC1_EQ_DEST (90, mul, 143, 13, 11)
    TEST_RR_SRC2_EQ_DEST (91, div, 1, 13, 11)
    TEST_RR_SRC12_EQ_DEST(92, mul, 169, 13)
    TEST_RR_SRC12_EQ_DEST(93, rem, 0, 13)
    TEST_RR_ZERODEST     (94, mul, 13, 11)
    TEST_RR_ZERODEST     (95, div, 13, 11)

    // Зависимые подряд: mul -> div -> rem -> mul
    TEST_CASE(96, x14, 0x00000021,
        li x1, 100;
        li x2, 7;
        mul x10, x1, x2;
        div x11, x10, x2;
        rem x12, x11, x2;
        mul x13, x12, x11;
        addi x14, x13, 33-200)

    // Независимые mul/div вперемешку с ALU
    TEST_CASE(97, x14, 0,
        li x1, 1000;
        li x2, 10;
        div x10, x1, x2;
        addi x11, x1, 1;
        mul x12, x2, x2;
        sub x13, x10, x12;
        sub x14, x11, x1;
        addi x14, x14, -1;
        or x14, x14, x13)

TEST_END
