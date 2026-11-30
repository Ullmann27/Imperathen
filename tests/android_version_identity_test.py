"""A successful export cannot promote a stale or undecoded Android version."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import build_android_prototype as builder


class AndroidVersionIdentityTests(unittest.TestCase):
    def setUp(self):
        self.expected = {"version_code": 2026113001, "version_name": "0.8.0-cloud-20261130.1"}
        self.manifest = {"version_code": "2026113001", "version_name": self.expected["version_name"]}

    def test_exact_compiled_version_accepts_integer_or_sdk_decimal_text(self):
        for value in (2026113001, "2026113001"):
            builder.verify_version_identity(self.expected, {"manifest": {**self.manifest, "version_code": value}})

    def test_old_build_or_other_name_blocks_promotion(self):
        for changed in ({"version_code": "8"}, {"version_name": "old"}, {"version_code": "02026113001"}):
            with self.subTest(changed=changed), self.assertRaises(builder.BuildError):
                builder.verify_version_identity(self.expected, {"manifest": {**self.manifest, **changed}})

    def test_missing_undecoded_or_boolean_version_fails_closed(self):
        for actual in ({}, None, [], {"version_code": True, "version_name": self.expected["version_name"]}):
            with self.subTest(actual=actual), self.assertRaises(builder.BuildError):
                builder.verify_version_identity(self.expected, {"manifest": actual})

    def test_invalid_source_build_number_is_never_inferred(self):
        for value in (0, -1, True, "2026113001", 2100000001, None):
            with self.subTest(value=value), self.assertRaises(builder.BuildError):
                builder.verify_version_identity({**self.expected, "version_code": value}, {"manifest": self.manifest})


if __name__ == "__main__":
    unittest.main()
