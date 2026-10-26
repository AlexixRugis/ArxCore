set plusargs_list ""

while {$argc > 0} {
    lappend plusargs_list $1
    shift
}

do compile.do
vsim -voptargs=+acc -L work arx_core_tb {*}$plusargs_list
add wave -r /arx_core_tb/*       

vcd file arx_core_tb.vcd
vcd add -r /arx_core_tb/*

run -all
quit