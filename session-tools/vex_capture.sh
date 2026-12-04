#!/usr/bin/env bash
# usage: vex_capture.sh <label>
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
export XDG_DATA_HOME=$S/xdg/data XDG_CONFIG_HOME=$S/xdg/config XDG_CACHE_HOME=$S/xdg/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_I00_VEXILLUM=1
cd /home/user/Imperathen-wt
D=$S/vex/game-$1; rm -rf "${D:?}"; mkdir -p $D
G=$S/godot/Godot_v4.7.2-stable_linux.x86_64
timeout 600 $G --headless --path prototype --import > $D/import.log 2>&1; echo "import rc=$?"
timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" $G --path prototype -s res://tests/i00_terrain_capture_test.gd -- --preview-prologue --capture-dir=$D --size=1280x720 > $D/run.log 2>&1; echo "capture rc=$? files=$(ls $D/*.png 2>/dev/null | wc -l)"
grep -E "I00_TERRAIN_CAPTURE_(FAIL|PASS|RESULT)|SCRIPT ERROR" $D/run.log | cut -c1-200 | tail -6
