cmake_minimum_required(VERSION 3.10)

set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
set(CMAKE_C_COMPILER riscv64-unknown-elf-gcc)
set(CMAKE_ASM_COMPILER riscv64-unknown-elf-gcc)

project(arx_tests LANGUAGES C ASM)

set(ARCH_FLAGS -march=rv32im -mabi=ilp32)
set(LINKER_SCRIPT ${CMAKE_CURRENT_SOURCE_DIR}/../arx_hal/linker.ld)

add_library(test_rt OBJECT
    common/crt.S
    common/lib.c
)

set(TEST_COMPILE_OPTIONS
    ${ARCH_FLAGS}
    -O2
    -ffreestanding
    -fno-builtin
    -Wall
    -Wextra
)

target_compile_options(test_rt PRIVATE ${TEST_COMPILE_OPTIONS})
target_include_directories(test_rt PRIVATE common)

file(GLOB ASM_TESTS ${CMAKE_CURRENT_SOURCE_DIR}/asm/*.S)
file(GLOB C_TESTS ${CMAKE_CURRENT_SOURCE_DIR}/c/*.c)

foreach(src ${ASM_TESTS} ${C_TESTS})
    get_filename_component(name ${src} NAME_WE)
    set(target ${name}.elf)

    add_executable(${target} ${src} $<TARGET_OBJECTS:test_rt>)
    target_compile_options(${target} PRIVATE ${TEST_COMPILE_OPTIONS})
    target_include_directories(${target} PRIVATE common ${CMAKE_CURRENT_SOURCE_DIR}/../arx_hal)

    target_link_options(${target} PRIVATE
        ${ARCH_FLAGS}
        -T ${LINKER_SCRIPT}
        -nostdlib
        -nostartfiles
        -Wl,-Map=${name}.map
    )
    set_target_properties(${target} PROPERTIES LINK_DEPENDS ${LINKER_SCRIPT})
    target_link_libraries(${target} gcc)
endforeach()
