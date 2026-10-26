// Макросы для ассемблерных тестов (по мотивам riscv-tests).
//
// gp (x3) хранит номер текущей проверки. При несовпадении управление
// уходит на метку fail, которая сообщает номер в _test_exit.
// Операнды: x1, x2; результат: x14; эталон: x7. Стек тесты не используют.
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

// ---------- Регистр-регистр ----------

#define TEST_RR(n, inst, exp, v1, v2) \
    li gp, n;                         \
    li x1, v1;                        \
    li x2, v2;                        \
    inst x14, x1, x2;                 \
    li x7, exp;                       \
    bne x14, x7, fail

// Результат читается через `nops` инструкций после записи
#define TEST_RR_DEST_BYPASS(n, nops, inst, exp, v1, v2) \
    li gp, n;                                           \
    li x1, v1;                                          \
    li x2, v2;                                          \
    inst x14, x1, x2;                                   \
    NOPS(nops);                                         \
    addi x6, x14, 0;                                    \
    li x7, exp;                                         \
    bne x6, x7, fail

// Операнды готовы за `n1` и `n2` инструкций до использования
#define TEST_RR_SRC_BYPASS(n, n1, n2, inst, exp, v1, v2) \
    li gp, n;                                            \
    li x1, v1;                                           \
    NOPS(n1);                                            \
    li x2, v2;                                           \
    NOPS(n2);                                            \
    inst x14, x1, x2;                                    \
    li x7, exp;                                          \
    bne x14, x7, fail

// rd совпадает с rs1 / rs2 / обоими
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

// Запись в x0 должна игнорироваться
#define TEST_RR_ZERODEST(n, inst, v1, v2) \
    li gp, n;                             \
    li x1, v1;                            \
    li x2, v2;                            \
    inst x0, x1, x2;                      \
    bne x0, zero, fail

// ---------- Регистр-непосредственное ----------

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

// ---------- Произвольный код ----------

// Выполнить code и сравнить регистр reg с эталоном
#define TEST_CASE(n, reg, exp, code...) \
    li gp, n;                           \
    code;                               \
    li x7, exp;                         \
    bne reg, x7, fail

// ---------- Загрузки / сохранения ----------

// Загрузка из base+off
#define TEST_LD(n, inst, exp, off, base) \
    li gp, n;                            \
    la x1, base;                         \
    inst x14, off(x1);                   \
    li x7, exp;                          \
    bne x14, x7, fail

// Сохранение v в base+off и чтение обратно тем же типом доступа
#define TEST_ST(n, ldi, sti, exp, v, off, base) \
    li gp, n;                                   \
    la x1, base;                                \
    li x2, v;                                   \
    sti x2, off(x1);                            \
    ldi x14, off(x1);                           \
    li x7, exp;                                 \
    bne x14, x7, fail

// Использование результата загрузки через `nops` инструкций
#define TEST_LD_DEST_BYPASS(n, nops, inst, exp, off, base) \
    li gp, n;                                              \
    la x1, base;                                           \
    inst x14, off(x1);                                     \
    NOPS(nops);                                            \
    addi x6, x14, 0;                                       \
    li x7, exp;                                            \
    bne x6, x7, fail

// ---------- Ветвления ----------

// Ветвление должно сработать; инструкции в тени не должны исполниться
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

// Ветвление не должно сработать
#define TEST_BR_NOT_TAKEN(n, inst, v1, v2) \
    li gp, n;                              \
    li x1, v1;                             \
    li x2, v2;                             \
    inst x1, x2, fail

#endif
