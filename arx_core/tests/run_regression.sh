#!/usr/bin/env bash
# Регрессия ядра: собирает software/tests, прогоняет каждый тест на эталонной
# модели ISA (tools/refsim.py) и на RTL (arx_core_tb в Questa).
#
# Использование: run_regression.sh [--no-ref] [--timeout <cycles>] [test ...]
#   test     - имя теста без .elf (по умолчанию все)
#   --no-ref - не запускать эталонную модель

set -Eeuo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd -P)
repo_dir=$(cd "${script_dir}/../.." && pwd -P)
tests_src="${repo_dir}/software/tests"
build_dir="${repo_dir}/software/build_tests"
out_dir="${script_dir}/tmp/regress"
refsim_py="${repo_dir}/tools/.venv/bin/python"
refsim="${repo_dir}/tools/refsim.py"

run_ref=1
timeout_cycles=200000
selected=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --no-ref) run_ref=0 ;;
        --timeout) timeout_cycles=$2; shift ;;
        -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
        *) selected+=("$1") ;;
    esac
    shift
done

if [[ ${run_ref} -eq 1 && ! -x "${refsim_py}" ]]; then
    echo "Эталонная модель не установлена, пропускаю (см. tools/refsim.py)." >&2
    run_ref=0
fi

mkdir -p "${out_dir}"

echo "== Сборка тестов"
cmake -S "${tests_src}" -B "${build_dir}" >"${out_dir}/cmake.log"
cmake --build "${build_dir}" -j"$(nproc)" >>"${out_dir}/cmake.log" 2>&1 \
    || { cat "${out_dir}/cmake.log"; exit 1; }

if [[ ${#selected[@]} -eq 0 ]]; then
    for elf in "${build_dir}"/*.elf; do
        selected+=("$(basename "${elf}" .elf)")
    done
fi

echo "== Компиляция RTL"
cd "${script_dir}"
vsim -c -do "do compile.do; quit -f" >"${out_dir}/compile.log" 2>&1
vopt -work work arx_core_tb -o arx_core_tb_opt >>"${out_dir}/compile.log" 2>&1
if ! grep -q "Errors: 0" "${out_dir}/compile.log" || grep -q "^\*\* Error" "${out_dir}/compile.log"; then
    grep -E "Error" "${out_dir}/compile.log"
    exit 1
fi

# Результат по логу: PASS / FAIL / TIMEOUT / ERROR
verdict() {
    if grep -q "TEST PASSED" "$1"; then echo PASS
    elif grep -q "TEST FAILED" "$1"; then echo "FAIL($(grep -o 'check [0-9]*' "$1" | head -1))"
    elif grep -q "TEST TIMEOUT" "$1"; then echo TIMEOUT
    else echo ERROR
    fi
}

echo "== Прогон"
printf "%-14s %-16s %-16s %s\n" "test" "ref" "rtl" "cycles"
failed=0
for name in "${selected[@]}"; do
    elf="${build_dir}/${name}.elf"
    [[ -f "${elf}" ]] || { echo "Нет теста ${name}" >&2; failed=1; continue; }

    ref="-"
    if [[ ${run_ref} -eq 1 ]]; then
        "${refsim_py}" "${refsim}" "${elf}" >"${out_dir}/${name}.ref.log" 2>&1 || true
        ref=$(verdict "${out_dir}/${name}.ref.log")
    fi

    riscv64-unknown-elf-objcopy -O binary "${elf}" "${out_dir}/${name}.bin"
    xxd -p -c4 "${out_dir}/${name}.bin" \
        | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/' >"${out_dir}/${name}.hex"

    vsim -c -onfinish exit arx_core_tb_opt \
        +FIRMWARE_PATH="${out_dir}/${name}.hex" +TIMEOUT_CYCLES="${timeout_cycles}" +NOTRACE \
        -do "run -all; quit -f" >"${out_dir}/${name}.rtl.log" 2>&1 || true
    rtl=$(verdict "${out_dir}/${name}.rtl.log")

    # время завершения в тактах (период 10 нс, сброс 10 тактов)
    cycles=$(grep -oE "Time: [0-9]+ ns" "${out_dir}/${name}.rtl.log" | tail -1 | grep -oE "[0-9]+" || true)
    [[ -n "${cycles}" ]] && cycles=$((cycles / 10)) || cycles="-"

    printf "%-14s %-16s %-16s %s\n" "${name}" "${ref}" "${rtl}" "${cycles}"
    [[ "${rtl}" == PASS && ( ${run_ref} -eq 0 || "${ref}" == PASS ) ]] || failed=1
done

echo "Логи: ${out_dir}"
if [[ ${failed} -ne 0 ]]; then
    echo "== REGRESSION FAILED"
    exit 1
fi
echo "== REGRESSION PASSED"
