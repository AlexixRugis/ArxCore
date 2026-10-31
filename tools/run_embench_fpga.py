#!/usr/bin/env python3
"""Run Embench on the FPGA and print the score (1.0 = reference Cortex-M4 per MHz).

Counters come from the debug UART, so no JTAG terminal is needed.
"""
import argparse
import contextlib
import io
import json
import math
import struct
import subprocess
import sys
import time
from pathlib import Path

sys.dont_write_bytecode = True

from uart_debug import UARTDebugger, read_perf

REPO = Path(__file__).resolve().parent.parent
OUT_ADDR = 0x40000000
DONE_MAGIC = 0xE0B00000  # software/embench/arx/arx_main.c


def read_out(debugger):
    return struct.unpack("<I", debugger.read_data(OUT_ADDR, 4))[0]


def run_benchmark(args, elf):
    """Returns (verified, counters) or None on timeout"""
    debugger = UARTDebugger(args.port, args.baudrate)
    debugger.connect()
    debugger.write_data(OUT_ADDR, bytes(4))
    debugger.disconnect()

    subprocess.run([REPO / "tools/run_elf_fpga.sh", elf], check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    debugger = UARTDebugger(args.port, args.baudrate)
    debugger.connect()
    try:
        deadline = time.monotonic() + args.timeout
        while time.monotonic() < deadline:
            out = read_out(debugger)
            if out & ~1 == DONE_MAGIC:
                return bool(out & 1), read_perf(debugger)
            time.sleep(0.2)
        return None
    finally:
        debugger.disconnect()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*", help="benchmarks to run (default: all)")
    parser.add_argument("--port", default="/dev/ttyUSB0")
    parser.add_argument("--baudrate", type=int, default=115200)
    parser.add_argument("--build-dir", type=Path, default=REPO / "software/build_embench")
    parser.add_argument("--gsf", type=int, default=16, help="GLOBAL_SCALE_FACTOR of the build")
    parser.add_argument("--timeout", type=float, default=120, help="seconds per benchmark")
    args = parser.parse_args()

    baseline = json.loads((REPO / "software/embench/speed.json").read_text())
    names = args.names or sorted(baseline)

    print(f"{'benchmark':16s} {'result':7s} {'cycles':>12s} {'CPI':>6s} "
          f"{'raw%':>6s} {'redir/ki':>9s} {'score':>6s}")
    scores = []
    failed = False
    for name in names:
        with contextlib.redirect_stdout(io.StringIO()):  # debugger connect messages
            result = run_benchmark(args, args.build_dir / f"{name}.elf")
        if result is None:
            print(f"{name:16s} TIMEOUT")
            failed = True
            continue
        verified, perf = result
        failed |= not verified
        cycles = perf["cycles"]
        instret = perf["instret"]
        # baseline is in ms, so ms at 1 MHz is cycles / 1000
        score = baseline[name] * args.gsf * 1000 / cycles
        if verified:
            scores.append(score)
        print(f"{name:16s} {'OK' if verified else 'FAIL':7s} {cycles:12d} "
              f"{cycles / instret:6.3f} {100 * perf['stall_raw'] / cycles:6.1f} "
              f"{1000 * perf['redirect'] / instret:9.2f} {score:6.3f}")

    if scores:
        geomean = math.exp(sum(math.log(s) for s in scores) / len(scores))
        print(f"\nEmbench speed/MHz (geometric mean of {len(scores)}): {geomean:.3f}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
