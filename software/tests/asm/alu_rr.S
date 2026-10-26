// Регистр-регистровые операции RV32I.
#include "test_macros.h"

TEST_BEGIN

    // ADD
    TEST_RR( 2, add, 0x00000000, 0x00000000, 0x00000000)
    TEST_RR( 3, add, 0x00000002, 0x00000001, 0x00000001)
    TEST_RR( 4, add, 0x0000000a, 0x00000003, 0x00000007)
    TEST_RR( 5, add, 0xffff8000, 0x00000000, 0xffff8000)
    TEST_RR( 6, add, 0x80000000, 0x80000000, 0x00000000)
    TEST_RR( 7, add, 0x7fff8000, 0x80000000, 0xffff8000)
    TEST_RR( 8, add, 0x80007ffe, 0x7fffffff, 0x00007fff)
    TEST_RR( 9, add, 0xffffffff, 0x00000000, 0xffffffff)
    TEST_RR(10, add, 0x00000000, 0xffffffff, 0x00000001)
    TEST_RR(11, add, 0x80000000, 0x7fffffff, 0x00000001)

    // SUB
    TEST_RR(20, sub, 0x00000000, 0x00000000, 0x00000000)
    TEST_RR(21, sub, 0x00000000, 0x00000001, 0x00000001)
    TEST_RR(22, sub, 0xfffffffc, 0x00000003, 0x00000007)
    TEST_RR(23, sub, 0x00008000, 0x00000000, 0xffff8000)
    TEST_RR(24, sub, 0x80008000, 0x80000000, 0xffff8000)
    TEST_RR(25, sub, 0x7fffffff, 0x80000000, 0x00000001)
    TEST_RR(26, sub, 0x00000001, 0x00000000, 0xffffffff)
    TEST_RR(27, sub, 0xfffffffe, 0xffffffff, 0x00000001)

    // AND / OR / XOR
    TEST_RR(30, and, 0x0f000f00, 0xff00ff00, 0x0f0f0f0f)
    TEST_RR(31, and, 0x00f000f0, 0x0ff00ff0, 0xf0f0f0f0)
    TEST_RR(32, and, 0x000f000f, 0x00ff00ff, 0x0f0f0f0f)
    TEST_RR(33, or,  0xff0fff0f, 0xff00ff00, 0x0f0f0f0f)
    TEST_RR(34, or,  0xfff0fff0, 0x0ff00ff0, 0xf0f0f0f0)
    TEST_RR(35, or,  0x0fff0fff, 0x00ff00ff, 0x0f0f0f0f)
    TEST_RR(36, xor, 0xf00ff00f, 0xff00ff00, 0x0f0f0f0f)
    TEST_RR(37, xor, 0xff00ff00, 0x0ff00ff0, 0xf0f0f0f0)
    TEST_RR(38, xor, 0x0ff00ff0, 0x00ff00ff, 0x0f0f0f0f)

    // SLL / SRL / SRA (используются только младшие 5 бит rs2)
    TEST_RR(40, sll, 0x00000001, 0x00000001, 0)
    TEST_RR(41, sll, 0x00000080, 0x00000001, 7)
    TEST_RR(42, sll, 0x80000000, 0x00000001, 31)
    TEST_RR(43, sll, 0x42424242, 0x21212121, 1)
    TEST_RR(44, sll, 0x90909080, 0x21212121, 7)
    TEST_RR(45, sll, 0x21212121, 0x21212121, 0xffffffe0)
    TEST_RR(46, sll, 0x80000000, 0x21212121, 0xffffffff)
    TEST_RR(47, srl, 0x80000000, 0x80000000, 0)
    TEST_RR(48, srl, 0x01000000, 0x80000000, 7)
    TEST_RR(49, srl, 0x00000001, 0x80000000, 31)
    TEST_RR(50, srl, 0x00000001, 0xffffffff, 0xffffffff)
    TEST_RR(51, srl, 0x10909090, 0x21212121, 1)
    TEST_RR(52, sra, 0x80000000, 0x80000000, 0)
    TEST_RR(53, sra, 0xff000000, 0x80000000, 7)
    TEST_RR(54, sra, 0xffffffff, 0x80000000, 31)
    TEST_RR(55, sra, 0x00ffffff, 0x7fffffff, 7)
    TEST_RR(56, sra, 0xffffffff, 0x81818181, 0xffffffff)
    TEST_RR(57, sra, 0xff030303, 0x81818181, 7)

    // SLT / SLTU
    TEST_RR(60, slt,  0, 0x00000000, 0x00000000)
    TEST_RR(61, slt,  0, 0x00000001, 0x00000001)
    TEST_RR(62, slt,  1, 0x00000003, 0x00000007)
    TEST_RR(63, slt,  0, 0x00000007, 0x00000003)
    TEST_RR(64, slt,  1, 0x80000000, 0x00000000)
    TEST_RR(65, slt,  0, 0x7fffffff, 0x80000000)
    TEST_RR(66, slt,  1, 0xffffffff, 0x00000001)
    TEST_RR(67, slt,  0, 0x00000000, 0xffffffff)
    TEST_RR(68, slt,  1, 0x80000000, 0x7fffffff)
    TEST_RR(70, sltu, 0, 0x00000000, 0x00000000)
    TEST_RR(71, sltu, 1, 0x00000003, 0x00000007)
    TEST_RR(72, sltu, 0, 0x80000000, 0x00000000)
    TEST_RR(73, sltu, 1, 0x7fffffff, 0x80000000)
    TEST_RR(74, sltu, 0, 0xffffffff, 0x00000001)
    TEST_RR(75, sltu, 1, 0x00000000, 0xffffffff)
    TEST_RR(76, sltu, 1, 0xfffffffe, 0xffffffff)

    // rd совпадает с источниками
    TEST_RR_SRC1_EQ_DEST (80, add, 24, 13, 11)
    TEST_RR_SRC2_EQ_DEST (81, sub,  2, 13, 11)
    TEST_RR_SRC12_EQ_DEST(82, add, 26, 13)
    TEST_RR_SRC12_EQ_DEST(83, xor,  0, 13)

    // x0 как приёмник и как источник
    TEST_RR_ZERODEST(90, add, 0x11, 0x22)
    TEST_RR_ZERODEST(91, sll, 0x11, 3)
    TEST_CASE(92, x14, 15, li x1, 15; add x14, x0, x1)
    TEST_CASE(93, x14, 0xfffffff1, li x1, 15; sub x14, x0, x1)

TEST_END
