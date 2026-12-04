#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
cd /home/user/Imperathen-wt
for pair in marius:marius gaius:gaius octavia:octavia naso:livia cassian:priscilla felix:nerva gaia:flavia carter:publius; do
  who=${pair%%:*}; D=$S/villagers/${pair##*:}/files
  $S/marcus-blender/blender -b -P tools/characters/build_story_parent.py -- --person $who --original $D/original.glb --rigged $D/rigged.glb \
    --clip idle=$D/idle.glb --clip march=$D/walking.glb --clip run=$D/running.glb --clip talk=$D/talk.glb --clip look=$D/look.glb --clip pick_up=$D/pick_up.glb \
    --report $S/villagers/${who}_build.json > $S/villagers/${who}_build.log 2>&1
  echo "$who rc=$? $(ls prototype/assets/meshy/characters/story_${who}_*.glb 2>/dev/null | wc -l) files $(grep -E 'Error|Traceback|ValueError' $S/villagers/${who}_build.log | head -2 | cut -c1-200)"
done
echo BUILD_END
