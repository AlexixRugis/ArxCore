// Next PC prediction: every mispredicted path must be squashed, whatever the BTB holds.
#include "test_macros.h"

TEST_BEGIN

    // Loop: back edge is predicted once learned, the exit is a misprediction
    TEST_CASE(2, x14, 8,
        li x14, 0;
        li x1, 8;
    1:  addi x14, x14, 1;
        bne x14, x1, 1b)

    // Same branch alternates taken / not taken
    TEST_CASE(3, x14, 4,
        li x14, 0;
        li x10, 0;
        li x1, 8;
    1:  andi x2, x10, 1;
        bnez x2, 2f;
        addi x14, x14, 1;
    2:  addi x10, x10, 1;
        bne x10, x1, 1b)

    // Same JALR with a different target on each pass
    TEST_CASE(4, x14, 0x1212,
        li x14, 0;
        li x10, 0;
    1:  andi x2, x10, 1;
        la x5, 2f;
        beqz x2, 5f;
        la x5, 3f;
    5:  jalr x0, 0(x5);
        j fail;
    2:  slli x14, x14, 4;
        addi x14, x14, 1;
        j 4f;
    3:  slli x14, x14, 4;
        addi x14, x14, 2;
    4:  addi x10, x10, 1;
        li x1, 4;
        bne x10, x1, 1b)

    // Taken branch to the next instruction needs no redirect
    TEST_CASE(5, x14, 3,
        li x14, 0;
        li x10, 0;
        li x1, 3;
    1:  beq x0, x0, 2f;
    2:  addi x14, x14, 1;
        addi x10, x10, 1;
        bne x10, x1, 1b)

    // Consecutive predicted taken jumps
    TEST_CASE(6, x14, 12,
        li x14, 0;
        li x10, 0;
        li x1, 4;
    1:  j 2f;
        j fail;
    2:  j 3f;
        j fail;
    3:  j 4f;
        j fail;
    4:  addi x14, x14, 3;
        addi x10, x10, 1;
        bne x10, x1, 1b)

    // Two branches with the same BTB index evict each other (64 entries)
    TEST_CASE(7, x14, 0x66,
        li x14, 0;
        li x10, 0;
        li x1, 6;
        j 1f;
        .balign 256;
    1:  j 2f;
        j fail;
    2:  addi x14, x14, 1;
        .balign 256;
        j 3f;
        j fail;
    3:  addi x14, x14, 0x10;
        addi x10, x10, 1;
        bne x10, x1, 1b)

    // Branch learned as taken is later not taken: its shadow must run once
    TEST_CASE(8, x14, 5,
        li x10, 0;
        li x2, 3;
    1:  addi x10, x10, 1;
        blt x10, x2, 1b;
        addi x14, x10, 2)

    TEST_END
