#!/usr/bin/env bash
set -euo pipefail

mode="${1:-minimal}"
if [[ "$mode" != minimal && "$mode" != full ]]; then
  echo 'Expected minimal or full GitLab bootstrap' >&2
  exit 2
fi
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y --no-install-recommends ca-certificates git python3 python3-yaml nodejs sudo curl unzip xz-utils
mkdir -p artifacts/gitlab
if [[ "$mode" == full ]]; then
  apt-get install -y --no-install-recommends openjdk-17-jdk-headless \
    libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libxxf86vm1 libsm6 libxrender1 \
    libasound2t64 libgl1-mesa-dri libvulkan1 libxkbcommon0 fontconfig
  test -x "$JAVA_HOME_17_X64/bin/keytool"
  if [[ "${IMPERATHEN_CI_JOB_KIND:-}" == build ]]; then
    python3 -B tools/ci/gitlab_android_sdk.py --root "$ANDROID_HOME" --report artifacts/gitlab/android-sdk.json
  fi
fi
dpkg-query -W -f='${Package}\t${Version}\n' > artifacts/gitlab/installed-system-packages.tsv
df -h . /tmp > artifacts/gitlab/filesystem-capacity.txt
