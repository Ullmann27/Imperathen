"""Reject omitted or stale locomotion data in an exported APK.

These are synthetic package fixtures, not a physical Android test.
"""
from __future__ import annotations

import importlib.util
from pathlib import Path
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("shared_gait_apk_validation", ROOT / "tools/validate_android_apk.py")
VALIDATOR = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(VALIDATOR)
PROFILE = "assets/animations/shared_humanoid_gaits.json"


class SharedGaitPayloadTest(unittest.TestCase):
    def inspect(self, exported: bytes | None) -> dict:
        with tempfile.TemporaryDirectory(prefix="imperathen-gait-apk-") as temporary:
            root = Path(temporary)
            source = root / "source"
            profile = source / PROFILE
            profile.parent.mkdir(parents=True)
            profile.write_bytes(b'{"measured_gait":"current"}\n')
            package = root / "synthetic.apk"
            resources = dict(VALIDATOR.FEATURE_RESOURCE_GROUPS)["shared_humanoid_locomotion_content"]
            with zipfile.ZipFile(package, "w") as archive:
                archive.writestr("assets/project.binary", b"ECFG")
                for resource in VALIDATOR.EXPECTED_RESOURCES:
                    archive.writestr("assets/" + resource, "fixture: " + resource)
                for resource in resources:
                    if resource != PROFILE:
                        archive.writestr("assets/" + resource, "script fixture")
                if exported is not None:
                    archive.writestr("assets/" + PROFILE, exported)
            report = {"checks": []}
            VALIDATOR.inspect_zip(package, report, "arm64-v8a", source)
            return {item["id"]: item for item in report["checks"]}

    def test_exact_profile_is_hashed_and_matches(self):
        checks = self.inspect(b'{"measured_gait":"current"}\n')
        self.assertEqual(checks["shared_humanoid_locomotion_content"]["status"], "pass")
        self.assertEqual(checks["shared_humanoid_locomotion_source_match"]["status"], "pass")

    def test_missing_profile_cannot_use_an_old_apk(self):
        checks = self.inspect(None)
        self.assertEqual(checks["shared_humanoid_locomotion_content"]["status"], "fail")
        self.assertEqual(checks["shared_humanoid_locomotion_source_match"]["status"], "fail")

    def test_nonempty_but_old_profile_is_rejected(self):
        checks = self.inspect(b'{"measured_gait":"old"}\n')
        self.assertEqual(checks["shared_humanoid_locomotion_content"]["status"], "pass")
        self.assertEqual(checks["shared_humanoid_locomotion_source_match"]["status"], "fail")

    def test_every_export_preset_explicitly_includes_profile(self):
        filters = [line.split("=", 1)[1].strip('"').split(",")
                   for line in (ROOT / "prototype/export_presets.cfg").read_text().splitlines()
                   if line.startswith("include_filter=")]
        self.assertEqual(len(filters), 3)
        self.assertTrue(all(PROFILE in items for items in filters))


if __name__ == "__main__":
    unittest.main()
