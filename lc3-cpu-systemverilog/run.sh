#!/bin/sh
# Build and run both LC-3 test programs with Icarus Verilog.
set -e
iverilog -g2012 -o lc3_sim rtl/regfile.sv rtl/alu.sv rtl/memory.sv rtl/lc3_cpu.sv tb/tb_lc3.sv
vvp lc3_sim +PROG=sw/prog1.hex +TEST=1
vvp lc3_sim +PROG=sw/prog2.hex +TEST=2
