#!/bin/bash
# Local functional regression with ModelSim (behavioral DW stand-ins).
# From the processor_phase2 directory:   bash tests/modelsim/run_modelsim.sh
set -eu
cd "$(dirname "$0")/../.."
WORK=tests/modelsim/work
rm -rf "$WORK"
vlib "$WORK" > /dev/null
vlog -work "$WORK" -quiet +incdir+. +incdir+include \
    tests/modelsim/dw_sim_models.v design/*.v tb/tb_cardinal_cpu.v tests/tb_regress.v
vsim -c -lib "$WORK" tb_cardinal_cpu +EXPECTED=expected_dmem.dump -do "run -all; quit -f" \
    | grep -E "program completed|TEST|MISMATCH"
vsim -c -lib "$WORK" tb_regress -do "run -all; quit -f" \
    | grep -E "^# (PASS|FAIL|  MISMATCH|MONITOR|REGRESSION|WARNING)"
rm -rf "$WORK" transcript dmem.dump
