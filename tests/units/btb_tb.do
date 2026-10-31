vlib work
vlog -sv -work work ../../arx_core/src/include/arx_core_config_pkg.sv ../../arx_core/src/units/btb.sv ./btb_tb.sv
vsim -voptargs=+acc -L work btb_tb

run -all
quit
