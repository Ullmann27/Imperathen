#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
out=$1; who=$2; mkdir -p "$out" $S/xdg-shot
export XDG_DATA_HOME=$S/xdg-shot/data XDG_CONFIG_HOME=$S/xdg-shot/config XDG_CACHE_HOME=$S/xdg-shot/cache
cd /home/user/Imperathen-wt; cp $S/zz_fidget_shot.gd prototype/tests/zz_fidget_shot.gd
timeout 500 xvfb-run -a -s "-screen 0 720x960x24" $S/godot/Godot_v4.7.2-stable_linux.x86_64 --path prototype --resolution 720x960 -s res://tests/zz_fidget_shot.gd -- --out=$out --who=$who > $out/$who.log 2>&1
echo "rc=$? files=$(ls $out/*.png 2>/dev/null | wc -l)"; grep -E 'SCRIPT ERROR|Parse Error|FIDGET' $out/$who.log | head -30
rm -f prototype/tests/zz_fidget_shot.gd prototype/tests/zz_fidget_shot.gd.uid
