#!/usr/bin/env bash
# usage: i03_cap.sh <outdir>  — lane and stall film of I-03 in the real renderer
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
D=$1; rm -rf "${D:?}"; mkdir -p $D $S/xdg-i03
export XDG_DATA_HOME=$S/xdg-i03/data XDG_CONFIG_HOME=$S/xdg-i03/config XDG_CACHE_HOME=$S/xdg-i03/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
rm -rf $S/xdg-i03/data
cd /home/user/Imperathen-wt
timeout 3000 xvfb-run -a -s "-screen 0 1280x720x24" $S/godot/Godot_v4.7.2-stable_linux.x86_64 --path prototype --resolution 1280x720 --fixed-fps 60 -s res://tests/i03_flow_test.gd -- --capture-dir=$D --capture-on-demand --size=1280x720 > $D.log 2>&1
echo "rc=$? files=$(ls $D | wc -l) $(grep -E 'PASS|FAIL|RESULT' $D.log | tail -3 | tr '\n' ' ' | cut -c1-300)"
