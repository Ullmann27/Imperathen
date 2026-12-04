#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
F=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf
tag="IMPERATHEN  Brunnengang  Godot 4.7.2 (Software-Renderer, Linux)  Commit 48d4c579  kein Android-Beleg"
for cam in close game; do
  name=$([ $cam = close ] && echo nahansicht || echo spielkamera)
  ffmpeg -y -loglevel error -framerate 30 -i $S/grip/clip2-$cam/$cam-%05d.png -vf "drawtext=fontfile=$F:text='$tag':fontsize=18:fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=6:x=12:y=h-34" -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart $S/deliver/imperathen-brunnen-$name-48d4c579.mp4
done
# pour before/after, close camera, half speed
ffmpeg -y -loglevel error -framerate 15 -start_number 228 -i $S/grip/clip-close/close-%05d.png -framerate 15 -start_number 228 -i $S/grip/clip2-close/close-%05d.png -frames:v 70 -filter_complex "[0:v]scale=960:540,drawtext=fontfile=$F:text='VORHER (alte Giesshaltung)':fontsize=26:fontcolor=white:box=1:boxcolor=black@0.6:boxborderw=8:x=14:y=14[a];[1:v]scale=960:540,drawtext=fontfile=$F:text='NACHHER (Commit 48d4c579)':fontsize=26:fontcolor=white:box=1:boxcolor=black@0.6:boxborderw=8:x=14:y=14[b];[a][b]hstack=inputs=2" -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart $S/deliver/imperathen-brunnen-giessen-vorher-nachher.mp4
ls -la $S/deliver
