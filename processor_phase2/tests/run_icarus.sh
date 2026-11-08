#!/bin/bash
# Local functional regression with Icarus Verilog (behavioral DW stand-ins).
# From the processor_phase2 directory:   bash tests/run_icarus.sh
set -eu
cd "$(dirname "$0")/.."
iverilog -g2005 -I . -I include -o /tmp/cpu_tb.vvp tests/modelsim/dw_sim_models.v design/*.v tb/tb_cardinal_cpu.v
vvp -n /tmp/cpu_tb.vvp +EXPECTED=expected_dmem.dump | grep -E "program completed|TEST|MISMATCH"
iverilog -g2005 -I . -I include -o /tmp/cpu_rg.vvp tests/modelsim/dw_sim_models.v design/*.v tests/tb_regress.v
vvp -n /tmp/cpu_rg.vvp | grep -E "^(PASS|FAIL|  MISMATCH|MONITOR|REGRESSION|WARNING)"
rm -f /tmp/cpu_tb.vvp /tmp/cpu_rg.vvp dmem.dump
