#!/bin/bash
G="git -C /home/user/Imperathen-wt"; REF=48d4c5791cee8961b111bdd9e4ecbcf4b03282c0
b=$1; mb=$($G merge-base $REF origin/$b)
$G diff --name-only $mb origin/$b | while read -r p; do
  X=$($G rev-parse -q --verify "origin/$b:$p" 2>/dev/null || echo DEL)
  R=$($G rev-parse -q --verify "$REF:$p" 2>/dev/null || echo DEL)
  B=$($G rev-parse -q --verify "$mb:$p" 2>/dev/null || echo DEL)
  if [ "$X" = "$R" ]; then c=SAME; elif [ "$R" = "$B" ]; then c=MISSING; else c=BOTH; fi
  [ "$X" = DEL ] && c="$c(del)"; [ "$B" = DEL ] && c="$c(new)"
  echo -e "$c\t$p"
done
