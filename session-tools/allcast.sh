#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
cd /home/user/Imperathen-wt
for who in severus marcus cassia aurelia decimus julia silvanus; do
  rm -rf $S/review/$who
  bash $S/castshot.sh $S/review/$who 480x600 --model=res://assets/meshy/characters/story_${who}_0.glb --asset=story_${who} --shots=idle@0.5@0@1.0,idle@0.5@90@1.0,march@0.3@60@1.0,talk@1.0@20@1.0,wave_one_hand@1.0@20@1.0,male_bend_over_pick_up@2.0@60@1.0,carry_heavy_object_walk@0.5@60@1.0,idle@0.5@20@2.8 > $S/review/$who.log 2>&1
done
rm -rf $S/review/hero
bash $S/castshot.sh $S/review/hero 480x600 --model=res://assets/characters/hero_meshy_italia_civil_0.glb --asset=hero_meshy_italia_civil --shots=idle@0.5@0@1.0,idle@0.5@90@1.0,march@0.3@60@1.0,left_jab_from_guard@0.35@25@1.0,right_hand_sword_slash@0.5@25@1.0,archery_shot@1.2@60@1.0,simple_kick@0.5@40@1.0,idle@0.5@20@2.8 > $S/review/hero.log 2>&1
echo REVIEW_DONE
