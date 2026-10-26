#!/usr/bin/env bash
# Core regression: builds software/tests and runs each test on the reference
# ISA model (tools/refsim.py) and on RTL (arx_core_tb in Questa).
#
# Usage: run_regression.sh [--no-ref] [--compare] [--timeout <cycles>] [test ...]
#   test      - test name without .elf (default: all)
#   --no-ref  - skip the reference model
#   --compare - write the RTL commit trace for every test and compare it with
#               the reference; without it only failed tests are rerun with the trace

set -Eeuo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd -P)
repo_dir=$(cd "${script_dir}/../.." && pwd -P)
tests_src="${repo_dir}/software/tests"
build_dir="${repo_dir}/software/build_tests"
out_dir="${script_dir}/tmp/regress"
refsim_py="${repo_dir}/tools/.venv/bin/python"
refsim="${repo_dir}/tools/refsim.py"

run_ref=1
compare=0
timeout_cycles=200000
selected=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --no-ref) run_ref=0 ;;
        --compare) compare=1 ;;
        --timeout) timeout_cycles=$2; shift ;;
        -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
        *) selected+=("$1") ;;
    esac
    shift
done

if [[ ${run_ref} -eq 1 && ! -x "${refsim_py}" ]]; then
    echo "Reference model is not installed, skipping (see tools/refsim.py)." >&2
    run_ref=0
    compare=0
fi

mkdir -p "${out_dir}"

echo "== Build tests"
cmake -S "${tests_src}" -B "${build_dir}" >"${out_dir}/cmake.log"
cmake --build "${build_dir}" -j"$(nproc)" >>"${out_dir}/cmake.log" 2>&1 \
    || { cat "${out_dir}/cmake.log"; exit 1; }

if [[ ${#selected[@]} -eq 0 ]]; then
    for elf in "${build_dir}"/*.elf; do
        selected+=("$(basename "${elf}" .elf)")
    done
fi

echo "== Compile RTL"
cd "${script_dir}"
vsim -c -do "do compile.do; quit -f" >"${out_dir}/compile.log" 2>&1
vopt -work work arx_core_tb -o arx_core_tb_opt >>"${out_dir}/compile.log" 2>&1
if ! grep -q "Errors: 0" "${out_dir}/compile.log" || grep -q "^\*\* Error" "${out_dir}/compile.log"; then
    grep -E "Error" "${out_dir}/compile.log"
    exit 1
fi

# Run RTL: run_rtl <name> [extra plusargs]
run_rtl() {
    local name=$1; shift
    vsim -c -onfinish exit arx_core_tb_opt \
        +FIRMWARE_PATH="${out_dir}/${name}.hex" +TIMEOUT_CYCLES="${timeout_cycles}" +NOTRACE "$@" \
        -do "run -all; quit -f" >"${out_dir}/${name}.rtl.log" 2>&1 || true
}

# Compare the RTL commit trace with the reference: MATCH / MISMATCH
compare_trace() {
    local name=$1
    if "${refsim_py}" "${refsim}" --compare "${out_dir}/${name}.trace" "${build_dir}/${name}.elf" \
        >"${out_dir}/${name}.cmp.log" 2>&1; then
        echo MATCH
    elif grep -q "TRACE MISMATCH" "${out_dir}/${name}.cmp.log"; then
        echo MISMATCH
    else
        echo ERROR
    fi
}

# Verdict from a log: PASS / FAIL / TIMEOUT / ERROR
verdict() {
    if grep -q "TEST PASSED" "$1"; then echo PASS
    elif grep -q "TEST FAILED" "$1"; then echo "FAIL($(grep -o 'check [0-9]*' "$1" | head -1))"
    elif grep -q "TEST TIMEOUT" "$1"; then echo TIMEOUT
    else echo ERROR
    fi
}

echo "== Run"
printf "%-14s %-16s %-16s %-8s %s\n" "test" "ref" "rtl" "cycles" "trace"
failed=0
mismatched=()
for name in "${selected[@]}"; do
    elf="${build_dir}/${name}.elf"
    [[ -f "${elf}" ]] || { echo "No test ${name}" >&2; failed=1; continue; }

    ref="-"
    if [[ ${run_ref} -eq 1 ]]; then
        "${refsim_py}" "${refsim}" "${elf}" >"${out_dir}/${name}.ref.log" 2>&1 || true
        ref=$(verdict "${out_dir}/${name}.ref.log")
    fi

    riscv64-unknown-elf-objcopy -O binary "${elf}" "${out_dir}/${name}.bin"
    xxd -p -c4 "${out_dir}/${name}.bin" \
        | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/' >"${out_dir}/${name}.hex"

    trace="-"
    rm -f "${out_dir}/${name}.trace"
    if [[ ${compare} -eq 1 ]]; then
        run_rtl "${name}" +COMMIT_TRACE="${out_dir}/${name}.trace"
    else
        run_rtl "${name}"
    fi
    rtl=$(verdict "${out_dir}/${name}.rtl.log")

    # finish time in cycles (10 ns period, includes reset)
    cycles=$(grep -oE "Time: [0-9]+ ns" "${out_dir}/${name}.rtl.log" | tail -1 | grep -oE "[0-9]+" || true)
    [[ -n "${cycles}" ]] && cycles=$((cycles / 10)) || cycles="-"

    # failed test: rerun with the commit trace to find the first wrong commit
    if [[ ${compare} -eq 0 && ${run_ref} -eq 1 && "${rtl}" != PASS ]]; then
        cp "${out_dir}/${name}.rtl.log" "${out_dir}/${name}.rtl.first.log"
        run_rtl "${name}" +COMMIT_TRACE="${out_dir}/${name}.trace"
    fi
    if [[ -f "${out_dir}/${name}.trace" && ${run_ref} -eq 1 && ( ${compare} -eq 1 || "${rtl}" != PASS ) ]]; then
        trace=$(compare_trace "${name}")
        [[ "${trace}" == MATCH ]] || mismatched+=("${name}")
    fi

    printf "%-14s %-16s %-16s %-8s %s\n" "${name}" "${ref}" "${rtl}" "${cycles}" "${trace}"
    [[ "${rtl}" == PASS && ( ${run_ref} -eq 0 || "${ref}" == PASS ) && "${trace}" != MISMATCH \
        && "${trace}" != ERROR ]] || failed=1
done

for name in "${mismatched[@]}"; do
    echo "== ${name}: ${out_dir}/${name}.cmp.log"
    cat "${out_dir}/${name}.cmp.log"
done

echo "Logs: ${out_dir}"
if [[ ${failed} -ne 0 ]]; then
    echo "== REGRESSION FAILED"
    exit 1
fi
echo "== REGRESSION PASSED"
