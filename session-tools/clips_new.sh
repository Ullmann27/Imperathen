#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
bash $S/grip_cap.sh $S/grip/clip2-close --camera=close --every=2 > $S/grip/clip2-close.status 2>&1
bash $S/grip_cap.sh $S/grip/clip2-game --camera=game --every=2 > $S/grip/clip2-game.status 2>&1
echo CLIPS_DONE
