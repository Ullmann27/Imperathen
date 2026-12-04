#!/usr/bin/env bash
# usage: gt.sh <test> [args...]  — one Godot test in a fresh profile
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
t=$1; shift; X=$S/xdg-run/$t; rm -rf "${X:?}"; mkdir -p $X $S/logs/night
export XDG_DATA_HOME=$X/data XDG_CONFIG_HOME=$X/config XDG_CACHE_HOME=$X/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
cd /home/user/Imperathen-wt; t0=$(date +%s)
if [ $# -gt 0 ]; then timeout ${GT_TIMEOUT:-400} $S/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path prototype --fixed-fps 60 -s res://tests/$t.gd -- "$@" > $S/logs/night/$t.log 2>&1; else timeout ${GT_TIMEOUT:-400} $S/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path prototype --fixed-fps 60 -s res://tests/$t.gd > $S/logs/night/$t.log 2>&1; fi
echo "$t rc=$? $(( $(date +%s)-t0 ))s err=$(grep -Ec 'SCRIPT ERROR|Parse Error' $S/logs/night/$t.log) | $(grep -E 'PASS|FAIL|RESULT|checks=|NATIVE' $S/logs/night/$t.log | tail -2 | cut -c1-220 | tr '\n' ' ')"
