#!/usr/bin/env bash
# Сквозной тест SoC с IP Altera (Questa + altera_mf_ver).
# Использование: run_test.sh [elf]   (по умолчанию software/build_tests/c_periph.elf)

set -Eeuo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd -P)
repo=$(cd "${script_dir}/../.." && pwd -P)
work_dir="${script_dir}/tmp"
elf=$(realpath "${1:-${repo}/software/build_tests/c_periph.elf}")

mkdir -p "${work_dir}"
cd "${work_dir}"

riscv64-unknown-elf-objcopy -O binary "${elf}" firmware.bin
xxd -p -c1 firmware.bin >firmware.hex
fw_size=$(stat -c%s firmware.bin)
cp "${repo}/rom.mif" .  # init_file ROM читается из текущего каталога

rm -rf work && vlib work >/dev/null
{
    vlog -work work "${repo}"/uart/simulation/submodules/*.v "${repo}/uart/simulation/uart.v"
    vlog -sv -work work \
        "${repo}"/jtag_uart/simulation/submodules/*.sv \
        "${repo}"/jtag_uart/simulation/submodules/*.v \
        "${repo}/jtag_uart/simulation/jtag_uart.v"
    vlog -work work "${repo}/rom.v" "${repo}/ram.v"
    vlog -sv -work work -suppress 13314 -F "${repo}/arx_core/src/files.f" \
        "${repo}/src/crossbar/mem_map_pkg.sv" \
        "${repo}/src/crossbar/crossbar.sv" \
        "${repo}/src/simple_dev_port.sv" \
        "${repo}/src/mem_if_gate.sv" \
        "${repo}/src/mem_if_to_avalon.sv" \
        "${repo}/src/Timer.sv" \
        "${repo}/src/peripherals.sv" \
        "${repo}/src/SevenSegmentInd.sv" \
        "${repo}/src/ValidReadyDelay.sv" \
        "${repo}"/src/DebugModule/{ResetController,ByteToWordAddrConverter,PacketParser,PacketBuffer,DebugMemoryCopier,req_ack_to_mem_if,DebugModule}.sv \
        "${repo}/src/top.sv" \
        "${script_dir}/top_tb.sv"
} >compile.log 2>&1 || { grep -E "Error" compile.log; exit 1; }

vsim -c -L altera_mf_ver -onfinish exit top_tb \
    +FIRMWARE_PATH="${work_dir}/firmware.hex" +FW_SIZE="${fw_size}" \
    -do "run -all; quit -f" >sim.log 2>&1 || true

grep -E "^# (\[|ERROR|SOC TEST|    )|c_periph" sim.log || true
grep -q "SOC TEST PASSED" sim.log
