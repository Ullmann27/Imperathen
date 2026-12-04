#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
W=/home/user/Imperathen-wt
cp $S/zz_model_shot.gd $W/prototype/tests/zz_model_shot.gd
rm -rf $S/shots/final; bash $S/shot.sh $S/shots/final
rm -f $W/prototype/tests/zz_model_shot.gd $W/prototype/tests/zz_model_shot.gd.uid
bash $S/grip_cap.sh $S/grip/hand2-close --camera=close --every=2
bash $S/grip_cap.sh $S/grip/hand2-game --camera=game --every=2
mkdir -p $S/deliver3
for c in close game; do
  p=$(ls $S/grip/hand2-$c | head -1 | sed 's/-[0-9]*\.png//')
  ffmpeg -y -loglevel error -framerate 30 -i $S/grip/hand2-$c/$p-%05d.png -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart $S/deliver3/imperathen-brunnen-$c-neu.mp4
done
ls -la $S/deliver3
