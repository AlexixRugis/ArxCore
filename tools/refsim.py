#!/usr/bin/env python3
"""Reference ISA model for ArxCore tests (Unicorn, RV32).

Runs the same ELF as arx_core_tb with the same memory map and the same exit
protocol (TEST_CTRL write). Exit code: 0 - PASS, 1 - FAIL, 2 - timeout or
exception, 3 - commit trace mismatch (--compare).

Commit trace: one line per executed instruction, "<pc> <rd>|- <value>|- <n>".
--trace writes it; --compare checks it against an RTL trace written by
arx_core_tb +COMMIT_TRACE=<file> and reports the first difference. Timer reads
take the value from the RTL trace, so programs that read the timer still match.

Dependencies:
    python3 -m venv tools/.venv
    tools/.venv/bin/pip install unicorn pyelftools
"""
import argparse
import bisect
import subprocess
import sys

from elftools.elf.elffile import ELFFile
from unicorn import Uc, UcError, UC_ARCH_RISCV, UC_MODE_RISCV32, UC_HOOK_CODE
from unicorn.riscv_const import UC_RISCV_REG_PC, UC_RISCV_REG_X0

ROM_BASE, ROM_SIZE = 0x0000_0000, 256 * 1024
RAM_BASE, RAM_SIZE = 0x2000_0000, 128 * 1024
PERIPH_BASE, PERIPH_SIZE = 0x4000_0000, 0x1000

PERIPH_OUT = 0x00
PERIPH_TIMER = 0x04
TEST_CTRL = 0xF0
TEST_CONSOLE = 0xF4
PERF_CTRL = 0x100
NUM_PERF_CNT = 10  # cycles, issue, stall_raw, stall_ex, stall_frontend, instret, redirect, ...
PERF_CYCLES, PERF_ISSUE, PERF_INSTRET, PERF_REDIRECT = 0, 1, 5, 6

# Opcodes that write rd: LUI, AUIPC, JAL, JALR, OP, OP-IMM, LOAD
RD_OPCODES = {0x37, 0x17, 0x6F, 0x67, 0x33, 0x13, 0x03}
# Commits the RTL trace may miss at the end: the testbench stops when the
# TEST_CTRL store reaches the bus, before it and older ones leave WB
TAIL_SLACK = 4
CONTEXT = 5


class Periph:
    def __init__(self, tracer=None):
        self.out = 0
        self.timer = 0
        self.result = None
        self.tracer = tracer
        # ideal pipeline model of the counters: one cycle per instruction
        self.perf_en = True
        self.perf = [0] * NUM_PERF_CNT
        self.prev_pc = None

    def hook(self, uc, address, size, user_data):
        if not self.perf_en:
            self.prev_pc = None
            return
        if self.prev_pc is not None and address != self.prev_pc + 4:
            self.perf[PERF_REDIRECT] += 1
        for i in (PERF_CYCLES, PERF_ISSUE, PERF_INSTRET):
            self.perf[i] += 1
        self.prev_pc = address

    def read(self, uc, offset, size, data):
        word = offset & ~3
        if word == PERIPH_OUT:
            value = self.out
        elif word == PERIPH_TIMER or PERF_CTRL < word <= PERF_CTRL + 4 * NUM_PERF_CNT:
            # time-dependent values: in --compare mode take what the RTL read
            value = self.tracer.rtl_value() if self.tracer else None
            if value is None and word == PERIPH_TIMER:
                self.timer += 1  # monotonic counter instead of real time
                value = self.timer
            elif value is None:
                value = self.perf[(word - PERF_CTRL) // 4 - 1]
        elif word == PERF_CTRL:
            value = int(self.perf_en)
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
        elif word == PERF_CTRL:
            self.perf_en = bool(value & 1)
            if value & 2:
                self.perf = [0] * NUM_PERF_CNT
        elif word == TEST_CONSOLE:
            sys.stdout.write(chr(value & 0xFF))
        elif word == TEST_CTRL:
            self.result = value
            uc.emu_stop()


def parse_line(line):
    f = line.split()
    rd = None if f[1] == "-" else int(f[1][1:])
    value = None if f[2] == "-" else int(f[2], 16)
    return int(f[0], 16), rd, value, f[3] if len(f) > 3 else "-"


def fmt(pc, rd, value):
    if rd is None:
        return f"{pc:08x} -"
    return f"{pc:08x} x{rd}={value:08x}"


class Tracer:
    """Builds the commit trace from a code hook; optionally compares it."""

    def __init__(self, uc, elf_path, rtl_path=None, out_path=None):
        self.uc = uc
        self.elf_path = elf_path
        self.rtl = None
        if rtl_path:
            with open(rtl_path) as f:
                self.rtl = [parse_line(l) for l in f if l.strip()]
        self.out = open(out_path, "w") if out_path else None
        self.n = 0
        self.pending = None
        self.mismatch = None
        self.history = []

    def rtl_value(self):
        # value the RTL loaded for the current instruction
        if self.rtl and self.n - 1 < len(self.rtl):
            return self.rtl[self.n - 1][2]
        return None

    def hook(self, uc, address, size, user_data):
        self.retire()
        insn = int.from_bytes(uc.mem_read(address, 4), "little")
        self.pending = (address, insn)
        self.n += 1

    def retire(self):
        if self.pending is None:
            return
        pc, insn = self.pending
        self.pending = None
        rd = (insn >> 7) & 0x1F
        if (insn & 0x7F) in RD_OPCODES and rd != 0:
            entry = (pc, rd, self.uc.reg_read(UC_RISCV_REG_X0 + rd))
        else:
            entry = (pc, None, None)
        i = self.n - 1
        if self.out:
            self.out.write(f"{entry[0]:08x} {'-' if entry[1] is None else f'x{entry[1]}'} "
                           f"{'-' if entry[2] is None else f'{entry[2]:08x}'} {i}\n")
        if self.rtl is None or self.mismatch or i >= len(self.rtl):
            return
        if self.rtl[i][:3] != entry:
            self.mismatch = (i, entry, self.rtl[i], insn)
            self.uc.emu_stop()
        else:
            self.history = (self.history + [(i, entry, self.rtl[i][3])])[-CONTEXT:]

    def finish(self):
        self.retire()
        if self.out:
            self.out.close()
        if self.rtl is None:
            return True
        if self.mismatch:
            self.report()
            return False
        if len(self.rtl) < self.n - TAIL_SLACK:
            print(f"TRACE MISMATCH: RTL trace ends after {len(self.rtl)} commits, "
                  f"reference has {self.n}")
            return False
        if len(self.rtl) > self.n:
            print(f"TRACE MISMATCH: RTL trace has {len(self.rtl)} commits, "
                  f"reference has {self.n}")
            return False
        print(f"TRACE MATCH: {len(self.rtl)} commits")
        return True

    def report(self):
        i, ref, rtl, insn = self.mismatch
        syms = self.symbols()
        print(f"TRACE MISMATCH at commit {i}")
        for j, e, cycle in self.history:
            print(f"  {j:8d}  {fmt(*e):24s} cycle {cycle:>8s}  {self.where(e[0], syms)}")
        print(f"  {i:8d}  ref {fmt(*ref)}  {self.where(ref[0], syms)}")
        print(f"            rtl {fmt(*rtl[:3])}  cycle {rtl[3]}")
        print(f"  insn {insn:08x}: {self.disasm(ref[0])}")

    def symbols(self):
        with open(self.elf_path, "rb") as f:
            symtab = ELFFile(f).get_section_by_name(".symtab")
            syms = sorted((s["st_value"], s.name) for s in symtab.iter_symbols()
                          if s.name and s["st_info"]["type"] in ("STT_FUNC", "STT_NOTYPE"))
        return syms

    @staticmethod
    def where(pc, syms):
        k = bisect.bisect_right([a for a, _ in syms], pc) - 1
        return f"<{syms[k][1]}+0x{pc - syms[k][0]:x}>" if k >= 0 else ""

    def disasm(self, pc):
        try:
            out = subprocess.run(["riscv64-unknown-elf-objdump", "-d", "-M", "no-aliases",
                                  f"--start-address={pc}", f"--stop-address={pc + 4}",
                                  self.elf_path], capture_output=True, text=True).stdout
            lines = [l for l in out.splitlines() if l.strip().startswith(f"{pc:x}:")]
            return lines[0].split("\t", 2)[-1].replace("\t", " ") if lines else "?"
        except OSError:
            return "?"


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("elf")
    ap.add_argument("--max-insns", type=int, default=5_000_000)
    ap.add_argument("--trace", metavar="FILE", help="write the reference commit trace")
    ap.add_argument("--compare", metavar="FILE", help="compare with an RTL commit trace")
    args = ap.parse_args()

    uc = Uc(UC_ARCH_RISCV, UC_MODE_RISCV32)
    uc.mem_map(ROM_BASE, ROM_SIZE)
    uc.mem_map(RAM_BASE, RAM_SIZE)
    tracer = None
    if args.trace or args.compare:
        tracer = Tracer(uc, args.elf, args.compare, args.trace)
        uc.hook_add(UC_HOOK_CODE, tracer.hook)
    periph = Periph(tracer)
    uc.hook_add(UC_HOOK_CODE, periph.hook)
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

    if tracer and not tracer.finish():
        return 3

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
