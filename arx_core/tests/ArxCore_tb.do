set plusargs_list ""

while {$argc > 0} {
    lappend plusargs_list $1
    shift
}

vlib work
vlog -lint -sv -work work -suppress 13314 \
-F ../src/files.f \
../../src/crossbar/mem_map_pkg.sv \
../../src/crossbar/crossbar.sv \
../../src/Timer.sv \
../../src/simple_dev_port.sv \
../../src/peripherals.sv \
./ArxCore_tb.sv
vsim -voptargs=+acc -L work ArxCore_tb {*}$plusargs_list
add wave -r /ArxCore_tb/*       

vcd file ArxCore_tb.vcd
vcd add -r /ArxCore_tb/*

run -all
quit