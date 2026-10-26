#!/usr/bin/env bash
# Юнит-тесты DebugModule (Questa). Использование: run_tests.sh [tb ...]

set -Eeuo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd -P)
repo_dir=$(cd "${script_dir}/../.." && pwd -P)
src="${repo_dir}/src/DebugModule"
core="${repo_dir}/arx_core/src"
work_dir="${script_dir}/tmp"

declare -A sources=(
    [PacketParser_tb]="${src}/PacketParser.sv"
    [PacketBuffer_tb]="${src}/PacketBuffer.sv"
    [DebugMemoryCopier_tb]="${src}/DebugMemoryCopier.sv ${src}/ByteToWordAddrConverter.sv"
    [DebugModule_tb]="${core}/include/arx_core_config_pkg.sv ${core}/mem_req_if.sv ${core}/mem_resp_if.sv
        ${src}/req_ack_to_mem_if.sv ${src}/DebugModule.sv ${src}/PacketBuffer.sv ${src}/PacketParser.sv
        ${src}/DebugMemoryCopier.sv ${src}/ByteToWordAddrConverter.sv ${src}/ResetController.sv"
)

tbs=("$@")
[[ ${#tbs[@]} -gt 0 ]] || tbs=(PacketParser_tb PacketBuffer_tb DebugMemoryCopier_tb DebugModule_tb)

mkdir -p "${work_dir}"
cd "${work_dir}"

failed=0
for tb in "${tbs[@]}"; do
    rm -rf work && vlib work >/dev/null
    # shellcheck disable=SC2086
    if ! vlog -sv ${sources[${tb}]} "${script_dir}/${tb}.sv" >"${tb}.log" 2>&1; then
        echo "${tb}: COMPILE ERROR (${work_dir}/${tb}.log)"; failed=1; continue
    fi
    vsim -c "${tb}" -do "run -all; quit -f" >>"${tb}.log" 2>&1 || true
    if grep -q "ALL TESTS PASSED" "${tb}.log"; then
        echo "${tb}: PASS"
    else
        echo "${tb}: FAIL (${work_dir}/${tb}.log)"; failed=1
    fi
done

exit ${failed}
