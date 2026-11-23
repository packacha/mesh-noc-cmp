#!/bin/bash
# Local RTL check with ModelSim (behavioral DW models), same tb as make test.
#   bash tests/run_modelsim.sh <dw_sim_models.v> [work dir] [CYCLE_TIME] [r2]
# Without "r2" it runs only the sample program (cmp_test, UNORDERED 5:7).
# With "r2" it also runs every set in tests/r2_sets.txt.
# The official runs on vlab are make test / make test_syn (NC-Sim).
set -u
cd "$(dirname "$0")/.."
DW=$1; WORK=${2:-work_ms}; CT=${3:-15}; MODE=${4:-}
rm -rf "$WORK"; vlib "$WORK" > /dev/null
vlog -quiet -work "$WORK" -timescale 1ns/10ps +incdir+. +incdir+include \
    +define+CYCLE_TIME=$CT +define+IN_DELAY=1.0 +define+TB_NAME=tb_cardinal_cmp \
    "$DW" design/*.v tb/tb_cardinal_cmp.v || exit 1
mkdir -p "$WORK/dumps"

run_one() {  # name prefix expected range
    local extra=""
    [ "$4" != "-" ] && extra="+UNORDERED=$4"
    vsim -c -l "$WORK/$1.transcript" -lib "$WORK" tb_cardinal_cmp +PREFIX=$2 +DUMP=$WORK/dumps/$1 \
        +EXPECTED=$3 $extra -do "run -all; quit -f" > "$WORK/$1.log" 2>&1
    local res cyc
    res=$(grep -o "TEST PASSED.*\|TEST FAILED.*" "$WORK/$1.log" | head -1)
    cyc=$(grep "cycle counts" "$WORK/$1.log" | head -1 | sed 's/.*counts://' | tr ' ' '\n' | sort -n | tail -1)
    printf "%-14s max cycles %5s  %s\n" "$1" "$cyc" "$res"
    grep -E "MISMATCH|WARNING|\*\* Error|\*\* Fatal" "$WORK/$1.log" | head -5
}

run_one cmp_test cmp_test expected_dmem 5:7
[ "$MODE" = "r2" ] || exit 0
while read -r name range; do
    [ -z "$name" ] && continue
    run_one "$name" "tests/$name/$name" "tests/$name/${name}_exp" "$range"
done < tests/r2_sets.txt
