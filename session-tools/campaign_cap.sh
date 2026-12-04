#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
D=$S/play2; rm -rf "${D:?}"; mkdir -p $D $S/xdg-cap
export XDG_DATA_HOME=$S/xdg-cap/data XDG_CONFIG_HOME=$S/xdg-cap/config XDG_CACHE_HOME=$S/xdg-cap/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
rm -rf $S/xdg-cap/data
cd /home/user/Imperathen-wt
timeout 6600 xvfb-run -a -s "-screen 0 1280x720x24" $S/godot/Godot_v4.7.2-stable_linux.x86_64 --path prototype --resolution 1280x720 --fixed-fps 60 -s res://tests/campaign_watch_continuity_test.gd -- --capture-dir=$D --capture-on-demand --size=1280x720 > $D/run.log 2>&1
echo "capture rc=$? files=$(ls $D/*.png 2>/dev/null | wc -l) $(grep -E 'PASS|FAIL' $D/run.log | tail -3 | tr '\n' ' ')"
