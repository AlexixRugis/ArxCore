vlib work
vlog -lint -sv -work work -suppress 13314 \
-F ../../arx_core/src/files.f \
../../src/bus/mem_map_pkg.sv \
../../src/bus/crossbar.sv \
../../src/bus/simple_dev_port.sv \
../../src/periph/timer.sv \
../../src/periph/perf_counters.sv \
../../src/periph/peripherals.sv \
./arx_core_tb.sv
