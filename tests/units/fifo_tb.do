vlib work
vlog -sv -work work ../../arx_core/src/common/fifo_ptr_ctrl.sv ../../arx_core/src/common/fifo.sv ./fifo_tb.sv
vsim -voptargs=+acc -L work fifo_tb
add wave -r /fifo_tb/*

vcd file fifo_tb.vcd
vcd add -r /fifo_tb/*

run -all
quit
