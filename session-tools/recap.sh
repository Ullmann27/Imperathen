#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
export XDG_DATA_HOME=$S/xdg/data XDG_CONFIG_HOME=$S/xdg/config XDG_CACHE_HOME=$S/xdg/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
cd /home/user/Imperathen-wt
for sh in 0 15; do D=$S/clips/after-$sh; mkdir -p $D/frames; rm -f $D/gait.json
  timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" $S/godot/Godot_v4.7.2-stable_linux.x86_64 --path prototype --fixed-fps 60 -s res://tests/valdora_gait_comparison.gd -- --variant=A --view=boy --brake-shift=$sh --frames-dir=$D/frames --frame-plan=stop --output=$D/gait.json > $D/run.log 2>&1
  echo "after-$sh rc=$? frames=$(ls $D/frames | wc -l) $(grep -o 'failed=[0-9]*' $D/run.log | tail -1)"; done
echo RECAP_DONE
