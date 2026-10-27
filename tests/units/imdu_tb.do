vlib work
vlog -sv -work work ../../arx_core/src/include/ialu_pkg.sv ../../arx_core/src/units/imul.sv ../../arx_core/src/units/idiv.sv ../../arx_core/src/common/eb_join.sv ../../arx_core/src/common/eb_demux.sv ../../arx_core/src/common/eb_merge.sv ../../arx_core/src/units/imdu.sv ./imdu_tb.sv
vsim -voptargs=+acc -L work imdu_tb
add wave -r /imdu_tb/*       

vcd file imdu_tb.vcd
vcd add -r /imdu_tb/*

run -all
quit