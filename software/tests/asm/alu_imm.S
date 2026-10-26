// Операции с непосредственным операндом, LUI, AUIPC.
#include "test_macros.h"

TEST_BEGIN

    // ADDI (12-битный знаковый imm)
    TEST_IMM( 2, addi, 0x00000000, 0x00000000, 0x000)
    TEST_IMM( 3, addi, 0x00000002, 0x00000001, 0x001)
    TEST_IMM( 4, addi, 0xfffff800, 0x00000000, -2048)
    TEST_IMM( 5, addi, 0x000007ff, 0x00000000, 2047)
    TEST_IMM( 6, addi, 0x7ffff800, 0x80000000, -2048)
    TEST_IMM( 7, addi, 0x800007fe, 0x7fffffff, 2047)
    TEST_IMM( 8, addi, 0xffffffff, 0x00000000, -1)
    TEST_IMM( 9, addi, 0x00000000, 0xffffffff, 1)

    // ANDI / ORI / XORI (imm расширяется знаком)
    TEST_IMM(10, andi, 0xff00ff00, 0xff00ff00, -241)    // 0xf0f -> 0xffffff0f
    TEST_IMM(11, andi, 0x000000f0, 0x0ff00ff0, 0x0f0)
    TEST_IMM(12, andi, 0x0000000f, 0x00ff00ff, 0x70f)
    TEST_IMM(13, ori,  0xffffff0f, 0xff00ff00, -241)
    TEST_IMM(14, ori,  0x0ff00ff0, 0x0ff00ff0, 0x0f0)
    TEST_IMM(15, ori,  0x00ff07ff, 0x00ff00ff, 0x70f)
    TEST_IMM(16, xori, 0xff00f00f, 0x00ff0f00, -241)
    TEST_IMM(17, xori, 0x0ff00f00, 0x0ff00ff0, 0x0f0)
    TEST_IMM(18, xori, 0x00ff07f0, 0x00ff00ff, 0x70f)

    // SLLI / SRLI / SRAI
    TEST_IMM(20, slli, 0x00000001, 0x00000001, 0)
    TEST_IMM(21, slli, 0x00004000, 0x00000001, 14)
    TEST_IMM(22, slli, 0x80000000, 0x00000001, 31)
    TEST_IMM(23, slli, 0x90909080, 0x21212121, 7)
    TEST_IMM(24, srli, 0x80000000, 0x80000000, 0)
    TEST_IMM(25, srli, 0x00020000, 0x80000000, 14)
    TEST_IMM(26, srli, 0x00000001, 0x80000000, 31)
    TEST_IMM(27, srli, 0x00424242, 0x21212121, 7)
    TEST_IMM(28, srai, 0x80000000, 0x80000000, 0)
    TEST_IMM(29, srai, 0xfffe0000, 0x80000000, 14)
    TEST_IMM(30, srai, 0xffffffff, 0x80000000, 31)
    TEST_IMM(31, srai, 0x00ffffff, 0x7fffffff, 7)
    TEST_IMM(32, srai, 0xff030303, 0x81818181, 7)

    // SLTI / SLTIU (у SLTIU imm тоже расширяется знаком)
    TEST_IMM(40, slti,  0, 0x00000000, 0)
    TEST_IMM(41, slti,  1, 0x00000003, 7)
    TEST_IMM(42, slti,  0, 0x00000007, 3)
    TEST_IMM(43, slti,  1, 0x80000000, 0)
    TEST_IMM(44, slti,  0, 0x00000000, -2048)
    TEST_IMM(45, slti,  1, 0xffffffff, 0)
    TEST_IMM(46, slti,  0, 0x7fffffff, -1)
    TEST_IMM(50, sltiu, 0, 0x00000000, 0)
    TEST_IMM(51, sltiu, 1, 0x00000003, 7)
    TEST_IMM(52, sltiu, 1, 0x00000000, 1)               // seqz
    TEST_IMM(53, sltiu, 0, 0x00000005, 1)
    TEST_IMM(54, sltiu, 1, 0x7fffffff, -1)              // imm = 0xffffffff
    TEST_IMM(55, sltiu, 0, 0xffffffff, -1)
    TEST_IMM(56, sltiu, 0, 0x80000000, 0x7ff)

    TEST_IMM_SRC1_EQ_DEST(60, addi, 24, 13, 11)
    TEST_IMM_SRC1_EQ_DEST(61, slli, 0x00000080, 1, 7)

    // запись в x0
    TEST_CASE(62, x0, 0, li x1, 0x123; addi x0, x1, 5)

    // LUI
    TEST_CASE(70, x14, 0x00000000, lui x14, 0x00000)
    TEST_CASE(71, x14, 0xffffe800, lui x14, 0xfffff; addi x14, x14, -2048)
    TEST_CASE(72, x14, 0x7ffff000, lui x14, 0x7ffff)
    TEST_CASE(73, x14, 0x80000000, lui x14, 0x80000)
    TEST_CASE(74, x14, 0x00080000, lui x14, 0x80000; srai x14, x14, 12; slli x14, x14, 12; srli x14, x14, 12)
    TEST_CASE(75, x0,  0, lui x0, 0x80000)

    // AUIPC: результат = адрес самой инструкции + (imm << 12)
    TEST_CASE(80, x14, 0x00002000,
        1: auipc x14, 2;
        la x1, 1b;
        sub x14, x14, x1)
    TEST_CASE(81, x14, 0xfffff000,
        1: auipc x14, 0xfffff;
        la x1, 1b;
        sub x14, x14, x1)
    TEST_CASE(82, x14, 0,
        1: auipc x14, 0;
        la x1, 1b;
        sub x14, x14, x1)

TEST_END
