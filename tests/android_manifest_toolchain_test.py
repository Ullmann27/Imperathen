"""Pinned SDK installation and actual compiled launcher-alias inspection."""
from __future__ import annotations

import copy
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools/ci"))
import android_sdk_direct as sdk
import bootstrap_local_android as bootstrap
import validate_android_apk as validator


class ManifestToolchainTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.cache = self.root / "cache"
        self.cache.mkdir()
        self.target = self.root / "sdk"
        self.receipt = self.root / "receipt.json"
        self.lock = self.root / "lock.json"
        self.pins = json.loads((ROOT / "config/android-sdk-packages.lock.json").read_text())
        self.files = {
            "platforms;android-35": ("android.jar",),
            "build-tools;35.0.1": ("aapt", "aapt2", "apksigner", "zipalign", "lib/apksigner.jar"),
            "platform-tools": ("adb",),
            "cmdline-tools;23.0": ("bin/apkanalyzer", "lib/apkanalyzer-classpath.jar"),
        }

    def materialize(self, *, omit=None, revision=None):
        pins = copy.deepcopy(self.pins)
        for row in pins["packages"]:
            archive = self.cache / Path(row["url"]).name
            prefix = row["archive_root"] + "/"
            actual_revision = revision if row["package"] == "cmdline-tools;23.0" and revision else row["revision"]
            with zipfile.ZipFile(archive, "w") as output:
                output.writestr(prefix + "source.properties", "Pkg.Revision=" + actual_revision + "\n")
                for name in self.files[row["package"]]:
                    if row["package"] == "cmdline-tools;23.0" and name == omit:
                        continue
                    entry = zipfile.ZipInfo(prefix + name)
                    entry.external_attr = (stat.S_IFREG | 0o755) << 16
                    output.writestr(entry, b"explicit synthetic SDK fixture")
            body = archive.read_bytes()
            row.update(bytes=len(body), sha1=hashlib.sha1(body).hexdigest(), sha256=hashlib.sha256(body).hexdigest())
        return pins

    def install(self, pins):
        self.lock.write_text(json.dumps(pins))
        sdk.install(self.target, self.cache, self.receipt, self.lock)

    def test_complete_package_set_installs_discoverable_xml_decoder(self):
        self.install(self.materialize())
        expected = self.target / "cmdline-tools/23.0/bin/apkanalyzer"
        self.assertEqual(validator.find_tool("apkanalyzer", [self.target], None), str(expected))
        self.assertEqual(expected.read_bytes(), b"explicit synthetic SDK fixture")
        self.assertFalse(json.loads(self.receipt.read_text())["floating_cli_download"])

    def test_older_three_package_set_cannot_create_new_receipt(self):
        pins = self.materialize()
        pins["packages"] = [row for row in pins["packages"] if not row["package"].startswith("cmdline-tools;")]
        with self.assertRaisesRegex(ValueError, "exactly the reviewed"):
            self.install(pins)
        self.assertFalse(self.target.exists())
        self.assertFalse(self.receipt.exists())

    def test_floating_install_directory_is_rejected(self):
        pins = self.materialize()
        next(row for row in pins["packages"] if row["package"] == "cmdline-tools;23.0")["install_path"] = "cmdline-tools/latest"
        with self.assertRaisesRegex(ValueError, "Unreviewed SDK path"):
            self.install(pins)
        self.assertFalse(self.target.exists())
        self.assertFalse(self.receipt.exists())

    def test_archive_revision_mismatch_is_not_installed(self):
        with self.assertRaisesRegex(ValueError, "revision differs"):
            self.install(self.materialize(revision="24.0"))
        self.assertFalse(self.target.exists())
        self.assertFalse(self.receipt.exists())

    def test_missing_decoder_or_jar_cannot_create_usable_receipt(self):
        for omitted in self.files["cmdline-tools;23.0"]:
            with self.subTest(omitted=omitted), self.assertRaisesRegex(ValueError, "Required actual Android SDK file"):
                self.install(self.materialize(omit=omitted))
            self.assertFalse(self.target.exists())
            self.assertFalse(self.receipt.exists())

    def test_corrupted_commandline_archive_fails_its_original_pin(self):
        pins = self.materialize()
        row = next(row for row in pins["packages"] if row["package"] == "cmdline-tools;23.0")
        archive = self.cache / Path(row["url"]).name
        data = archive.read_bytes()
        archive.write_bytes(bytes([data[0] ^ 1]) + data[1:])
        with self.assertRaisesRegex(ValueError, "Pinned archive bytes differ"):
            self.install(pins)
        self.assertFalse(self.target.exists())
        self.assertFalse(self.receipt.exists())


class NativeManifestDecoderTests(unittest.TestCase):
    """Opt in with the actual SDK/JDK17 paths; no device or game acceptance."""
    inspections = []

    @classmethod
    def setUpClass(cls):
        sdk_root = os.environ.get("IMPERATHEN_TEST_ANDROID_SDK")
        java_home = os.environ.get("IMPERATHEN_TEST_JAVA_HOME")
        if not sdk_root or not java_home:
            raise unittest.SkipTest("Actual pinned SDK/JDK17 paths were not supplied")
        cls.sdk = Path(sdk_root).resolve()
        cls.java = Path(java_home).resolve()
        cls.environment = {**os.environ, "JAVA_HOME": str(cls.java), "ANDROID_HOME": str(cls.sdk),
                           "ANDROID_SDK_ROOT": str(cls.sdk), "PATH": str(cls.java / "bin") + os.pathsep + os.defpath}
        version = subprocess.run([str(cls.java / "bin/java"), "-version"], env=cls.environment,
                                 capture_output=True, text=True, timeout=30, check=True)
        if 'version "17.' not in version.stderr:
            raise AssertionError("Native decoder test requires actual Java 17")
        cls.inspections = []

    @classmethod
    def tearDownClass(cls):
        evidence = os.environ.get("IMPERATHEN_MANIFEST_EVIDENCE")
        if evidence:
            Path(evidence).write_text(json.dumps({"scope": "real compiled manifest fixtures only",
                                                 "sdk": str(cls.sdk), "java": str(cls.java),
                                                 "game_accepted": False, "apk_accepted": False,
                                                 "release_approved": False, "inspections": cls.inspections}, indent=2) + "\n")

    def inspect(self, *, alias_enabled="true", alias_exported="true", application_enabled="true",
                target_enabled="true", split_filter=False, target_name=".Target", xml_decoder=True):
        main = '<action android:name="android.intent.action.MAIN"/>'
        launcher = '<category android:name="android.intent.category.LAUNCHER"/>'
        filters = (f"<intent-filter>{main}</intent-filter><intent-filter>{launcher}</intent-filter>" if split_filter
                   else f"<intent-filter>{main}{launcher}</intent-filter>")
        exported = "" if alias_exported is None else f'android:exported="{alias_exported}"'
        document = f'''<manifest xmlns:android="http://schemas.android.com/apk/res/android"
            package="at.heinz.imperathen.qa" android:versionCode="42" android:versionName="manifest-fixture">
            <uses-sdk android:minSdkVersion="24" android:targetSdkVersion="36"/>
            <application android:enabled="{application_enabled}" android:debuggable="true" android:label="Fixture">
              <activity android:name=".Target" android:enabled="{target_enabled}" android:exported="false"/>
              <activity-alias android:name=".Launcher" android:targetActivity="{target_name}"
                  android:enabled="{alias_enabled}" {exported}>{filters}</activity-alias>
            </application></manifest>'''
        with tempfile.TemporaryDirectory(prefix="imperathen-real-manifest-") as temporary:
            folder = Path(temporary)
            manifest, apk = folder / "AndroidManifest.xml", folder / "fixture.apk"
            manifest.write_text(document)
            tools = {name: validator.find_tool(name, [self.sdk], None) for name in ("aapt", "aapt2", "apkanalyzer")}
            self.assertTrue(all(tools.values()), tools)
            if not xml_decoder:
                tools["apkanalyzer"] = None
            result = subprocess.run([tools["aapt2"], "link", "--manifest", str(manifest), "-I",
                                     str(self.sdk / "platforms/android-35/android.jar"), "-o", str(apk)],
                                    env=self.environment, capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stderr)
            report = {"checks": []}
            with mock.patch.dict(os.environ, self.environment, clear=True):
                validator.inspect_manifest(apk, report, tools, "at.heinz.imperathen.qa", 30)
            self.inspections.append({"case": self.id(), "input_xml": document,
                                     "compiled_apk_bytes": apk.stat().st_size,
                                     "compiled_apk_sha256": validator.sha256_file(apk), "report": report})
            self.assertEqual(report["manifest"]["decoded_with"], "apkanalyzer" if xml_decoder else "aapt")
            return report

    def launcher_check(self, report):
        return next(row for row in report["checks"] if row["id"] == "launcher_activity")

    def test_exported_alias_with_private_target_is_proved_from_actual_binary_manifest(self):
        report = self.inspect()
        self.assertEqual(report["manifest"]["launchable_activity"], "at.heinz.imperathen.qa.Launcher")
        self.assertEqual(self.launcher_check(report)["status"], "pass")
        target, alias = report["manifest"]["launcher_diagnostics"]["components"]
        self.assertFalse(target["exported"])
        self.assertTrue(alias["usable_launcher"])

    def test_missing_xml_decoder_reproduces_incomplete_launcher_evidence(self):
        report = self.inspect(xml_decoder=False)
        self.assertIsNone(report["manifest"]["launchable_activity"])
        self.assertEqual(self.launcher_check(report)["status"], "incomplete")

    def test_disabled_alias_stays_failed(self):
        self.assertEqual(self.launcher_check(self.inspect(alias_enabled="false"))["status"], "fail")

    def test_private_alias_stays_failed(self):
        self.assertEqual(self.launcher_check(self.inspect(alias_exported="false"))["status"], "fail")

    def test_disabled_application_stays_failed(self):
        self.assertEqual(self.launcher_check(self.inspect(application_enabled="false"))["status"], "fail")

    def test_disabled_target_stays_failed(self):
        self.assertEqual(self.launcher_check(self.inspect(target_enabled="false"))["status"], "fail")

    def test_split_main_launcher_filters_stay_failed(self):
        self.assertEqual(self.launcher_check(self.inspect(split_filter=True))["status"], "fail")

    def test_unresolved_alias_target_stays_failed(self):
        self.assertEqual(self.launcher_check(self.inspect(target_name=".Missing"))["status"], "fail")

    def test_missing_explicit_exported_at_sdk36_stays_failed(self):
        self.assertEqual(self.launcher_check(self.inspect(alias_exported=None))["status"], "fail")


class SDKMetadataBootstrapTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.tools = self.root / "tools"
        self.tools.mkdir()
        self.receipt = self.root / "toolchain.json"
        self.pins = json.loads((ROOT / "config/local-android-toolchain.json").read_text())

    def install(self, components):
        with mock.patch.object(bootstrap.shutil, "which", return_value=None):
            return bootstrap.install(self.tools, self.root / "cache", self.receipt, components, "local")

    def jdk_fixture(self):
        java = self.tools / "jdk/bin/java"
        java.parent.mkdir(parents=True)
        java.write_bytes(b"explicit JDK closure control fixture")
        bootstrap.write_json(self.tools / "receipts/jdk.json",
                             {"original": self.pins["jdk"], "files": bootstrap.file_manifest(self.tools / "jdk")})
        return java

    def sdk_fixture(self, root, cache, report, lock):
        root.mkdir()
        (root / "source.properties").write_text("explicit SDK initialization control fixture")

    def test_sdk_without_prior_verified_jdk_fails_before_download(self):
        for components in (["sdk"], ["sdk", "jdk"]):
            with self.subTest(components=components), mock.patch.object(sdk, "install") as installer, \
                    self.assertRaisesRegex(ValueError, "byte-verified pinned JDK"):
                self.install(components)
            installer.assert_not_called()
        self.assertFalse(self.receipt.exists())

    def test_modified_prior_jdk_cannot_initialize_sdk(self):
        self.jdk_fixture().write_bytes(b"modified JDK bytes")
        with mock.patch.object(sdk, "install") as installer, self.assertRaisesRegex(ValueError, "byte closure"):
            self.install(["sdk"])
        installer.assert_not_called()
        self.assertFalse(self.receipt.exists())

    def test_failed_native_initializer_never_gets_an_sdk_byte_receipt(self):
        self.jdk_fixture()
        with mock.patch.object(sdk, "install", side_effect=self.sdk_fixture), \
                mock.patch.object(bootstrap.subprocess, "run", side_effect=subprocess.CalledProcessError(1, ["apkanalyzer", "--help"])), \
                self.assertRaises(subprocess.CalledProcessError):
            self.install(["sdk"])
        self.assertFalse((self.tools / "receipts/sdk.json").exists())
        self.assertFalse(self.receipt.exists())

    def test_metadata_is_bound_before_receipt_and_later_change_stays_blocked(self):
        self.jdk_fixture()

        def initialize(command, **kwargs):
            self.assertEqual(command, [str(self.tools / "sdk/cmdline-tools/23.0/bin/apkanalyzer"), "--help"])
            self.assertEqual(kwargs["env"]["JAVA_HOME"], str(self.tools / "jdk"))
            (self.tools / "sdk/.knownPackages").write_bytes(b"actual native initialization fixture")
            return subprocess.CompletedProcess(command, 0, "original help output")

        with mock.patch.object(sdk, "install", side_effect=self.sdk_fixture), \
                mock.patch.object(bootstrap.subprocess, "run", side_effect=initialize):
            result = self.install(["sdk"])
        self.assertFalse(result["complete"])
        pins = json.loads((ROOT / "config/android-sdk-packages.lock.json").read_text())
        receipt = self.tools / "receipts/sdk.json"
        bound = bootstrap.reusable(self.tools / "sdk", receipt, pins)
        self.assertTrue(any(row["path"].endswith("/.knownPackages") for row in bound["files"]))
        (self.tools / "sdk/.knownPackages").write_bytes(b"subsequent unexpected metadata")
        with self.assertRaisesRegex(ValueError, "byte closure"):
            bootstrap.reusable(self.tools / "sdk", receipt, pins)

    def test_engine_only_probe_needs_no_sdk_or_jdk_initialization(self):
        engine = self.tools / "engine"
        engine.mkdir()
        (engine / "godot").write_bytes(b"explicit engine-only control fixture")
        fixture = {"original": self.pins["godot_engine"], "files": bootstrap.file_manifest(engine)}
        with mock.patch.object(bootstrap, "install_component", return_value=fixture), \
                mock.patch.object(sdk, "install") as sdk_installer, \
                mock.patch.object(bootstrap.subprocess, "run") as native:
            result = self.install(["engine"])
        self.assertEqual(set(result["tools"]), {"engine"})
        self.assertFalse(result["complete"])
        sdk_installer.assert_not_called()
        native.assert_not_called()


if __name__ == "__main__":
    unittest.main()
