#!/usr/bin/env bash
cd "$(dirname "$0")"
for i in $(seq 1 90); do
  python3 order.py >> loop.log 2>&1; rc=$?
  if grep -q "TRAINER_COMPLETE" loop.log || [ $rc -eq 2 ] || [ $rc -eq 1 ]; then break; fi
  if tail -1 loop.log | grep -q "HOLD preview"; then break; fi
  sleep 30
done
tail -3 loop.log
