#!/usr/bin/env python3
"""Эталонная модель ISA для тестов ArxCore (Unicorn, RV32).

Запускает тот же ELF, что и ArxCore_tb, с той же картой памяти и тем же
протоколом завершения (запись в TEST_CTRL). Код выхода: 0 - PASS,
1 - FAIL, 2 - таймаут или исключение.

Установка зависимостей:
    python3 -m venv tools/.venv
    tools/.venv/bin/pip install unicorn pyelftools
"""
import argparse
import sys

from elftools.elf.elffile import ELFFile
from unicorn import Uc, UcError, UC_ARCH_RISCV, UC_MODE_RISCV32
from unicorn.riscv_const import UC_RISCV_REG_PC

ROM_BASE, ROM_SIZE = 0x0000_0000, 256 * 1024
RAM_BASE, RAM_SIZE = 0x2000_0000, 128 * 1024
PERIPH_BASE, PERIPH_SIZE = 0x4000_0000, 0x1000

PERIPH_OUT = 0x00
PERIPH_TIMER = 0x04
TEST_CTRL = 0xF0
TEST_CONSOLE = 0xF4


class Periph:
    def __init__(self):
        self.out = 0
        self.timer = 0
        self.result = None

    def read(self, uc, offset, size, data):
        word = offset & ~3
        if word == PERIPH_OUT:
            value = self.out
        elif word == PERIPH_TIMER:
            self.timer += 1  # монотонный счётчик вместо реального времени
            value = self.timer
        else:
            value = 0
        shift = (offset & 3) * 8
        return (value >> shift) & ((1 << (size * 8)) - 1)

    def write(self, uc, offset, size, value, data):
        word = offset & ~3
        if word == PERIPH_OUT:
            shift = (offset & 3) * 8
            mask = ((1 << (size * 8)) - 1) << shift
            self.out = (self.out & ~mask) | ((value << shift) & mask)
        elif word == TEST_CONSOLE:
            sys.stdout.write(chr(value & 0xFF))
        elif word == TEST_CTRL:
            self.result = value
            uc.emu_stop()


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("elf")
    ap.add_argument("--max-insns", type=int, default=5_000_000)
    args = ap.parse_args()

    uc = Uc(UC_ARCH_RISCV, UC_MODE_RISCV32)
    uc.mem_map(ROM_BASE, ROM_SIZE)
    uc.mem_map(RAM_BASE, RAM_SIZE)
    periph = Periph()
    uc.mmio_map(PERIPH_BASE, PERIPH_SIZE, periph.read, None, periph.write, None)

    with open(args.elf, "rb") as f:
        elf = ELFFile(f)
        entry = elf.header.e_entry
        for seg in elf.iter_segments():
            if seg.header.p_type == "PT_LOAD" and seg.header.p_filesz:
                uc.mem_write(seg.header.p_paddr, seg.data())

    try:
        uc.emu_start(entry, 0xFFFF_FFFF, count=args.max_insns)
    except UcError as e:
        pc = uc.reg_read(UC_RISCV_REG_PC)
        print(f"TEST ERROR: {e} at pc=0x{pc:08x}")
        return 2

    if periph.result is None:
        pc = uc.reg_read(UC_RISCV_REG_PC)
        print(f"TEST TIMEOUT: no result after {args.max_insns} insns, pc=0x{pc:08x}")
        return 2
    if periph.result == 1:
        print("TEST PASSED")
        return 0
    print(f"TEST FAILED: check {periph.result >> 1}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
