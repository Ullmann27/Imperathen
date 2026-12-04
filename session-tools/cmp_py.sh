#!/bin/bash
# Same Python suite on the parent commit and on the head with identical untracked assets and a clean environment.
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
W=/home/user/Imperathen-wt
mkdir -p $S/cmp
for pair in parent:085420a5 head:c3146a6e; do
  name=${pair%%:*}; sha=${pair##*:}
  if [ ! -d $S/cmp/$name ]; then
    git -C $W worktree add --detach $S/cmp/$name $sha >/dev/null 2>&1 || exit 3
    (cd $W && tr '\n' '\0' < $S/untracked.txt | xargs -0 cp --parents -t $S/cmp/$name/) || exit 4
    cp $W/prototype/assets/world/city_catalog.json $S/cmp/$name/prototype/assets/world/city_catalog.json
  fi
done
for pass in 1 2; do
  for name in parent head; do
    (cd $S/cmp/$name && timeout 2400 env -i PATH="$PATH" HOME="$HOME" LANG=C.UTF-8 PYTHONDONTWRITEBYTECODE=1 \
      python3 -m unittest discover -s tests -p '*_test.py' -v > $S/cmp/$name.pass$pass.log 2>&1; echo "exit $?" >> $S/cmp/$name.pass$pass.log)
  done
done
echo CMP_DONE
