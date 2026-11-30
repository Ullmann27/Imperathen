#!/usr/bin/env bash
set -euo pipefail

mode="${1:-minimal}"
if [[ "$mode" != minimal && "$mode" != full ]]; then
  echo 'Expected minimal or full GitLab bootstrap' >&2
  exit 2
fi
export DEBIAN_FRONTEND=noninteractive
mkdir -p artifacts/gitlab
bootstrap_phase=apt_policy
trap 'bootstrap_rc=$?; printf "phase\t%s\nexit_code\t%s\nfinished_utc\t%s\n" "$bootstrap_phase" "$bootstrap_rc" "$(date -u +%FT%TZ)" > artifacts/gitlab/bootstrap-status.tsv' EXIT
# Persist for later direct apt-get calls in this same disposable CI container.
# The URI switch below preserves all other source fields and the keyring;
# signature, TLS and package-hash verification remain unchanged.
cat > /etc/apt/apt.conf.d/99imperathen-ci-network <<'APT'
Acquire::http::Timeout "20";
Acquire::https::Timeout "20";
Acquire::Retries "1";
APT::Update::Error-Mode "any";
APT
cp /etc/apt/apt.conf.d/99imperathen-ci-network artifacts/gitlab/apt-network-policy.conf
apt-get --version > artifacts/gitlab/apt-version.txt
df -h . /tmp > artifacts/gitlab/filesystem-capacity-before.txt
bootstrap_phase=apt_route
apt_sources=/etc/apt/sources.list.d/ubuntu.sources
apt_keyring=/usr/share/keyrings/ubuntu-archive-keyring.gpg
test -s "$apt_sources" && test -s "$apt_keyring"
# This fixed official route passed signed Noble indices and exact package
# downloads in GitLab job 18489351087. Preserve every non-URI source byte.
if ! awk -v keyring="$apt_keyring" '
  $1 == "URIs:" {uris++; if (NF != 2 || $2 !~ /^http:\/\/(archive|security|azure\.archive)\.ubuntu\.com\/ubuntu\/?$/) bad=1}
  $1 == "Suites:" {
    if (NF == 4 && $2 == "noble" && $3 == "noble-updates" && $4 == "noble-backports") base++
    else if (NF == 2 && $2 == "noble-security") security++
    else bad=1
  }
  $1 == "Signed-By:" {signers++; if (NF != 2 || $2 != keyring) bad=1}
  END {exit (bad || uris != 2 || base != 1 || security != 1 || signers != 2)}
' "$apt_sources"; then
  echo 'Expected the two Noble Ubuntu archive stanzas and existing archive keyring' >&2
  exit 1
fi
cp "$apt_sources" artifacts/gitlab/ubuntu-sources-before.sources
sha256sum "$apt_keyring" > artifacts/gitlab/ubuntu-keyring-before.sha256
sed -E -i 's@^(URIs:[[:space:]]+)http://(archive|security|azure\.archive)\.ubuntu\.com/ubuntu/?([[:space:]]*)$@\1http://azure.archive.ubuntu.com/ubuntu/\3@' "$apt_sources"
test "$(grep -Ec '^URIs:[[:space:]]+http://azure\.archive\.ubuntu\.com/ubuntu/[[:space:]]*$' "$apt_sources")" -eq 2
cp "$apt_sources" artifacts/gitlab/ubuntu-sources-after.sources
sha256sum --check artifacts/gitlab/ubuntu-keyring-before.sha256 > artifacts/gitlab/ubuntu-keyring-after-check.txt
bootstrap_phase=apt_update
timeout --signal=TERM --kill-after=5s 180s apt-get update --error-on=any -q 2>&1 | tee artifacts/gitlab/apt-update.log
bootstrap_phase=minimal_packages
apt-get install -y --no-install-recommends ca-certificates git python3 python3-yaml nodejs sudo curl unzip xz-utils 2>&1 | tee artifacts/gitlab/apt-minimal-install.log
if [[ "$mode" == full ]]; then
  bootstrap_phase=full_packages
  apt-get install -y --no-install-recommends openjdk-17-jdk-headless \
    libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libxxf86vm1 libsm6 libxrender1 \
    libasound2t64 libgl1-mesa-dri libvulkan1 libxkbcommon0 fontconfig 2>&1 | tee artifacts/gitlab/apt-full-install.log
  bootstrap_phase=jdk_keytool
  test -x "$JAVA_HOME_17_X64/bin/keytool"
  if [[ "${IMPERATHEN_CI_JOB_KIND:-}" == build ]]; then
    bootstrap_phase=android_sdk
    python3 -B tools/ci/gitlab_android_sdk.py --root "$ANDROID_HOME" --report artifacts/gitlab/android-sdk.json
  fi
fi
bootstrap_phase=system_receipts
dpkg-query -W -f='${Package}\t${Version}\n' > artifacts/gitlab/installed-system-packages.tsv
df -h . /tmp > artifacts/gitlab/filesystem-capacity.txt
bootstrap_phase=complete
