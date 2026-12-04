#!/bin/bash
G="git -C /home/user/Imperathen-wt"; REF=48d4c5791cee8961b111bdd9e4ecbcf4b03282c0
b=$1; s=${b//\//__}; mb=$($G merge-base $REF origin/$b); T=$(mktemp -d)
$G diff --name-only $mb origin/$b | while read -r p; do
  X=$($G rev-parse -q --verify "origin/$b:$p" 2>/dev/null || echo DEL)
  R=$($G rev-parse -q --verify "$REF:$p" 2>/dev/null || echo DEL)
  B=$($G rev-parse -q --verify "$mb:$p" 2>/dev/null || echo DEL)
  if [ "$X" = "$R" ]; then continue; elif [ "$R" = "$B" ]; then c=MISSING; else c=BOTH; fi
  [ "$X" = DEL ] && { echo -e "$c(del)\t-\t$p"; continue; }
  case "$p" in *.gd|*.py|*.gdshader|*.json|*.md|*.mjs|*.tscn|*.yml|*.txt|*.cfg|*.tres|*.sh|*.import) ;; *) echo -e "$c\tbinary\t$p"; continue;; esac
  $G diff -U0 $mb origin/$b -- "$p" 2>/dev/null | grep '^+' | grep -v '^+++' | sed 's/^+//; s/^[ \t]*//; s/[ \t]*$//' | awk 'length($0)>14' | sort -u > $T/add
  n=$(wc -l < $T/add); k=0
  if [ "$R" != DEL ]; then $G show "$REF:$p" | sed 's/^[ \t]*//; s/[ \t]*$//' | sort -u > $T/ref; k=$(comm -12 $T/add $T/ref | wc -l); fi
  echo -e "$c\t$k/$n\t$p"
done > cov/$s.tsv
rm -rf $T
