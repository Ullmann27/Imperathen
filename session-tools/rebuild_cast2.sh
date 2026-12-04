#!/usr/bin/env bash
# Rebuild the Meshy cast with the clips ordered from Meshy's animation library.
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
cd /home/user/Imperathen-wt
for who in ${WHO:-marcus severus cassia aurelia decimus}; do
  extra=""; for f in $S/clips2/$who/*.glb; do extra="$extra --clip $(basename $f .glb)=$f"; done
  if [ $who = marcus ]; then D=$S/marcus2; O=$D/marcus_boy_original.glb; else D=$S/cast2; O=$D/${who}_original.glb; fi
  $S/marcus-blender/blender -b -P tools/characters/build_story_parent.py -- --person $who --original $O --rigged $D/${who}_rigged.glb \
    --clip idle=$D/${who}_stand.glb --clip march=$D/${who}_walking.glb --clip run=$D/${who}_running.glb --clip talk=$D/${who}_talk.glb --clip look=$D/${who}_look.glb $extra \
    --report $D/${who}_build.json > $D/${who}_build.log 2>&1
  echo "$who rc=$? $(grep -E 'STORY_PARENT_BUILD|torn|Error|differs|not the approved' $D/${who}_build.log | cut -c1-200)"
done
