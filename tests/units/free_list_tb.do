vlib work
vlog -sv -work work ../../arx_core/src/include/arx_core_config_pkg.sv ../../arx_core/src/units/free_list.sv ./free_list_tb.sv
vsim -voptargs=+acc -L work free_list_tb

run -all
quit
