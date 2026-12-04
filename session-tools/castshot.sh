#!/usr/bin/env bash
# usage: castshot.sh <outdir> <WxH> --model=res://... --shots=clip@t@yaw@zoom,...
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
out=$1; res=$2; shift 2; mkdir -p "$out" $S/xdg-shot
export XDG_DATA_HOME=$S/xdg-shot/data XDG_CONFIG_HOME=$S/xdg-shot/config XDG_CACHE_HOME=$S/xdg-shot/cache
cd /home/user/Imperathen-wt; cp $S/zz_cast_shot.gd prototype/tests/zz_cast_shot.gd
timeout 600 xvfb-run -a -s "-screen 0 ${res}x24" $S/godot/Godot_v4.7.2-stable_linux.x86_64 --path prototype --resolution $res -s res://tests/zz_cast_shot.gd -- --out=$out "$@" >> $out.log 2>&1
echo "rc=$? files=$(ls $out | wc -l) err=$(grep -Ec 'SCRIPT ERROR|Parse Error' $out.log) $(grep -E 'CLIPS|BONES' $out.log | tail -2 | tr '\n' ' ')"
rm -f prototype/tests/zz_cast_shot.gd prototype/tests/zz_cast_shot.gd.uid
