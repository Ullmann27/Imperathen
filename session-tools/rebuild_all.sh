#!/usr/bin/env bash
# Rebuild every Meshy cast figure with the current build tool (hands kept whole in the nearest tier).
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
cd /home/user/Imperathen-wt
B="$S/marcus-blender/blender -b -P tools/characters/build_story_parent.py --"
WHO=marcus\ severus\ cassia\ aurelia\ decimus bash $S/rebuild_cast2.sh
bash $S/rebuild_parents2.sh
O=$S/trainer/files; D=$S/trainer/files2
$B --person titus --original $O/original.glb --rigged $D/rigged.glb --clip idle=$D/idle_4.glb --clip ready=$D/stand.glb --clip march=$D/walking.glb --clip run=$D/running.glb --clip talk=$D/talk.glb --clip look=$D/look.glb --clip pick_up=$D/pick_up.glb --clip own_sword_slash=$D/right_hand_sword_slash.glb --clip own_jab=$D/left_jab_from_guard.glb --clip own_archery_shot=$D/archery_shot.glb --report $S/trainer/titus_build4.json > $S/trainer/titus_build4.log 2>&1
echo "titus rc=$?"
for pair in gaius:gaius felix:nerva octavia:flavia; do
  who=${pair%%:*}; D=$S/villagers/${pair##*:}/files
  $B --person $who --original $D/original.glb --rigged $D/rigged.glb --clip idle=$D/idle.glb --clip march=$D/walking.glb --clip run=$D/running.glb --clip talk=$D/talk.glb --clip look=$D/look.glb --clip pick_up=$D/pick_up.glb --report $S/villagers/${who}_build.json > $S/villagers/${who}_build.log 2>&1
  echo "$who rc=$?"
done
echo REBUILD_END
