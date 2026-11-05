#!/usr/bin/env bash
# Simulates the submitted RTL with Icarus Verilog and compares it to the C++ model.
# Run from the cpp_model folder: bash rtl_check/run.sh
set -euo pipefail

RTL_DIR="${RTL_DIR:-../listings}"

make -s run > /dev/null
cp data/init.mem init.mem
trap 'rm -f init.mem' EXIT

iverilog -g2012 -o build/rtl_sim rtl_check/tb_trace.sv "$RTL_DIR/moving_avg.sv" "$RTL_DIR/mem.sv"
vvp build/rtl_sim
python3 rtl_check/compare.py
