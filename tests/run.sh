#!/bin/bash
# Runs every automated check without opening a window. Usage: tests/run.sh [unit|play|free]
# Set GAME=build/game/BluebirdDescent.exe to check the exported game instead of the project.
cd "$(dirname "$0")/.."; mkdir -p .tools/test
ROOT=$(pwd -W 2>/dev/null || pwd)
go(){ local log=".tools/test/${1//|/_}.log"
  if [ -n "$GAME" ]; then timeout -k 5 ${T:-55} "$GAME" --headless --log-file "$ROOT/$log" -- "--probe=$1" >/dev/null 2>&1; return; fi
  tools/gd.sh ${T:-55} --headless -- "--probe=$1" > "$log" 2>&1; }
batch(){ local n=0; for p in "$@"; do go "$p" & n=$((n+1)); [ $((n % 7)) = 0 ] && wait; done; wait; }
rm -f .tools/test/*
case "$1" in unit|"") batch "unit|rules" "unit|save" "unit|slide" "play|story" "play|touch|home_1";; esac
case "$1" in free|"") batch $(for r in colorado vermont michigan utah california alaska; do echo "unit|free_ski|$r"; done);; esac
case "$1" in play|"") batch $(for e in home_1 home_2 vt_1 vt_2 vt_3 mi_1 mi_2 mi_3 ut_1 ut_2 ut_3 ca_1 ca_2 ca_3 ak_1 ak_2 fin_1 fin_2; do echo "play|run|$e"; done);; esac
grep -h -E "RESULT|FAIL|timed out|SCRIPT ERROR|Parse Error" -A1 .tools/test/*.log
echo "$(grep -l "all passed" .tools/test/*.log | wc -l) of $(ls .tools/test/*.log | wc -l) check groups passed"
