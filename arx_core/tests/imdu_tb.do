vlib work
vlog -sv -work work ../src/include/ialu_pkg.sv ../src/imul.sv ../src/idiv.sv ../src/imdu.sv ./imdu_tb.sv
vsim -voptargs=+acc -L work imdu_tb
add wave -r /imdu_tb/*       

vcd file imdu_tb.vcd
vcd add -r /imdu_tb/*

run -all
quit