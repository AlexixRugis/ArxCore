# Компиляция ядра и окружения arx_core_tb в библиотеку work
vlib work
vlog -lint -sv -work work -suppress 13314 \
-F ../src/files.f \
../../src/crossbar/mem_map_pkg.sv \
../../src/crossbar/crossbar.sv \
../../src/timer.sv \
../../src/simple_dev_port.sv \
../../src/peripherals.sv \
./arx_core_tb.sv
