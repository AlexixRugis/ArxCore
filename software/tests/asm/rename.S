// Register rename: consumers must get the youngest value, whatever is in flight.
#include "test_macros.h"

    .data
    .balign 4
word:
    .word 0x11
    .word 0x22

TEST_BEGIN

    // Back-to-back ALU chain
    TEST_CASE(2, x14, 6,
        li x1, 1;
        addi x2, x1, 1;
        addi x3, x2, 1;
        add x14, x3, x3)

    // Same register written again and again while in flight
    TEST_CASE(3, x14, 32,
        li x14, 1;
        add x14, x14, x14;
        add x14, x14, x14;
        add x14, x14, x14;
        add x14, x14, x14;
        add x14, x14, x14)

    // A write to x0 stays zero and takes no dependency
    TEST_CASE(4, x14, 5,
        li x1, 5;
        add x0, x1, x1;
        add x14, x1, x0)

    // Load-use: the consumer waits for the response
    TEST_CASE(5, x14, 0x12,
        la x1, word;
        lw x2, 0(x1);
        addi x14, x2, 1)

    // A load overwritten by an ALU result while in flight
    TEST_CASE(6, x14, 7,
        la x1, word;
        lw x2, 0(x1);
        li x2, 7;
        mv x14, x2)

    // An ALU result overwritten by a load while in flight
    TEST_CASE(7, x14, 0x22,
        la x1, word;
        li x2, 7;
        lw x2, 4(x1);
        mv x14, x2)

    // Load feeding a store, read back
    TEST_CASE(8, x14, 0x11,
        la x1, word;
        lw x2, 0(x1);
        sw x2, 4(x1);
        lw x14, 4(x1);
        li x3, 0x22;
        sw x3, 4(x1))

    // Base register of a load comes from the previous instruction
    TEST_CASE(9, x14, 0x22,
        la x1, word;
        addi x2, x1, 4;
        lw x14, 0(x2))

    // Branch on a register still in flight; the wrong path must not rename x14
    TEST_CASE(10, x14, 1,
        li x14, 1;
        li x1, 3;
        addi x1, x1, -3;
        beqz x1, 1f;
        li x14, 2;
        li x14, 3;
    1:  nop)

    // Mispredicted loop exit: squashed writes leave the old mapping intact
    TEST_CASE(11, x14, 9,
        li x14, 0;
        li x1, 3;
    1:  addi x14, x14, 3;
        addi x1, x1, -1;
        bnez x1, 1b;
        mv x5, x14;
        mv x14, x5)

    // JALR target and link value in flight
    TEST_CASE(12, x14, 0,
        la x2, 1f;
        mv x3, x2;
        jalr x1, 0(x3);
        j fail;
    1:  la x4, 1b;
        addi x4, x4, 0;
        sub x14, x2, x4)

    // Consumers of a slow result, both operands
    TEST_CASE(13, x14, 8,
        li x1, 16;
        li x2, 4;
        divu x5, x1, x2;
        add x14, x5, x5)

    // Multiply feeding a multiply
    TEST_CASE(14, x14, 36,
        li x1, 2;
        mul x2, x1, x1;
        addi x2, x2, -1;
        mul x14, x2, x2;
        addi x14, x14, 27)

    // More writes in a row than spare physical registers
    TEST_CASE(15, x14, 10,
        li x1, 1;
        addi x2, x1, 1;
        addi x3, x2, 1;
        addi x4, x3, 1;
        addi x5, x4, 1;
        addi x6, x5, 1;
        addi x10, x6, 1;
        addi x11, x10, 1;
        addi x12, x11, 1;
        addi x14, x12, 1)

    TEST_END
