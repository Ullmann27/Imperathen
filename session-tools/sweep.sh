#!/usr/bin/env bash
# usage: sweep.sh name VAR=val ...  — one well grip run with overrides, prints summary
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
n=$1; shift; X=$S/xdg-sweep/$n; rm -rf "${X:?}"; mkdir -p $X $S/sweep
cd /home/user/Imperathen-wt
env "$@" XDG_DATA_HOME=$X/data XDG_CONFIG_HOME=$X/config XDG_CACHE_HOME=$X/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1 timeout 400 $S/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path prototype --fixed-fps 60 -s res://tests/i01_well_grip_test.gd -- --output=$S/sweep/$n.json > $S/sweep/$n.log 2>&1
echo "== $n $* | $(grep -E 'RESULT' $S/sweep/$n.log | cut -c1-80)"
grep -E "^FAIL" $S/sweep/$n.log | cut -c1-160
grep -E "^INSOLID (arms|trunk)|^INSOLID hand . in Well_Bucket_(Staves|Hoops)|^INSOLID hand R in water" $S/sweep/$n.log | cut -c1-150
