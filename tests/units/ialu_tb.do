vlib work
vlog -sv -work work ../../arx_core/src/include/ialu_pkg.sv ../../arx_core/src/units/ialu.sv ./ialu_tb.sv
vsim -voptargs=+acc -L work ialu_tb
run -all
quit
