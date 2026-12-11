#!/usr/bin/env python3
"""Local development test candidate (QA package, never a release).

Exports the integrated working tree as `at.heinz.imperathen.qa` with the
repository's own steps from tools/build_android_prototype.py: preflight,
isolated QA configuration in a project copy, fresh import, Godot export and
the APK validator. It deliberately does NOT read the test-snapshot proof or
the world-quality proof. Those gates are red for the current source (no
admitted combat figures, private figures absent in public runs) and stay
red: this tool neither satisfies nor changes them, and its output is no
release, no gate result and no device evidence. The regular path remains
tools/ci/cloud_workflow.py with the pinned recipes.

Usage (all paths outside the repository except the first):
  GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=... python3 -B tools/ci/local_dev_candidate.py \
    <repository> <output.apk> <work-dir> <toolchain-root> <godot-binary> <qa-keystore.jks>

<toolchain-root> is the --tool-root of tools/ci/bootstrap_local_android.py
(components jdk sdk templates). The keystore alias is `imperathen-qa`, as in
the playable-snapshot recipe. The working tree must hold the private figures
and the baked workplaces, otherwise the game refuses New Life, and the
vegetation impostors of tools/integration/prepare_vegetation_assets.sh,
imported (run the import twice), otherwise the validator fails or the source
changes during the export.
"""
import argparse, json, os, shutil, sys, time, hashlib
from pathlib import Path
REPO = Path(sys.argv[1]).resolve()
OUT = Path(sys.argv[2]).resolve()
WORK = Path(sys.argv[3]).resolve()
TOOLS = Path(sys.argv[4]).resolve()
sys.path.insert(0, str(REPO / "tools"))
import build_android_prototype as B

args = argparse.Namespace(godot=sys.argv[5], project=REPO / "prototype", sdk_root=TOOLS / "sdk", java_home=TOOLS / "jdk",
    template_dir=TOOLS / "templates", keystore=Path(sys.argv[6]), keystore_user="imperathen-qa", expected_signer_sha256=None,
    qa_package=True, test_snapshot=True, abi="arm64-v8a", renderer="compatibility", output=OUT, timeout=3000)
toolchain, env = B.preflight(args)
print("DEV_EXPORT preflight ok", toolchain["godot_version"], toolchain["version_name"], toolchain["version_code"], flush=True)
if WORK.exists():
    shutil.rmtree(WORK)
WORK.mkdir(parents=True)
project = WORK / "project"
shutil.copytree(toolchain["project"], project, ignore=shutil.ignore_patterns(".godot", ".git", "android", "*.tmp", "*.bak"))
assert B.source_fingerprint(project) == toolchain["source_sha256"], "copy differs from source"
B.configure_copy(project, toolchain, "compatibility", B.QA_PACKAGE)
export_fingerprint = B.source_fingerprint(project)
B.write_isolated_settings(WORK, toolchain, env)
apk = WORK / "IMPERATHEN.apk"
t = time.time()
B.run([toolchain["godot"], "--headless", "--path", str(project), "--editor", "--import"], env, "Projekt und Assets importieren", timeout=3000, echo=False, log=WORK / "import.log") if "log" in B.run.__code__.co_varnames else B.run([toolchain["godot"], "--headless", "--path", str(project), "--editor", "--import"], env, "Projekt und Assets importieren", timeout=3000)
print("DEV_EXPORT import done %.0fs" % (time.time() - t), flush=True)
t = time.time()
B.run([toolchain["godot"], "--headless", "--path", str(project), "--export-debug", B.PRESET, str(apk)], env, "Android-APK exportieren", timeout=3000)
print("DEV_EXPORT export done %.0fs" % (time.time() - t), flush=True)
assert B.source_fingerprint(project) == export_fingerprint, "export source changed during import/export"
assert apk.is_file() and apk.stat().st_size > 0, "no APK"
bt = Path(toolchain["sdk_root"]) / "build-tools" / B.BUILD_TOOLS
report = WORK / "validation.json"
code = 0
try:
    B.run([sys.executable, toolchain["validator"], "--apk", str(apk), "--sdk-root", toolchain["sdk_root"], "--source-root", str(project),
           "--expected-package", B.QA_PACKAGE, "--expected-abi", "arm64-v8a", "--report", str(report),
           "--aapt", str(bt / "aapt"), "--apksigner", str(bt / "apksigner"), "--zipalign", str(bt / "zipalign")],
          env, "APK, Signatur, Manifest und ABI prüfen", timeout=3000)
except Exception as error:  # the validator's verdict is reported, not hidden
    code = 1
    print("DEV_EXPORT validator:", str(error)[:2000], flush=True)
OUT.parent.mkdir(parents=True, exist_ok=True)
shutil.copy2(apk, OUT)
if report.is_file():
    shutil.copy2(report, OUT.with_suffix(".validation.json"))
digest = hashlib.sha256()
with OUT.open("rb") as stream:
    for block in iter(lambda: stream.read(1 << 20), b""):
        digest.update(block)
print("DEV_EXPORT_RESULT " + json.dumps({"apk": str(OUT), "bytes": OUT.stat().st_size, "sha256": digest.hexdigest(),
      "validator_exit": code, "source_sha256": toolchain["source_sha256"], "version": toolchain["version_name"], "code": toolchain["version_code"]}), flush=True)
