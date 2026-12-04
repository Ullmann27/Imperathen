#!/usr/bin/env bash
# usage: run_set.sh <label> ; runs the locomotion/terrain set one test at a time
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
label=$1; out=$S/logs/set-$label; mkdir -p $out
export XDG_DATA_HOME=$S/xdg/data XDG_CONFIG_HOME=$S/xdg/config XDG_CACHE_HOME=$S/xdg/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
G=$S/godot/Godot_v4.7.2-stable_linux.x86_64
cd /home/user/Imperathen-wt
for spec in "village_foot_lock_test:--civil" "village_foot_lock_test:" "terrain_foot_normal_test:" "youth_authored_support_test:" "youth_mocap_test:" "locomotion_regression_test:" "evolution_locomotion_test:" "locomotion_phase_test:" "unmet_companion_ground_test:" "village_collision_test:"; do
  t=${spec%%:*}; a=${spec#*:}; log=$out/$t${a:+-civil}.log; t0=$(date +%s)
  if [ -n "$a" ]; then timeout 280 $G --headless --path prototype --fixed-fps 60 -s res://tests/$t.gd -- $a > $log 2>&1; else timeout 280 $G --headless --path prototype --fixed-fps 60 -s res://tests/$t.gd > $log 2>&1; fi
  rc=$?
  printf "%-34s rc=%-3s %3ss script_err=%s | %s\n" "$t $a" $rc $(( $(date +%s)-t0 )) "$(grep -Ec 'SCRIPT ERROR|Parse Error' $log)" "$(grep -E 'PASS|FAIL|RESULT|checks=' $log | tail -1 | cut -c1-110)"
done
