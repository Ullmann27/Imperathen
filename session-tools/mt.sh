#!/bin/bash
# merge-tree simulation: prints exit status, conflicted files, and files that would differ from REF after merge
G="git -C /home/user/Imperathen-wt"; REF=48d4c5791cee8961b111bdd9e4ecbcf4b03282c0
b=$1; s=${b//\//__}; mkdir -p mt
timeout 900 $G merge-tree --write-tree --name-only --no-messages $REF origin/$b > mt/$s.out 2> mt/$s.err; rc=$?
tree=$(head -1 mt/$s.out)
nconf=$(tail -n +2 mt/$s.out | grep -c .)
$G diff --name-status $REF $tree > mt/$s.delta 2>/dev/null
echo -e "$b\trc=$rc\tconflicts=$nconf\tdelta_files=$(wc -l < mt/$s.delta)"
