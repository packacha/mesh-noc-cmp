#!/bin/bash
# R2 program sets on NC-Sim (vlab), from the project directory:
#   csh -f -c 'source setup_v1721.csh; bash tests/run_r2.sh test [set ...]'
#   csh -f -c 'source setup_v1721.csh; bash tests/run_r2.sh test_syn CLOCK_PERIOD=<ns> [set ...]'
# First argument: make target (test or test_syn). A CLOCK_PERIOD=... argument
# is passed to make. Other arguments pick sets from tests/r2_sets.txt
# (default: all of them). Logs go to report/r2_<target>_<set>.log.
set -u
cd "$(dirname "$0")/.."
TARGET=${1:-test}; shift || true
PERIOD=""; PICK=""
for a in "$@"; do
    case "$a" in
        CLOCK_PERIOD=*) PERIOD="$a" ;;
        *) PICK="$PICK $a" ;;
    esac
done
mkdir -p report
while read -r name range; do
    [ -z "$name" ] && continue
    if [ -n "$PICK" ] && ! echo " $PICK " | grep -q " $name "; then continue; fi
    [ "$range" = "-" ] && range=""
    log=report/r2_${TARGET}_${name}.log
    make $TARGET $PERIOD PREFIX=tests/$name/$name EXPECTED=tests/$name/${name}_exp \
        UNORDERED=$range DUMP_DIR=dumps/r2 > "$log" 2>&1
    res=$(grep -o "TEST PASSED.*\|TEST FAILED.*" "$log" | head -1)
    cyc=$(grep "cycle counts" "$log" | head -1 | sed 's/.*counts://' | tr ' ' '\n' | sort -n | tail -1)
    printf "%-14s max cycles %5s  %s\n" "$name" "$cyc" "${res:-NO RESULT (see $log)}"
    grep -E "MISMATCH|\*E|\*F" "$log" | head -5
done < tests/r2_sets.txt
