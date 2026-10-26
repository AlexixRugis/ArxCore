set plusargs_list ""

while {$argc > 0} {
    lappend plusargs_list $1
    shift
}

do compile.do
vsim -voptargs=+acc -L work ArxCore_tb {*}$plusargs_list
add wave -r /ArxCore_tb/*       

vcd file ArxCore_tb.vcd
vcd add -r /ArxCore_tb/*

run -all
quit