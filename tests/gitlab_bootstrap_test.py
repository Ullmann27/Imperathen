"""Isolated bootstrap failures; no package installation or external network.

The executed shell fixture remaps only the system apt.conf.d, Ubuntu sources
and archive-keyring paths to temporary fixtures. Package/SDK commands are
explicit fakes except for the local HTTP-503 index test, which invokes the real
APT with isolated state. No outside environment or proxy settings are inherited.
"""
from __future__ import annotations

import http.server
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading
import unittest

import yaml


ROOT = Path(__file__).resolve().parents[1]
BOOTSTRAP = ROOT / "tools/ci/gitlab_bootstrap.sh"
CONFIG = ROOT / ".gitlab/ci/canonical-source.yml"


class UnavailableIndex(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_error(503, "Explicit unavailable-index fixture")

    def log_message(self, *unused):
        pass


class BootstrapFailureTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="imperathen-bootstrap-test-")
        self.addCleanup(self.temporary.cleanup)
        self.work = Path(self.temporary.name)
        self.bin = self.work / "bin"
        self.bin.mkdir()
        self.policy = self.work / "apt.conf.d"
        self.policy.mkdir()
        self.ubuntu_sources = self.work / "ubuntu.sources"
        self.ubuntu_keyring = self.work / "ubuntu-archive-keyring.gpg"
        self.ubuntu_keyring.write_bytes(b"Explicit keyring-preservation fixture; no signed package acceptance")
        self.original_sources = (
            "# Preserve this comment and the original components.\n"
            "Types: deb\nURIs: http://archive.ubuntu.com/ubuntu/\n"
            "Suites: noble noble-updates noble-backports\n"
            "Components: main restricted universe multiverse\n"
            f"Signed-By: {self.ubuntu_keyring}\n\n"
            "Types: deb\nURIs: http://security.ubuntu.com/ubuntu/\n"
            "Suites: noble-security\nComponents: main restricted universe multiverse\n"
            f"Signed-By: {self.ubuntu_keyring}\n"
        )
        self.ubuntu_sources.write_text(self.original_sources)
        self.script = self.work / "bootstrap.sh"
        source = BOOTSTRAP.read_text()
        self.assertEqual(source.count("/etc/apt/apt.conf.d"), 2)
        source = source.replace("/etc/apt/apt.conf.d", str(self.policy))
        source = source.replace("/etc/apt/sources.list.d/ubuntu.sources", str(self.ubuntu_sources))
        source = source.replace("/usr/share/keyrings/ubuntu-archive-keyring.gpg", str(self.ubuntu_keyring))
        self.script.write_text(source)
        for name in ("empty", "lists/partial", "archives/partial"):
            (self.work / name).mkdir(parents=True)
        self.apt_config = self.work / "apt.conf"
        self.apt_config.write_text(
            f'Dir::Etc::parts "{self.policy}";\n'
            'Dir::Etc::main "/dev/null";\n'
            f'Dir::Etc::sourcelist "{self.work / "sources.list"}";\n'
            f'Dir::Etc::sourceparts "{self.work / "empty"}";\n'
            f'Dir::State::lists "{self.work / "lists"}";\n'
            f'Dir::Cache::archives "{self.work / "archives"}";\n'
            f'Dir::Cache::pkgcache "{self.work / "pkgcache.bin"}";\n'
            f'Dir::Cache::srcpkgcache "{self.work / "srcpkgcache.bin"}";\n'
        )
        (self.work / "sources.list").write_text("")
        self.calls = self.work / "calls.jsonl"
        self.environment = dict(LC_ALL="C", PATH=str(self.bin) + os.pathsep + os.defpath,
                                APT_CONFIG=str(self.apt_config),
                                IMPERATHEN_FIXTURE_CALLS=str(self.calls),
                                IMPERATHEN_FIXTURE_REAL_APT=shutil.which("apt-get") or "",
                                JAVA_HOME_17_X64=str(self.work / "jdk"),
                                ANDROID_HOME=str(self.work / "sdk"))
        fake = f'''#!{sys.executable}
import json, os, pathlib, sys
name=pathlib.Path(sys.argv[0]).name
args=sys.argv[1:]
with open(os.environ["IMPERATHEN_FIXTURE_CALLS"],"a") as output:
    output.write(json.dumps([name,args])+"\\n")
failure=os.environ.get("IMPERATHEN_FIXTURE_FAILURE","")
if name=="apt-get":
    if args==["--version"]:
        print("Explicit APT command fixture; no remote packages")
    elif args and args[0]=="update":
        if failure=="real_update":
            os.execv(os.environ["IMPERATHEN_FIXTURE_REAL_APT"], ["apt-get",*args])
        if failure=="update":
            print("Explicit index transport failure")
            sys.exit(100)
    elif args and args[0]=="install":
        full="openjdk-17-jdk-headless" in args
        if failure=="install" or (failure=="full_install" and full):
            print("Explicit package acquisition failure")
            sys.exit(73)
    else:
        raise SystemExit("Unexpected APT fixture command")
elif name=="python3":
    assert args[:2]==["-B","tools/ci/gitlab_android_sdk.py"]
    if failure=="sdk": sys.exit(74)
elif name=="dpkg-query":
    print("explicit-fixture-package\\t0")
else:
    raise SystemExit("Unexpected fixture executable")
'''
        for name in ("apt-get", "python3", "dpkg-query"):
            path = self.bin / name
            path.write_text(fake)
            path.chmod(0o755)

    def run_bootstrap(self, mode="minimal", *, failure="", kind="", keytool=True):
        if keytool:
            key = self.work / "jdk/bin/keytool"
            key.parent.mkdir(parents=True, exist_ok=True)
            key.write_text("#!/bin/sh\nexit 0\n")
            key.chmod(0o755)
        env = dict(self.environment, IMPERATHEN_FIXTURE_FAILURE=failure,
                   IMPERATHEN_CI_JOB_KIND=kind)
        return subprocess.run(["bash", str(self.script), mode], cwd=self.work, env=env,
                              capture_output=True, text=True, timeout=20)

    def recorded_calls(self):
        return [json.loads(line) for line in self.calls.read_text().splitlines()]

    def assert_status(self, phase, code):
        status = dict(line.split("\t", 1) for line in
                      (self.work / "artifacts/gitlab/bootstrap-status.tsv").read_text().splitlines())
        self.assertEqual(status["phase"], phase)
        self.assertEqual(status["exit_code"], str(code))
        self.assertTrue(status["finished_utc"].endswith("Z"))

    def test_index_failure_stops_before_install_and_retains_early_evidence(self):
        result = self.run_bootstrap(failure="update")
        self.assertEqual(result.returncode, 100, result.stdout + result.stderr)
        self.assert_status("apt_update", 100)
        self.assertFalse(any(args and args[0] == "install" for _, args in self.recorded_calls()))
        for name in ("apt-network-policy.conf", "apt-version.txt", "filesystem-capacity-before.txt", "apt-update.log"):
            self.assertTrue((self.work / "artifacts/gitlab" / name).is_file(), name)

    def test_minimal_package_failure_survives_successful_log_capture(self):
        result = self.run_bootstrap(failure="install")
        self.assertEqual(result.returncode, 73)
        self.assert_status("minimal_packages", 73)
        self.assertIn("Explicit package acquisition failure",
                      (self.work / "artifacts/gitlab/apt-minimal-install.log").read_text())

    def test_full_package_failure_never_starts_sdk(self):
        result = self.run_bootstrap("full", failure="full_install", kind="build")
        self.assertEqual(result.returncode, 73)
        self.assert_status("full_packages", 73)
        self.assertFalse(any(name == "python3" for name, _ in self.recorded_calls()))

    def test_full_mode_requires_keytool_before_sdk(self):
        result = self.run_bootstrap("full", kind="build", keytool=False)
        self.assertEqual(result.returncode, 1)
        self.assert_status("jdk_keytool", 1)
        self.assertFalse(any(name == "python3" for name, _ in self.recorded_calls()))

    def test_minimal_and_full_keep_their_jdk_and_sdk_scope(self):
        for mode, kind, expected_full, expected_sdk in (
                ("minimal", "build", False, False),
                ("full", "visual", True, False),
                ("full", "build", True, True)):
            with self.subTest(mode=mode, kind=kind):
                self.calls.unlink(missing_ok=True)
                result = self.run_bootstrap(mode, kind=kind)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                calls = self.recorded_calls()
                self.assertEqual(any("openjdk-17-jdk-headless" in args for _, args in calls), expected_full)
                self.assertEqual(any(name == "python3" for name, _ in calls), expected_sdk)
                self.assert_status("complete", 0)

    def test_downstream_direct_apt_uses_persistent_transport_policy(self):
        result = self.run_bootstrap()
        self.assertEqual(result.returncode, 0)
        observed = subprocess.run([shutil.which("apt-config"), "shell", "HTTP", "Acquire::http::Timeout",
                                   "HTTPS", "Acquire::https::Timeout", "RETRIES", "Acquire::Retries",
                                   "STRICT", "APT::Update::Error-Mode"], env=self.environment,
                                  capture_output=True, text=True, check=True)
        self.assertEqual(observed.stdout.splitlines(),
                         ["HTTP='20'", "HTTPS='20'", "RETRIES='1'", "STRICT='any'"])

    def test_controller_package_failure_stays_failed_and_visual_keeps_logs(self):
        self.assertEqual(self.run_bootstrap().returncode, 0)
        config = yaml.safe_load(CONFIG.read_text())
        for name in (".canonical-source-manual", "canonical-source-test-candidate"):
            command = config[name]["before_script"][1]
            result = subprocess.run(["bash", "-c", command], cwd=self.work,
                                    env=dict(self.environment, IMPERATHEN_FIXTURE_FAILURE="install"),
                                    text=True, capture_output=True, timeout=10)
            self.assertEqual(result.returncode, 73, name)
            self.assertIn("Explicit package acquisition failure",
                          (self.work / "artifacts/gitlab/canonical-packages.log").read_text())
        for name in ("canonical-source-release-build", "canonical-source-release-visual"):
            self.assertIn("artifacts/gitlab/", config[name]["artifacts"]["paths"])

    def test_official_route_changes_only_uris_and_preserves_original_keyring(self):
        keyring_before = self.ubuntu_keyring.read_bytes()
        self.assertEqual(self.run_bootstrap().returncode, 0)
        expected = self.original_sources.replace("http://archive.ubuntu.com/ubuntu/", "http://azure.archive.ubuntu.com/ubuntu/")
        expected = expected.replace("http://security.ubuntu.com/ubuntu/", "http://azure.archive.ubuntu.com/ubuntu/")
        self.assertEqual(self.ubuntu_sources.read_text(), expected)
        self.assertEqual(self.ubuntu_keyring.read_bytes(), keyring_before)
        self.assertEqual((self.work / "artifacts/gitlab/ubuntu-sources-before.sources").read_text(), self.original_sources)
        self.assertEqual((self.work / "artifacts/gitlab/ubuntu-sources-after.sources").read_text(), expected)
        self.assertEqual(self.run_bootstrap().returncode, 0)
        self.assertEqual(self.ubuntu_sources.read_text(), expected)

    def test_unknown_uri_suite_or_signer_stops_before_any_index_download(self):
        for marker, replacement in (
                ("http://archive.ubuntu.com/ubuntu/", "http://unapproved.invalid/ubuntu/"),
                ("noble-security", "noble-proposed"),
                (str(self.ubuntu_keyring), str(self.work / "unapproved-signing-key.gpg"))):
            with self.subTest(marker=marker):
                altered = self.original_sources.replace(marker, replacement)
                self.ubuntu_sources.write_text(altered)
                self.calls.unlink(missing_ok=True)
                result = self.run_bootstrap()
                self.assertEqual(result.returncode, 1)
                self.assert_status("apt_route", 1)
                self.assertEqual(self.ubuntu_sources.read_text(), altered)
                self.assertFalse(any(args and args[0] in ("update", "install") for _, args in self.recorded_calls()))

    def test_real_apt_unavailable_index_fails_closed_with_isolated_state(self):
        self.assertTrue(self.environment["IMPERATHEN_FIXTURE_REAL_APT"], "Real APT is required")
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), UnavailableIndex)
        self.addCleanup(server.server_close)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        self.addCleanup(server.shutdown)
        (self.work / "sources.list").write_text(
            f"deb http://127.0.0.1:{server.server_port}/ubuntu noble main\n")
        result = self.run_bootstrap(failure="real_update")
        self.assertEqual(result.returncode, 100, result.stdout + result.stderr)
        self.assert_status("apt_update", 100)
        self.assertFalse(any(args and args[0] == "install" for _, args in self.recorded_calls()))
        self.assertIn("503", (self.work / "artifacts/gitlab/apt-update.log").read_text())


if __name__ == "__main__":
    unittest.main()
