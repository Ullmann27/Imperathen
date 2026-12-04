#!/usr/bin/env bash
cd "$(dirname "$0")"
for i in $(seq 1 90); do
  python3 order2.py >> loop2.log 2>&1; rc=$?
  if grep -q "TRAINER_COMPLETE" loop2.log || [ $rc -eq 2 ] || [ $rc -eq 1 ]; then break; fi
  if tail -1 loop2.log | grep -q "HOLD preview"; then break; fi
  sleep 30
done
tail -3 loop2.log
