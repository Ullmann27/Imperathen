"""Local synthetic regressions for lossless offline transport (not APK approval)."""
from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("pinned_transfer", ROOT / "tools/ci/pinned_archive_transfer.py")
TRANSFER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(TRANSFER)


def pin(data):
    return {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest(),
            "sha512": hashlib.sha512(data).hexdigest(), "url": "https://example.invalid/synthetic"}


class TransferTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.source = self.root / "source.bin"
        self.data = bytes(range(251)) * 17
        self.source.write_bytes(self.data)
        self.parts = self.root / "parts"
        self.output = self.root / "assembled"
        self.patch = patch.object(TRANSFER, "read_pin", side_effect=lambda component: pin(self.data))
        self.patch.start()
        self.addCleanup(self.patch.stop)

    def split(self):
        return TRANSFER.split_archive(self.source, self.parts, "engine", 700)

    def join(self):
        return TRANSFER.join_archive(self.parts, self.output, "engine")

    def test_roundtrip(self):
        report = self.split()
        self.assertEqual(len(report["parts"]), 7)
        self.assertEqual(self.join()["sha256"], pin(self.data)["sha256"])
        self.assertEqual(self.output.read_bytes(), self.data)

    def test_wrong_source_digest(self):
        self.source.write_bytes(b"x" * len(self.data))
        with self.assertRaisesRegex(ValueError, "digest differs"):
            self.split()
        self.assertFalse(self.parts.exists())

    def test_missing_part(self):
        self.split()
        (self.parts / "part-0002.bin").unlink()
        with self.assertRaisesRegex(ValueError, "Missing or unexpected"):
            self.join()
        self.assertFalse(self.output.exists())

    def test_tampered_part(self):
        self.split()
        p = self.parts / "part-0001.bin"
        p.write_bytes(b"x" * p.stat().st_size)
        with self.assertRaisesRegex(ValueError, "Part hash mismatch"):
            self.join()
        self.assertFalse(self.output.exists())

    def test_reordered_manifest(self):
        m = self.split()
        m["parts"][0], m["parts"][1] = m["parts"][1], m["parts"][0]
        (self.parts / "manifest.json").write_text(json.dumps(m))
        with self.assertRaisesRegex(ValueError, "order or metadata"):
            self.join()
        self.assertFalse(self.output.exists())

    def test_forged_manifest_pin(self):
        m = self.split()
        m["archive"]["sha256"] = "0" * 64
        (self.parts / "manifest.json").write_text(json.dumps(m))
        with self.assertRaisesRegex(ValueError, "official pin"):
            self.join()

    def test_no_overwrite(self):
        self.split()
        self.output.write_bytes(b"keep")
        with self.assertRaisesRegex(ValueError, "already exists"):
            self.join()
        self.assertEqual(self.output.read_bytes(), b"keep")

    def test_symlink_part(self):
        self.split()
        p = self.parts / "part-0001.bin"
        p.rename(self.root / "actual")
        p.symlink_to(self.root / "actual")
        with self.assertRaisesRegex(ValueError, "non-symlink"):
            self.join()

    def test_extra_file(self):
        self.split()
        (self.parts / "extra.bin").write_bytes(b"x")
        with self.assertRaisesRegex(ValueError, "unexpected part"):
            self.join()

    def test_invalid_part_limit(self):
        with self.assertRaisesRegex(ValueError, "Invalid part size"):
            TRANSFER.split_archive(self.source, self.parts, "engine", TRANSFER.PART_LIMIT + 1)

    def test_extract_android_subset_and_verify_receipt(self):
        from io import BytesIO
        apk = BytesIO()
        with zipfile.ZipFile(apk, "w") as z:
            z.writestr("AndroidManifest.xml", b"synthetic test only")
        source = self.root / "templates.tpz"
        version = json.loads(TRANSFER.LOCK.read_text())["godot_version"]
        with zipfile.ZipFile(source, "w") as z:
            for name in TRANSFER.MEMBERS:
                z.writestr("templates/" + name, version if name == "version.txt" else apk.getvalue())
            z.writestr("templates/unused_other_platform", b"not extracted")
        directory = self.root / "android"
        with patch.object(TRANSFER, "read_pin", return_value=pin(source.read_bytes())):
            receipt = TRANSFER.android_members(source, directory)
            self.assertFalse(receipt["release_approved"])
            self.assertFalse(receipt["local_installation_verified"])
            digest = TRANSFER.sha(directory / "receipt.json")
            result = TRANSFER.verify_android_members(directory, digest)
            self.assertFalse(result["original_archive_verified_locally"])
            self.assertTrue(result["subset_verified_against_independent_receipt"])
            with self.assertRaisesRegex(ValueError, "Receipt digest mismatch"):
                TRANSFER.verify_android_members(directory, "0" * 64)
            (directory / "android_debug.apk").write_bytes(b"wrong")
            with self.assertRaisesRegex(ValueError, "Subset member mismatch"):
                TRANSFER.verify_android_members(directory, digest)

    def test_missing_template_rejected(self):
        source = self.root / "templates.tpz"
        with zipfile.ZipFile(source, "w") as z:
            z.writestr("templates/version.txt", "synthetic")
        directory = self.root / "android"
        with patch.object(TRANSFER, "read_pin", return_value=pin(source.read_bytes())):
            with self.assertRaisesRegex(ValueError, "Missing or duplicate"):
                TRANSFER.android_members(source, directory)
        self.assertFalse(directory.exists())


if __name__ == "__main__":
    unittest.main()
