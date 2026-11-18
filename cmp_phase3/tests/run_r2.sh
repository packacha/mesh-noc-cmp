#!/bin/bash
# R2 program sets on NC-Sim (vlab), from the project directory:
#   csh -f -c 'source setup_v1721.csh; bash tests/run_r2.sh'
# Every set runs twice with a reset in between (tb_cmp.v, RUNS = 2).
set -u
cd "$(dirname "$0")/.."
make -s elab~ > /dev/null || exit 1
while read -r name range; do
    [ -z "$name" ] && continue
    [ "$range" = "-" ] && range=""
    out=$(make test PREFIX=tests/$name/$name EXPECTED=tests/$name/${name}_exp \
          UNORDERED=$range DUMP_DIR=work/r2dumps 2>&1)
    res=$(echo "$out" | grep -o "TEST PASSED.*\|TEST FAILED.*" | head -1)
    cyc=$(echo "$out" | grep "cycle counts" | head -1 | sed 's/.*counts://' | tr ' ' '\n' | sort -n | tail -1)
    printf "%-14s max cycles %5s  %s\n" "$name" "$cyc" "$res"
    echo "$out" | grep -E "MISMATCH|WARNING|\*E|\*F" | head -5
done < tests/r2_sets.txt
