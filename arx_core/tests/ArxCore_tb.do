set plusargs_list ""

while {$argc > 0} {
    lappend plusargs_list $1
    shift
}

vlib work
vlog -hazards -lint -sv -work work -suppress 13314 \
../src/include/arx_core_config_pkg.sv \
../src/include/LoadStoreTypes.sv \
../src/include/BranchTypes.sv \
../src/include/IALUTypes.sv \
../src/include/InstrTypes.sv \
../src/include/PipelineTypes.sv \
../src/mem_req_if.sv \
../src/mem_resp_if.sv \
../src/mem_op_req_decoder.sv \
../src/mem_op_resp_decoder.sv \
../src/MemReqJoiner.sv \
../src/fifo.sv \
../../src/crossbar/mem_map_pkg.sv \
../../src/crossbar/crossbar.sv \
../../src/Timer.sv \
../../src/simple_dev_port.sv \
../../src/peripherals.sv \
../../src/RomPort.sv \
../../src/RamPort.sv \
../../src/RamArbiter2to1.sv \
../../src/MemoryInterconnect.sv \
../../src/ArxToAvalon.sv \
../src/redir_epoch_unit.sv \
../src/ExecStage.sv \
../src/IALU.sv \
../src/IMUL.sv \
../src/IDIV.sv \
../src/IMDU.sv \
../src/InsnDecoder.sv \
../src/InsnDecodeStage.sv \
../src/InsnFetch.sv \
../src/LoadStoreUnit.sv \
../src/MemReqSplitter.sv \
../src/MemStage.sv \
../src/RegisterFile.sv \
../src/WriteBackStage.sv \
../src/ArxCore.sv \
./ArxCore_tb.sv
vsim -voptargs=+acc -L work ArxCore_tb {*}$plusargs_list
add wave -r /ArxCore_tb/*       

vcd file ArxCore_tb.vcd
vcd add -r /ArxCore_tb/*

run -all
quit