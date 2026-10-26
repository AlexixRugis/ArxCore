vlib work
vlog -sv -work work ../src/include/ialu_pkg.sv ../src/ialu.sv ./ialu_tb.sv
vsim -voptargs=+acc -L work ialu_tb
run -all
quit
