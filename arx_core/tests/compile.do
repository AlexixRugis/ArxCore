# Компиляция ядра и окружения ArxCore_tb в библиотеку work
vlib work
vlog -lint -sv -work work -suppress 13314 \
-F ../src/files.f \
../../src/crossbar/mem_map_pkg.sv \
../../src/crossbar/crossbar.sv \
../../src/Timer.sv \
../../src/simple_dev_port.sv \
../../src/peripherals.sv \
./ArxCore_tb.sv
