#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
export XDG_DATA_HOME=$S/xdg/data XDG_CONFIG_HOME=$S/xdg/config XDG_CACHE_HOME=$S/xdg/cache IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 IMPERATHEN_REQUIRE_MARCUS=1
cd /home/user/Imperathen-wt
run() { # state shift
  for f in village_person character_motion; do cp $S/$1/$f.gd prototype/scripts/visuals/$f.gd; done
  local label=$([ $1 = old ] && echo before || echo after)
  local D=$S/clips/$label-$2
  mkdir -p $D/frames
  if [ -n "$(ls $D/frames)" ]; then echo "$label-$2 exists, skipped"; return; fi
  rm -f $D/gait.json
  timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" $S/godot/Godot_v4.7.2-stable_linux.x86_64 --path prototype --fixed-fps 60 -s res://tests/valdora_gait_comparison.gd -- --variant=A --view=boy --brake-shift=$2 --frames-dir=$D/frames --frame-plan=stop --output=$D/gait.json > $D/run.log 2>&1
  echo "$label-$2 rc=$? frames=$(ls $D/frames | wc -l) $(grep -o 'failed=[0-9]*' $D/run.log | tail -1)"
}
run old 0; run old 15; run new 15; run old 6; run new 6
for f in village_person character_motion; do cp $S/new/$f.gd prototype/scripts/visuals/$f.gd; done
git diff --quiet 91a257eb -- prototype/scripts/visuals/character_motion.gd && echo "WARNING: scripts not restored"
rm -rf "$S/gate-out2"; mkdir -p $S/gate-out2
python3 tools/ci/valdora_gait_contact_gate.py --godot $S/godot/Godot_v4.7.2-stable_linux.x86_64 --out $S/gate-out2 --strict-actors boy 2>&1 | tail -3
python3 tools/ci/valdora_gait_contact_gate.py --godot $S/godot/Godot_v4.7.2-stable_linux.x86_64 --out $S/gate-out2 --strict-actors marcus --reuse 2>&1 | tail -3
echo ALL_DONE
