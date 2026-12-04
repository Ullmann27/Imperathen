#!/usr/bin/env bash
# Run every SceneTree test once in its own profile; record exit code, script errors and verdict line.
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
O=$S/sweep-all; mkdir -p $O/logs; : > $O/results.tsv
one() { t=$1; X=$S/xdg-run/sw-$t; rm -rf "${X:?}"; mkdir -p $X
  export XDG_DATA_HOME=$X/data XDG_CONFIG_HOME=$X/config XDG_CACHE_HOME=$X/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
  t0=$(date +%s); timeout 300 $S/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path /home/user/Imperathen-wt/prototype --fixed-fps 60 -s res://tests/$t.gd > $O/logs/$t.log 2>&1; rc=$?
  printf "%s\t%s\t%s\t%s\t%s\n" "$t" "$rc" "$(( $(date +%s)-t0 ))" "$(grep -Ec 'SCRIPT ERROR|Parse Error' $O/logs/$t.log)" "$(grep -aE 'PASS|FAIL|RESULT' $O/logs/$t.log | tail -1 | cut -c1-120 | tr '\t' ' ')" >> $O/results.tsv
  rm -rf "${X:?}"; }
export -f one; export S O
cd /home/user/Imperathen-wt/prototype && grep -l "^extends SceneTree" tests/*.gd | xargs -n1 basename | sed 's/\.gd$//' | xargs -P 2 -I{} bash -c 'one {}'
echo SWEEP_ALL_DONE
