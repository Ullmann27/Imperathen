#!/usr/bin/env bash
# usage: two.sh <label> <shifts...>
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
export XDG_DATA_HOME=$S/xdg/data XDG_CONFIG_HOME=$S/xdg/config XDG_CACHE_HOME=$S/xdg/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
cd /home/user/Imperathen-wt; label=$1; shift; mkdir -p $S/gait/sweep-$label
for sh in "$@"; do out=$S/gait/sweep-$label/shift-$sh.json; rm -f $out
  timeout 400 $S/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path prototype --fixed-fps 60 -s res://tests/valdora_gait_comparison.gd -- --variant=A --view=boy --brake-shift=$sh --output=$out > $S/gait/sweep-$label/shift-$sh.log 2>&1
  echo "shift=$sh rc=$? err=$(grep -c 'SCRIPT ERROR' $S/gait/sweep-$label/shift-$sh.log) $(grep -o 'failed=[0-9]*' $S/gait/sweep-$label/shift-$sh.log | tail -1)"
  python3 -I -c "
import json
d=json.load(open('$out'))
for t in ('flat','slope'):
    s=d['passes'][t]['segments']['brake']['boy']; print('  ',t,'boy drift %.1f hover %.1f pen %.2f'%(s['sole_drift_max_m']*100,s['max_floor_gap_m']*100,s['max_penetration_m']*100))
"
done
