#!/bin/bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
: > $S/game_status4.txt
for t in idle_fidgets_test hand_pose_closure_test i01_playthrough_test i01_flow_test i03_flow_test i04_flow_test campaign_watch_continuity_test resident_identity_test adult_cast_entry_test opening_story_test i00_stage_test i01_slice_test i03_slice_test i04_slice_test meshy_owner_story_test village_childhood_test childhood_integration_test i01_family_eyeline_test operation_prima_breakfast_acting_test figure_gallery_test mission_cinematics_test valdora_trade_routines_test village_economy_test i02_props_test i02_world_props_test frontier_story_test season_campaign_test; do
  bash $S/gt.sh $t >> $S/game_status4.txt 2>&1
done
for t in character_head_focus_test companion_dialog_camera_test i01_well_grip_test i01_water_interaction_test valdora_resident_gestures_test evolution_locomotion_test; do
  [ -f /home/user/Imperathen-wt/prototype/tests/$t.gd ] && bash $S/gt.sh $t >> $S/game_status4.txt 2>&1
done
echo STATUS_DONE >> $S/game_status4.txt
