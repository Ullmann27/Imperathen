#!/usr/bin/env bash
# usage: shot.sh <outdir> [--model=res://...]
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
out=$1; shift; mkdir -p "$out" $S/xdg-shot
export XDG_DATA_HOME=$S/xdg-shot/data XDG_CONFIG_HOME=$S/xdg-shot/config XDG_CACHE_HOME=$S/xdg-shot/cache
cd /home/user/Imperathen-wt
timeout 600 xvfb-run -a -s "-screen 0 900x900x24" $S/godot/Godot_v4.7.2-stable_linux.x86_64 --path prototype --resolution 900x900 -s res://tests/zz_model_shot.gd -- --out=$out "$@" > $out.log 2>&1
echo "rc=$? files=$(ls $out | wc -l) err=$(grep -Ec 'SCRIPT ERROR|Parse Error' $out.log)"
