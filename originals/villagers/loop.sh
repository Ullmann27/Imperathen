#!/usr/bin/env bash
# One round per 40 s over all residents until every one is complete or failed.
cd "$(dirname "$0")"
ids=$(python3 -c "import json;print(' '.join(json.load(open('persons.json'))))")
for i in $(seq 1 110); do
  open=0
  for id in $ids; do
    [ -f $id/failed ] && continue
    python3 -c "import json,sys;sys.exit(0 if json.load(open('$id/state.json')).get('complete') else 1)" 2>/dev/null && continue
    python3 order.py $id >> loop.log 2>&1; rc=$?
    [ $rc -ne 0 ] && { mkdir -p $id; echo $rc > $id/failed; continue; }
    open=1
  done
  [ $open -eq 0 ] && break
  sleep 40
done
curl -s -H "Authorization: Bearer dummy" https://api.meshy.ai/openapi/v1/balance >> loop.log; echo >> loop.log
echo VILLAGERS_LOOP_END >> loop.log; tail -4 loop.log
