#!/usr/bin/env bash
# debug_module unit tests (Questa). Usage: run_tests.sh [tb ...]

set -Eeuo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd -P)
repo_dir=$(cd "${script_dir}/../.." && pwd -P)
src="${repo_dir}/src/debug_module"
core="${repo_dir}/arx_core/src"
common="${core}/common"
work_dir="${script_dir}/tmp"

declare -A sources=(
    [packet_parser_tb]="${src}/packet_parser.sv"
    [packet_buffer_tb]="${src}/packet_buffer.sv"
    [debug_mem_copier_tb]="${src}/debug_mem_copier.sv ${src}/byte_to_word_addr.sv"
    [debug_module_tb]="${core}/include/arx_core_config_pkg.sv ${common}/mem_req_if.sv ${common}/mem_resp_if.sv
        ${src}/req_ack_to_mem_if.sv ${src}/debug_module.sv ${src}/packet_buffer.sv ${src}/packet_parser.sv
        ${src}/debug_mem_copier.sv ${src}/byte_to_word_addr.sv ${src}/reset_controller.sv"
)

tbs=("$@")
[[ ${#tbs[@]} -gt 0 ]] || tbs=(packet_parser_tb packet_buffer_tb debug_mem_copier_tb debug_module_tb)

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
