cmake_minimum_required(VERSION 3.10)

project(embench LANGUAGES C ASM)

set(CMAKE_C_COMPILER riscv64-unknown-elf-gcc)
set(CMAKE_ASM_COMPILER riscv64-unknown-elf-gcc)

add_subdirectory(
    ${CMAKE_SOURCE_DIR}/../arx_hal
    ${CMAKE_BINARY_DIR}/arx_hal
)

# Keep in sync with --gsf in tools/run_embench_fpga.py
set(EMBENCH_GSF 16)

file(GLOB BENCHMARKS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR}/src ${CMAKE_CURRENT_SOURCE_DIR}/src/*)

# One ELF per benchmark: they share symbol names
foreach(bench ${BENCHMARKS})
    file(GLOB BENCH_SOURCES ${CMAKE_CURRENT_SOURCE_DIR}/src/${bench}/*.c)

    add_executable(${bench}.elf
        ${BENCH_SOURCES}
        ${CMAKE_CURRENT_SOURCE_DIR}/support/beebsc.c
        ${CMAKE_CURRENT_SOURCE_DIR}/arx/arx_main.c
        $<TARGET_OBJECTS:arx_hal>
    )

    target_include_directories(${bench}.elf
        PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/${bench}
        PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/support
        PRIVATE ${CMAKE_SOURCE_DIR}/../arx_hal
    )

    target_compile_definitions(${bench}.elf PRIVATE
        GLOBAL_SCALE_FACTOR=${EMBENCH_GSF}
        WARMUP_HEAT=1
        BENCH_NAME="${bench}"
    )

    # gnu17: wikisort defines its own bool, a keyword in C23
    target_compile_options(${bench}.elf PRIVATE ${HAL_FLAGS} -std=gnu17)

    target_link_options(${bench}.elf PRIVATE
        -T ${HAL_LINKER_SCRIPT}
        -nostartfiles
        -Wl,-Map=${bench}.map,--gc-sections
        -march=${HAL_ARCH}
        -mabi=${HAL_ABI}
    )

    target_link_libraries(${bench}.elf PRIVATE m)
endforeach()
