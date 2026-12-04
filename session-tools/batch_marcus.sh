#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
out=$S/batch_marcus.txt; : > $out
for t in marcus_character_test i03_flow_test i03_player_reverse_cut_test companion_dialog_camera_test companion_turn_motion_test evolution_locomotion_test i01_playthrough_test unmet_companion_ground_test village_person_test marcus_arena_play_test opening_director_test i01_flow_test mission_cinematics_test idle_fidgets_test campaign_watch_continuity_test; do
  r=$(bash $S/gt.sh $t 2>&1 | tail -3 | tr '\n' ' ' | cut -c1-300)
  echo "$t :: $r" >> $out
done
echo DONE >> $out
