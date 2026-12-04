#!/usr/bin/env bash
# usage: grip_cap.sh <outdir> [test args...]  — well grip test in the real renderer, drawing only requested frames
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
out=$1; shift; rm -rf "${out:?}"; mkdir -p "$out" $S/xdg-cap2
export XDG_DATA_HOME=$S/xdg-cap2/data XDG_CONFIG_HOME=$S/xdg-cap2/config XDG_CACHE_HOME=$S/xdg-cap2/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
cd /home/user/Imperathen-wt; t0=$(date +%s)
timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" $S/godot/Godot_v4.7.2-stable_linux.x86_64 --path prototype --resolution 1280x720 --fixed-fps 60 --disable-render-loop -s res://tests/i01_well_grip_test.gd -- --frames-dir=$out "$@" > $out.log 2>&1
echo "rc=$? $(( $(date +%s)-t0 ))s $(grep -E 'RESULT' $out.log) files=$(ls $out | wc -l) err=$(grep -Ec 'SCRIPT ERROR|Parse Error' $out.log)"
