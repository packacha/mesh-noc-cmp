#!/bin/bash
###########################################################################
# Run all Phase 2 test programs on the vlab servers (NC-Sim + DesignWare).
#
# From the Phase 2 directory:
#   csh -f -c 'source setup_v1721.csh; bash tests/run_tests.sh'
#
# 1. Every tests/t*/ program with the provided testbench (make test).
# 2. All programs back to back in one simulation with tests/tb_regress.v
#    (reset between programs, as the grading testbench does).
#
# Regenerate the programs with: python3 tests/gen_tests.py
###########################################################################
set -u
cd "$(dirname "$0")/.."

SYNOPSYS_DC=${SYNOPSYS_DC:-/tools/synopsys/syn/Y-2026.03}
DW_SIM_DIR=$SYNOPSYS_DC/dw/sim_ver
LOG=tests/run_tests.log
: > "$LOG"

pass=0
fail=0
echo "=== Part 1: provided testbench (make test) ==="
for d in tests/t*/; do
    t=${d%/}
    out=$(make test IMEM=$t/imem.fill DMEM=$t/dmem.fill EXPECTED=$t/expected_dmem.dump 2>&1)
    echo "$out" >> "$LOG"
    cycles=$(echo "$out" | grep -o "completed in [0-9]* cycles" | grep -o "[0-9]*")
    if echo "$out" | grep -q "TEST PASSED"; then
        pass=$((pass + 1))
        printf "PASS  %-20s %6s cycles\n" "$t" "$cycles"
    else
        fail=$((fail + 1))
        printf "FAIL  %-20s\n" "$t"
        echo "$out" | grep -E "MISMATCH|TEST FAILED|\*E|\*F|Error" | head -20
    fi
done
echo "make test: $pass passed, $fail failed"

echo
echo "=== Part 2: back-to-back regression (tests/tb_regress.v) ==="
DW_FILES=""
for c in DW_div DW_sqrt; do DW_FILES="$DW_FILES $DW_SIM_DIR/$c.v"; done
mkdir -p work
{
    ncvlog -MESSAGES -UPDATE -INCDIR ./include -INCDIR "$DW_SIM_DIR" -work work \
        $DW_FILES design/*.v tests/tb_regress.v &&
    ncelab -ACCESS +rwc -UPDATE -MESSAGES -TIMESCALE '1ns/10ps' work.tb_regress &&
    ncsim -NOCOPYRIGHT -NOKEY -NOLOG work.tb_regress +LIST=tests/regress.list
} > tests/regress.out 2>&1
grep -E "^(PASS|FAIL|  MISMATCH|MONITOR|REGRESSION|WARNING)|\*E|\*F" tests/regress.out
cat tests/regress.out >> "$LOG"
rm -f tests/regress.out
echo "Full log: $LOG"
