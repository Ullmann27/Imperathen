#!/usr/bin/env bash
# usage: vshot.sh <outdir> "<shots>"
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
D=$1; mkdir -p $D $S/xdg-vs
export XDG_DATA_HOME=$S/xdg-vs/data XDG_CONFIG_HOME=$S/xdg-vs/config XDG_CACHE_HOME=$S/xdg-vs/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
rm -rf $S/xdg-vs/data
cp $S/zz_village_shot.gd /home/user/Imperathen-wt/prototype/tests/zz_village_shot.gd
cd /home/user/Imperathen-wt
timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" $S/godot/Godot_v4.7.2-stable_linux.x86_64 --path prototype --resolution 1280x720 --fixed-fps 30 -s res://tests/zz_village_shot.gd -- --out=$D "--shots=$2" > $D/run.log 2>&1
rc=$?; rm -f prototype/tests/zz_village_shot.gd prototype/tests/zz_village_shot.gd.uid
echo "rc=$rc $(grep -c 'saved' $D/run.log) saved; $(grep -E 'VILLAGE_SHOT screen|ERROR' $D/run.log | head -3 | cut -c1-200)"
