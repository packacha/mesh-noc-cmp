#!/bin/bash
# Local check of the R2 program sets with ModelSim (behavioral DW models).
#   bash tests/run_r2_modelsim.sh <dw_sim_models.v> [work dir]
# The official run on vlab is tests/run_r2.sh (NC-Sim, make test).
set -u
cd "$(dirname "$0")/.."
DW=$1; WORK=${2:-work_ms}
rm -rf "$WORK"; vlib "$WORK" > /dev/null
vlog -quiet -work "$WORK" +incdir+. "$DW" design/*.v tb/tb_cmp.v || exit 1
mkdir -p "$WORK/dumps"
while read -r name range; do
    [ -z "$name" ] && continue
    extra=""; [ "$range" != "-" ] && extra="+UNORDERED=$range"
    vsim -c -lib "$WORK" tb_cmp +PREFIX=tests/$name/$name +DUMP=$WORK/dumps/$name \
        +EXPECTED=tests/$name/${name}_exp $extra -do "run -all; quit -f" > "$WORK/$name.log" 2>&1
    res=$(grep -o "TEST PASSED.*\|TEST FAILED.*" "$WORK/$name.log" | head -1)
    cyc=$(grep "cycle counts" "$WORK/$name.log" | head -1 | sed 's/.*counts://' | tr ' ' '\n' | sort -n | tail -1)
    printf "%-14s max cycles %5s  %s\n" "$name" "$cyc" "$res"
    grep -E "MISMATCH|WARNING" "$WORK/$name.log" | head -5
done < tests/r2_sets.txt
