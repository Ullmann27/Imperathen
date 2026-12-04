#!/bin/bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
: > $S/game_status.txt
for t in opening_story_test opening_director_test i00_stage_test i01_flow_test i01_slice_test i01_playthrough_test i02_props_test i02_world_props_test i03_flow_test i03_slice_test i04_flow_test i04_slice_test mission_timeline_test mission_cinematics_test mission_bridge_data_test key_mission_attempts_test campaign_bible_test campaign_market_visit_test campaign_forge_continuity_test frontier_story_test operation_prima_story_test season_campaign_test chapter_abilities_test meshy_owner_story_test; do
  bash $S/gt.sh $t >> $S/game_status.txt 2>&1
done
echo STATUS_DONE >> $S/game_status.txt
