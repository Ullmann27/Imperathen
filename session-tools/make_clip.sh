#!/usr/bin/env bash
# usage: make_clip.sh <shift> <flat|slope> <boy|marcus> <title>
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
shift_=$1; surf=$2; actor=$3; title=$4
start=$([ $actor = boy ] && echo 0 || echo 70)
F=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf
out=$S/clips/imperathen-bremsen-$surf-$actor-phase$shift_.mp4
in=(); for state in before after; do for view in "" "_feet" "_game"; do
  in+=(-framerate 10 -start_number $start -i "$S/clips/$state-$shift_/frames/${surf}_brake_${actor}${view}_%04d.png"); done; done
# frames are numbered by tick with a stride of 2: read them through a glob instead
in=(); for state in before after; do for view in "" "_feet" "_game"; do
  in+=(-framerate 10 -pattern_type glob -i "$S/clips/$state-$shift_/frames/${surf}_brake_${actor}${view}_????.png"); done; done
lab() { echo "drawtext=fontfile=$F:text='$1':x=14:y=h-40:fontsize=26:fontcolor=white:box=1:boxcolor=black@0.6:boxborderw=8"; }
ffmpeg -loglevel error -y "${in[@]}" -filter_complex "
[0]scale=640:360,$(lab 'VORHER · Seite')[a];[1]scale=640:360,$(lab 'VORHER · Füße')[b];[2]scale=640:360,$(lab 'VORHER · Spielkamera')[c];
[3]scale=640:360,$(lab 'NACHHER · Seite')[d];[4]scale=640:360,$(lab 'NACHHER · Füße')[e];[5]scale=640:360,$(lab 'NACHHER · Spielkamera')[f];
[a][b][c]hstack=inputs=3[top];[d][e][f]hstack=inputs=3[bot];[top][bot]vstack,pad=1920:790:0:70:black,
drawtext=fontfile=$F:text='$title':x=14:y=8:fontsize=24:fontcolor=white,
drawtext=fontfile=$F:text='Godot 4.7.2, GL Compatibility, Software-Renderer unter Linux (kein Android-Gerät) · 30 Bilder/s Quelle, Wiedergabe 1/3 Tempo':x=14:y=42:fontsize=17:fontcolor=0xbbbbbb" -c:v libx264 -pix_fmt yuv420p -crf 20 "$out" && echo "$out $(stat -c %s "$out") bytes"
