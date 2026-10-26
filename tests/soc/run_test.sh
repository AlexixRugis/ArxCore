#!/usr/bin/env bash
# End-to-end SoC test with Altera IP (Questa + altera_mf_ver).
# Usage: run_test.sh [elf]   (default: software/build_tests/c_periph.elf)

set -Eeuo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd -P)
repo=$(cd "${script_dir}/../.." && pwd -P)
ip="${repo}/ip"
work_dir="${script_dir}/tmp"
elf=$(realpath "${1:-${repo}/software/build_tests/c_periph.elf}")

mkdir -p "${work_dir}"
cd "${work_dir}"

riscv64-unknown-elf-objcopy -O binary "${elf}" firmware.bin
xxd -p -c1 firmware.bin >firmware.hex
fw_size=$(stat -c%s firmware.bin)
cp "${ip}/rom.mif" .  # ROM init_file is read from the current directory

rm -rf work && vlib work >/dev/null
{
    vlog -work work "${ip}"/uart/simulation/submodules/*.v "${ip}/uart/simulation/uart.v"
    vlog -sv -work work \
        "${ip}"/jtag_uart/simulation/submodules/*.sv \
        "${ip}"/jtag_uart/simulation/submodules/*.v \
        "${ip}/jtag_uart/simulation/jtag_uart.v"
    vlog -work work "${ip}/rom.v" "${ip}/ram.v"
    vlog -sv -work work -suppress 13314 -F "${repo}/arx_core/src/files.f" -F "${repo}/src/files.f" \
        "${script_dir}/top_tb.sv"
} >compile.log 2>&1 || { grep -E "Error" compile.log; exit 1; }

vsim -c -L altera_mf_ver -onfinish exit top_tb \
    +FIRMWARE_PATH="${work_dir}/firmware.hex" +FW_SIZE="${fw_size}" \
    -do "run -all; quit -f" >sim.log 2>&1 || true

grep -E "^# (\[|ERROR|SOC TEST|    )|c_periph" sim.log || true
grep -q "SOC TEST PASSED" sim.log
