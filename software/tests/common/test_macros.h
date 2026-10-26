// Assembly test macros (after riscv-tests).
//
// gp (x3) holds the current check number; a mismatch jumps to fail, which
// reports it via _test_exit. Operands: x1, x2; result: x14; expected: x7.
// Tests do not use the stack.
#ifndef TEST_MACROS_H
#define TEST_MACROS_H

#include "test_env.h"

#define TEST_BEGIN   \
    .text;           \
    .globl main;     \
main:

#define TEST_END     \
    li a0, 0;        \
    j _test_exit;    \
fail:                \
    mv a0, gp;       \
    j _test_exit

#define NOPS(n) .rept n; nop; .endr

// ---------- register-register ----------

#define TEST_RR(n, inst, exp, v1, v2) \
    li gp, n;                         \
    li x1, v1;                        \
    li x2, v2;                        \
    inst x14, x1, x2;                 \
    li x7, exp;                       \
    bne x14, x7, fail

// Read the result `nops` instructions after the write
#define TEST_RR_DEST_BYPASS(n, nops, inst, exp, v1, v2) \
    li gp, n;                                           \
    li x1, v1;                                          \
    li x2, v2;                                          \
    inst x14, x1, x2;                                   \
    NOPS(nops);                                         \
    addi x6, x14, 0;                                    \
    li x7, exp;                                         \
    bne x6, x7, fail

// Operands become ready `n1` and `n2` instructions before use
#define TEST_RR_SRC_BYPASS(n, n1, n2, inst, exp, v1, v2) \
    li gp, n;                                            \
    li x1, v1;                                           \
    NOPS(n1);                                            \
    li x2, v2;                                           \
    NOPS(n2);                                            \
    inst x14, x1, x2;                                    \
    li x7, exp;                                          \
    bne x14, x7, fail

// rd equals rs1 / rs2 / both
#define TEST_RR_SRC1_EQ_DEST(n, inst, exp, v1, v2) \
    li gp, n;                                      \
    li x1, v1;                                     \
    li x2, v2;                                     \
    inst x1, x1, x2;                               \
    li x7, exp;                                    \
    bne x1, x7, fail

#define TEST_RR_SRC2_EQ_DEST(n, inst, exp, v1, v2) \
    li gp, n;                                      \
    li x1, v1;                                     \
    li x2, v2;                                     \
    inst x2, x1, x2;                               \
    li x7, exp;                                    \
    bne x2, x7, fail

#define TEST_RR_SRC12_EQ_DEST(n, inst, exp, v1) \
    li gp, n;                                   \
    li x1, v1;                                  \
    inst x1, x1, x1;                            \
    li x7, exp;                                 \
    bne x1, x7, fail

// Writes to x0 are ignored
#define TEST_RR_ZERODEST(n, inst, v1, v2) \
    li gp, n;                             \
    li x1, v1;                            \
    li x2, v2;                            \
    inst x0, x1, x2;                      \
    bne x0, zero, fail

// ---------- register-immediate ----------

#define TEST_IMM(n, inst, exp, v1, imm) \
    li gp, n;                           \
    li x1, v1;                          \
    inst x14, x1, imm;                  \
    li x7, exp;                         \
    bne x14, x7, fail

#define TEST_IMM_SRC1_EQ_DEST(n, inst, exp, v1, imm) \
    li gp, n;                                        \
    li x1, v1;                                       \
    inst x1, x1, imm;                                \
    li x7, exp;                                      \
    bne x1, x7, fail

#define TEST_IMM_DEST_BYPASS(n, nops, inst, exp, v1, imm) \
    li gp, n;                                             \
    li x1, v1;                                            \
    inst x14, x1, imm;                                    \
    NOPS(nops);                                           \
    addi x6, x14, 0;                                      \
    li x7, exp;                                           \
    bne x6, x7, fail

// ---------- arbitrary code ----------

// Run code and compare reg with the expected value
#define TEST_CASE(n, reg, exp, code...) \
    li gp, n;                           \
    code;                               \
    li x7, exp;                         \
    bne reg, x7, fail

// ---------- loads / stores ----------

// Load from base+off
#define TEST_LD(n, inst, exp, off, base) \
    li gp, n;                            \
    la x1, base;                         \
    inst x14, off(x1);                   \
    li x7, exp;                          \
    bne x14, x7, fail

// Store v to base+off and read it back with the matching load
#define TEST_ST(n, ldi, sti, exp, v, off, base) \
    li gp, n;                                   \
    la x1, base;                                \
    li x2, v;                                   \
    sti x2, off(x1);                            \
    ldi x14, off(x1);                           \
    li x7, exp;                                 \
    bne x14, x7, fail

// Use the loaded value `nops` instructions later
#define TEST_LD_DEST_BYPASS(n, nops, inst, exp, off, base) \
    li gp, n;                                              \
    la x1, base;                                           \
    inst x14, off(x1);                                     \
    NOPS(nops);                                            \
    addi x6, x14, 0;                                       \
    li x7, exp;                                            \
    bne x6, x7, fail

// ---------- branches ----------

// Branch must be taken; shadow instructions must not execute
#define TEST_BR_TAKEN(n, inst, v1, v2) \
    li gp, n;                          \
    li x1, v1;                         \
    li x2, v2;                         \
    li x10, 0;                         \
    inst x1, x2, 1f;                   \
    addi x10, x10, 1;                  \
    addi x10, x10, 1;                  \
    addi x10, x10, 1;                  \
    j fail;                            \
1:  bne x10, zero, fail

// Branch must not be taken
#define TEST_BR_NOT_TAKEN(n, inst, v1, v2) \
    li gp, n;                              \
    li x1, v1;                             \
    li x2, v2;                             \
    inst x1, x2, fail

#endif
