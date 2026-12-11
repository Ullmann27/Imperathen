#!/usr/bin/env bash
# Valdora QA test candidate on GitLab (purchased minutes, owner decision of
# 05.12.2026). Builds the separate QA application at.heinz.imperathen.qa from
# this commit plus the public runtime overlay (figuren-archiv-20261205, since
# 11.12.2026 its child figuren-archiv-20261211 with the boy's face shapes; pinned
# commit, every file checked against its MANIFEST.sha256) with the
# same tools/ci/local_dev_candidate.py recipe as the local candidate.
#
# Not a release: the original release gates are neither run nor satisfied,
# and nothing here is device evidence. Signing follows the existing isolated
# QA recipe (fold7-city-apk.yml): a fresh key generated inside this job,
# not update-compatible, never published. Only its CMS envelope for the
# project's existing recovery certificate stays in the developer-only job
# artifacts. The APK and its receipts go to the project's generic package
# imperathen-valdora-qa-apk (public project, public package registry).
set -euo pipefail

: "${CI_PROJECT_DIR:?}" "${CI_COMMIT_SHA:?}" "${CI_JOB_ID:?}" "${CI_JOB_TOKEN:?}" "${CI_API_V4_URL:?}"
: "${OVERLAY_COMMIT:?}" "${OVERLAY_REPOSITORY:?}" "${QA_BASE_COMMIT:?}" "${QA_LOCAL_SOURCE_SHA256:?}"
test "$CI_PROJECT_ID" = '89577832'

OUT="$CI_PROJECT_DIR/artifacts/gitlab/qa-candidate"
TC=/tmp/imperathen-tc
KEYDIR=/tmp/imperathen-qa-key
WORK=/tmp/imperathen-work
APKDIR=/tmp/imperathen-out
OVERLAY=/tmp/imperathen-overlay
SHORT="${CI_COMMIT_SHA:0:8}"
VERSION="${SHORT}-job${CI_JOB_ID}"
APK_NAME="IMPERATHEN-Valdora-QA-${SHORT}.apk"
REGISTRY="${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/packages/generic/imperathen-valdora-qa-apk/${VERSION}"
mkdir -p "$OUT"
phase=start
published=false

stamp() { printf '%s\t%s\n' "$(date -u +%FT%TZ)" "$1" | tee -a "$OUT/phases.tsv"; }
upload() {
  curl --fail --silent --show-error --retry 2 --retry-delay 10 \
    --header "JOB-TOKEN: ${CI_JOB_TOKEN}" --upload-file "$1" "${REGISTRY}/$2" > /dev/null
}
finish() {
  local rc=$?
  set +e
  python3 - "$OUT/STATUS.json" "$phase" "$rc" "$published" <<'PY'
import json, os, sys
path, phase, rc, published = sys.argv[1:5]
json.dump({"phase": phase, "exit_code": int(rc), "apk_published": published == "true",
           "ci_commit": os.environ["CI_COMMIT_SHA"], "base_product_commit": os.environ["QA_BASE_COMMIT"],
           "overlay_commit": os.environ["OVERLAY_COMMIT"], "job_url": os.environ.get("CI_JOB_URL", ""),
           "pipeline_url": os.environ.get("CI_PIPELINE_URL", ""), "release": False,
           "release_gates": "not_run", "physical_device_test": "not_run"},
          open(path, "w"), indent=2)
PY
  for name in STATUS.json phases.tsv build.log validation.json apksigner.txt badging.txt toolchain.json; do
    [[ -s "$OUT/$name" ]] && upload "$OUT/$name" "$name"
  done
  if [[ -s "$WORK/import.log" ]]; then
    tail -c 2000000 "$WORK/import.log" > "$OUT/import-tail.log"
    upload "$OUT/import-tail.log" import-tail.log
  fi
  echo "QA_CANDIDATE_STATUS phase=$phase exit=$rc published=$published registry=${REGISTRY}/"
  exit "$rc"
}
trap finish EXIT

phase=overlay_fetch; stamp "$phase"
rm -rf "$OVERLAY"; git init -q "$OVERLAY"
git -C "$OVERLAY" fetch --no-tags --depth=1 "$OVERLAY_REPOSITORY" "$OVERLAY_COMMIT"
test "$(git -C "$OVERLAY" rev-parse FETCH_HEAD)" = "$OVERLAY_COMMIT"
git -C "$OVERLAY" checkout -q --detach FETCH_HEAD
rm -rf "$OVERLAY/.git"

phase=overlay_verify; stamp "$phase"
cd "$OVERLAY"
sha256sum --check --quiet --strict MANIFEST.sha256
# The overlay holds exactly the manifest's files: nothing extra, nothing linked.
test -z "$(find runtime ! -type f ! -type d -print -quit)"
diff <(sed -E 's/^[0-9a-f]{64}  //' MANIFEST.sha256 | LC_ALL=C sort) <(find runtime -type f | LC_ALL=C sort)
test -z "$(sed -E 's/^[0-9a-f]{64}  //' MANIFEST.sha256 | grep -v '^runtime/prototype/' || true)"
OVERLAY_FILES=$(wc -l < MANIFEST.sha256)
OVERLAY_MANIFEST_SHA256=$(sha256sum MANIFEST.sha256 | cut -d' ' -f1)
cp -a runtime/prototype/. "$CI_PROJECT_DIR/prototype/"
sed -E 's#^([0-9a-f]{64})  runtime/#\1  #' MANIFEST.sha256 > /tmp/imperathen-overlay-in-project.sha256
cd "$CI_PROJECT_DIR"
rm -rf "$OVERLAY"
sha256sum --check --quiet --strict /tmp/imperathen-overlay-in-project.sha256
echo "QA_CANDIDATE overlay files=$OVERLAY_FILES manifest_sha256=$OVERLAY_MANIFEST_SHA256"

phase=vegetation_impostors; stamp "$phase"
# Verification only: this job installs no Blender and bakes nothing.
bash tools/integration/prepare_vegetation_assets.sh

phase=toolchain; stamp "$phase"
python3 -B tools/ci/bootstrap_local_android.py --tool-root "$TC" --download-cache /tmp/imperathen-dl \
  --receipt /tmp/imperathen-toolchain.json --provider gitlab --components engine jdk sdk templates
cp /tmp/imperathen-toolchain.json "$OUT/toolchain.json"
rm -rf /tmp/imperathen-dl

phase=qa_key; stamp "$phase"
apt-get install -y --no-install-recommends openssl > /dev/null
rm -rf "$KEYDIR"; mkdir -m 700 "$KEYDIR"
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
(umask 077; "$JAVA_HOME_17_X64/bin/keytool" -genkeypair -noprompt -keystore "$KEYDIR/qa-debug.jks" \
  -storepass:env GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD -keypass:env GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD \
  -alias imperathen-qa -keyalg RSA -keysize 3072 -validity 365 \
  -dname 'CN=IMPERATHEN QA Prototype, O=IMPERATHEN, C=AT')
python3 -B tools/ci/qa_signing_backup.py --keystore "$KEYDIR/qa-debug.jks" \
  --keytool "$JAVA_HOME_17_X64/bin/keytool" --source-commit "$CI_COMMIT_SHA"

phase=build; stamp "$phase"
rm -rf "$WORK" "$APKDIR"; mkdir -p "$APKDIR"
python3 -B tools/ci/local_dev_candidate.py "$CI_PROJECT_DIR" "$APKDIR/$APK_NAME" "$WORK" "$TC" \
  "$TC/engine/godot" "$KEYDIR/qa-debug.jks" 2>&1 | tee "$OUT/build.log"
RESULT=$(grep '^DEV_EXPORT_RESULT ' "$OUT/build.log" | tail -n 1 | cut -d' ' -f2-)
test -n "$RESULT"
printf '%s\n' "$RESULT" > "$OUT/dev-export-result.json"
[[ -s "$APKDIR/${APK_NAME%.apk}.validation.json" ]] && cp "$APKDIR/${APK_NAME%.apk}.validation.json" "$OUT/validation.json"
rm -f "$KEYDIR/qa-debug.jks"
# A validator verdict other than 0 is reported, never published as a candidate.
python3 -c 'import json,sys; sys.exit(0 if json.load(open(sys.argv[1]))["validator_exit"] == 0 else 1)' \
  "$OUT/dev-export-result.json"

phase=independent_checks; stamp "$phase"
APK="$APKDIR/$APK_NAME"
BT="$TC/sdk/build-tools/35.0.1"
"$BT/apksigner" verify --verbose --print-certs "$APK" > "$OUT/apksigner.txt" 2>&1
grep -q '^Verified using v2 scheme (APK Signature Scheme v2): true' "$OUT/apksigner.txt"
"$BT/zipalign" -c -P 16 4 "$APK"
"$BT/aapt2" dump badging "$APK" > "$OUT/badging.txt" 2>/dev/null
grep -q "^package: name='at.heinz.imperathen.qa'" "$OUT/badging.txt"
unzip -tqq "$APK"
unzip -Z1 "$APK" | LC_ALL=C sort > "$OUT/apk-entries.txt"
( cd "$APKDIR" && sha256sum "$APK_NAME" > SHA256SUMS.txt )

phase=receipt; stamp "$phase"
python3 - "$APK" "$OUT" "$VERSION" "$REGISTRY" "$OVERLAY_FILES" "$OVERLAY_MANIFEST_SHA256" <<'PY' > "$OUT/RECEIPT.json"
import hashlib, json, os, re, sys
from datetime import datetime, timezone
from pathlib import Path
apk, out, version, registry, files, manifest = sys.argv[1:7]
apk, out = Path(apk), Path(out)
result = json.loads((out / "dev-export-result.json").read_text())
badging = (out / "badging.txt").read_text()
signer = re.search(r"Signer #1 certificate SHA-256 digest: ([0-9a-f]{64})", (out / "apksigner.txt").read_text())
package = re.search(r"^package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'", badging, re.M)
digest = hashlib.sha256()
with apk.open("rb") as stream:
    for block in iter(lambda: stream.read(1 << 20), b""):
        digest.update(block)
assert digest.hexdigest() == result["sha256"], "APK changed after the export"
print(json.dumps({
    "schema": "imperathen-valdora-qa-candidate/1",
    "purpose": "QA test candidate, not a release",
    "release": False, "release_gates": "not_run", "physical_device_test": "not_run",
    "apk": apk.name, "apk_bytes": apk.stat().st_size, "apk_sha256": digest.hexdigest(),
    "package": package.group(1), "version_code": package.group(2), "version_name": package.group(3),
    "signing_mode": "isolated_ephemeral_QA_not_update_compatible",
    "qa_signer_certificate_sha256": signer.group(1),
    "validator_exit": result["validator_exit"],
    "ci_commit": os.environ["CI_COMMIT_SHA"], "base_product_commit": os.environ["QA_BASE_COMMIT"],
    "overlay_repository": os.environ["OVERLAY_REPOSITORY"], "overlay_commit": os.environ["OVERLAY_COMMIT"],
    "overlay_files": int(files), "overlay_manifest_sha256": manifest,
    "project_source_sha256": result["source_sha256"],
    "local_candidate_source_sha256": os.environ["QA_LOCAL_SOURCE_SHA256"],
    "same_project_source_as_local_candidate": result["source_sha256"] == os.environ["QA_LOCAL_SOURCE_SHA256"],
    "apk_entries": sum(1 for _ in (out / "apk-entries.txt").open()),
    "download": registry + "/" + apk.name,
    "job_url": os.environ.get("CI_JOB_URL", ""), "pipeline_url": os.environ.get("CI_PIPELINE_URL", ""),
    "created_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
}, indent=2))
PY
cat "$OUT/RECEIPT.json"

phase=publish; stamp "$phase"
upload "$OUT/RECEIPT.json" RECEIPT.json
upload "$OUT/apk-entries.txt" apk-entries.txt
upload "$APKDIR/SHA256SUMS.txt" SHA256SUMS.txt
upload "$APK" "$APK_NAME"
published=true
phase=complete; stamp "$phase"
echo "QA_CANDIDATE_DOWNLOAD ${REGISTRY}/${APK_NAME}"
