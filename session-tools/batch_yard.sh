#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
out=$S/batch_yard.txt; : > $out
for t in ${TESTS:-move_unlocks_test training_yard_test action_world_test village_person_test meshy_owner_story_test adult_cast_inventory_test civil_youth_library_motion_test meshy_motion_library_test domain_test childhood_integration_test}; do
  r=$(bash $S/gt.sh $t 2>&1 | tail -1 | cut -c1-300)
  echo "$r" >> $out
done
echo DONE >> $out
