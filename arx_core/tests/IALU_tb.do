vlib work
vlog -sv -work work ../src/include/IALUTypes.sv ../src/IALU.sv ./IALU_tb.sv
vsim -voptargs=+acc -L work IALU_tb
run -all
quit
