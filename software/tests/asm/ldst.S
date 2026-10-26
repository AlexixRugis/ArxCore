// Загрузки/сохранения: все ширины и смещения, расширение знака,
// чтение из ROM и RAM, зависимости через память.
#include "test_macros.h"

TEST_BEGIN

    // LW / LH / LHU / LB / LBU из RAM (.data)
    TEST_LD( 2, lw,  0x00ff00ff, 0,  tdat)
    TEST_LD( 3, lw,  0xff00ff00, 4,  tdat)
    TEST_LD( 4, lw,  0x0ff00ff0, 8,  tdat)
    TEST_LD( 5, lw,  0xf00ff00f, 12, tdat)
    TEST_LD( 6, lw,  0x00ff00ff, -12, tdat4)

    TEST_LD(10, lh,  0x000000ff, 0,  tdat)
    TEST_LD(11, lh,  0x000000ff, 2,  tdat)
    TEST_LD(12, lh,  0xffffff00, 4,  tdat)
    TEST_LD(13, lh,  0xffffff00, 6,  tdat)
    TEST_LD(14, lh,  0x00000ff0, 8,  tdat)
    TEST_LD(15, lh,  0xfffff00f, 14, tdat)
    TEST_LD(16, lhu, 0x0000ff00, 4,  tdat)
    TEST_LD(17, lhu, 0x0000f00f, 14, tdat)
    TEST_LD(18, lhu, 0x00000ff0, 10, tdat)

    TEST_LD(20, lb,  0xffffffff, 0,  tdat)
    TEST_LD(21, lb,  0x00000000, 1,  tdat)
    TEST_LD(22, lb,  0xffffffff, 2,  tdat)
    TEST_LD(23, lb,  0x00000000, 3,  tdat)
    TEST_LD(24, lb,  0xfffffff0, 8,  tdat)
    TEST_LD(25, lb,  0x0000000f, 9,  tdat)
    TEST_LD(26, lbu, 0x000000ff, 0,  tdat)
    TEST_LD(27, lbu, 0x00000000, 1,  tdat)
    TEST_LD(28, lbu, 0x000000f0, 8,  tdat)
    TEST_LD(29, lbu, 0x000000f0, 15, tdat)
    TEST_LD(30, lb,  0x0000000f, -1, tdat4)

    // Загрузки из ROM (.rodata)
    TEST_LD(35, lw,  0xdeadbeef, 0, rodat)
    TEST_LD(36, lhu, 0x0000dead, 2, rodat)
    TEST_LD(37, lh,  0xffffbeef, 0, rodat)
    TEST_LD(38, lbu, 0x000000ad, 2, rodat)
    TEST_LD(39, lb,  0xffffffde, 3, rodat)

    // SW / SH / SB с чтением обратно
    TEST_ST(40, lw,  sw, 0x00aa00aa, 0x00aa00aa, 0,  sbuf)
    TEST_ST(41, lw,  sw, 0xaa00aa00, 0xaa00aa00, 4,  sbuf)
    TEST_ST(42, lw,  sw, 0x0aa00aa0, 0x0aa00aa0, 8,  sbuf)
    TEST_ST(43, lh,  sh, 0x000000aa, 0x000000aa, 0,  sbuf)
    TEST_ST(44, lh,  sh, 0xffffaa00, 0xffffaa00, 2,  sbuf)
    TEST_ST(45, lhu, sh, 0x0000beef, 0x1234beef, 6,  sbuf)
    TEST_ST(46, lb,  sb, 0xffffffaa, 0xffffffaa, 0,  sbuf)
    TEST_ST(47, lb,  sb, 0x00000000, 0x00000000, 1,  sbuf)
    TEST_ST(48, lbu, sb, 0x000000ef, 0x1234abef, 2,  sbuf)
    TEST_ST(49, lbu, sb, 0x0000000a, 0xfffff00a, 3,  sbuf)

    // Частичная запись не портит соседние байты
    TEST_CASE(50, x14, 0x11bb2233,
        la x1, sbuf;
        li x2, 0x11223344;
        sw x2, 16(x1);
        li x2, 0xbb;
        sb x2, 18(x1);
        li x2, 0x2233;
        sh x2, 16(x1);
        lw x14, 16(x1))
    TEST_CASE(51, x14, 0x55667788,
        la x1, sbuf;
        li x2, 0x77880000;
        sw x2, 20(x1);
        li x2, 0x88;
        sb x2, 20(x1);
        li x2, 0x77;
        sb x2, 21(x1);
        li x2, 0x5566;
        sh x2, 22(x1);
        lw x14, 20(x1))

    // Четыре подряд загрузки разных байт одного слова (t_llb_diff)
    TEST_CASE(52, x14, 0x03020100,
        la x1, sbuf;
        li x2, 0x03020100;
        sw x2, 24(x1);
        lbu x10, 24(x1);
        lbu x11, 25(x1);
        lbu x12, 26(x1);
        lbu x13, 27(x1);
        slli x11, x11, 8;
        slli x12, x12, 16;
        slli x13, x13, 24;
        or x14, x10, x11;
        or x14, x14, x12;
        or x14, x14, x13)

    // Сохранение сразу после загрузки, адрес из только что загруженного значения
    TEST_CASE(53, x14, 0x0000c0de,
        la x1, ptr;
        lw x2, 0(x1);
        li x10, 0xc0de;
        sw x10, 0(x2);
        lw x14, 0(x2))

    // Загрузка -> использование результата через 0..3 инструкции
    TEST_LD_DEST_BYPASS(60, 0, lw, 0x0ff00ff0, 8, tdat)
    TEST_LD_DEST_BYPASS(61, 1, lw, 0xf00ff00f, 12, tdat)
    TEST_LD_DEST_BYPASS(62, 2, lh, 0xffffff00, 4, tdat)
    TEST_LD_DEST_BYPASS(63, 3, lbu, 0x000000f0, 8, tdat)

    // Загрузка в x0 не меняет x0
    TEST_CASE(64, x0, 0, la x1, tdat; lw x0, 0(x1))

    // Сохранение и немедленная загрузка по разным адресам того же слова
    TEST_CASE(65, x14, 0x00005a5a,
        la x1, sbuf;
        sw zero, 28(x1);
        li x2, 0x5a;
        sb x2, 28(x1);
        sb x2, 29(x1);
        lhu x14, 28(x1))

TEST_END

    .section .rodata
    .balign 4
rodat:
    .word 0xdeadbeef

    .data
    .balign 4
tdat:
    .word 0x00ff00ff
    .word 0xff00ff00
    .word 0x0ff00ff0
tdat4:
    .word 0xf00ff00f
ptr:
    .word sbuf + 32

    .bss
    .balign 4
sbuf:
    .space 64
