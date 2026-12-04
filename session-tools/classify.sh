#!/bin/bash
# usage: classify.sh  -> per branch: counts of relevant files by class
G="git -C /home/user/Imperathen-wt"; REF=48d4c5791cee8961b111bdd9e4ecbcf4b03282c0
PAT='^(prototype/assets/(characters|meshy|animations)/|prototype/scripts/(visuals|character_core)/|tools/characters/|prototype/scripts/domain/melee/)|soldier|legion|youth|hero|marcus|cast|gait|hand|frontier|grip|thumb|finger|locomotion|armou?r|formation|tribal|civil'
mkdir -p per
awk -F'\t' '$4>0{print $1}' counts.tsv | while read -r b; do
  mb=$($G merge-base $REF origin/$b)
  safe=${b//\//__}
  $G diff --name-only $mb origin/$b > per/$safe.all
  grep -Ei "$PAT" per/$safe.all > per/$safe.rel
  nall=$(wc -l < per/$safe.all); nrel=$(wc -l < per/$safe.rel)
  same=0; miss=0; both=0; : > per/$safe.cls
  if [ "$nrel" -gt 0 ]; then
    while read -r p; do
      X=$($G rev-parse -q --verify "origin/$b:$p" 2>/dev/null || echo DEL)
      R=$($G rev-parse -q --verify "$REF:$p" 2>/dev/null || echo DEL)
      B=$($G rev-parse -q --verify "$mb:$p" 2>/dev/null || echo DEL)
      if [ "$X" = "$R" ]; then c=SAME; same=$((same+1));
      elif [ "$R" = "$B" ]; then c=MISSING; miss=$((miss+1));
      else c=BOTH; both=$((both+1)); fi
      echo -e "$c\t$p" >> per/$safe.cls
    done < per/$safe.rel
  fi
  echo -e "$b\t${mb:0:9}\t$nall\t$nrel\t$same\t$miss\t$both"
done
