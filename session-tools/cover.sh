#!/bin/bash
# For a branch: for each changed text file not identical to REF, % of branch-added lines present verbatim in REF version
G="git -C /home/user/Imperathen-wt"; REF=48d4c5791cee8961b111bdd9e4ecbcf4b03282c0
b=$1; filt=${2:-.}; mb=$($G merge-base $REF origin/$b)
./clsall.sh $b | grep -v '^SAME' | grep -E "$filt" | while IFS=$'\t' read -r c p; do
  case "$p" in *.gd|*.py|*.gdshader|*.json|*.md|*.mjs|*.tscn|*.yml|*.txt|*.cfg|*.tres) ;; *) echo -e "$c\tbinary\t$p"; continue;; esac
  $G diff -U0 $mb origin/$b -- "$p" 2>/dev/null | grep '^+' | grep -v '^+++' | sed 's/^+//; s/^[ \t]*//; s/[ \t]*$//' | awk 'length($0)>14' | sort -u > t.add
  n=$(wc -l < t.add)
  if $G cat-file -e "$REF:$p" 2>/dev/null; then
    $G show "$REF:$p" | sed 's/^[ \t]*//; s/[ \t]*$//' | sort -u > t.ref
    k=$(comm -12 t.add t.ref | wc -l)
  else k=0; fi
  echo -e "$c\t$k/$n\t$p"
done
