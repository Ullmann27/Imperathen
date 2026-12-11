#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
deps=$(mktemp -d "${RUNNER_TEMP:?disposable runner directory required}/family-python.XXXXXX")
python3.12 -m pip install --disable-pip-version-check --quiet --only-binary=:all: --require-hashes \
  --target "$deps" -r "$here/family_review_requirements.txt"
PYTHONPATH="$deps" OPENBLAS_NUM_THREADS=2 python3.12 -B "$here/stage_family_review.py" "$@"
