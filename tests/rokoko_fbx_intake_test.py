"""Synthetic header fixtures test intake only, not skeletal motion."""
import hashlib
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools" / "characters"))
from stage_rokoko_fbx import MAGIC, inspect_header, stage


def fixture(version=7400):
    layout = "<QQQB" if version >= 7500 else "<IIIB"
    offset = len(MAGIC) + 4 + struct.calcsize(layout) + 4
    return MAGIC + struct.pack("<I", version) + struct.pack(layout, offset, 0, 0, 4) + b"Test"


class IntakeTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.source = self.root / "clip.fbx"
        self.destination = self.root / "stage"
        self.data = fixture()
        self.source.write_bytes(self.data)
        self.digest = hashlib.sha256(self.data).hexdigest()

    def run_stage(self, digest=None, clip_id="walk_v01"):
        return stage(self.source, self.destination, digest or self.digest, clip_id)

    def test_roundtrip(self):
        result = self.run_stage()
        self.assertEqual(self.data, (self.destination / "source.fbx").read_bytes())
        self.assertEqual(result, json.loads((self.destination / "receipt.json").read_text()))
        self.assertFalse(result["animation_verified"])
        self.assertFalse(result["runtime_approved"])
        self.assertFalse(result["provider_provenance_verified"])

    def test_64_bit_header(self):
        self.assertEqual(7500, inspect_header(fixture(7500)))

    def test_checksum_mismatch(self):
        with self.assertRaises(ValueError):
            self.run_stage("0" * 64)
        self.assertFalse(self.destination.exists())

    def test_fake_file(self):
        self.source.write_bytes(b"<html>Login required</html>")
        with self.assertRaises(ValueError):
            self.run_stage(hashlib.sha256(self.source.read_bytes()).hexdigest())
        self.assertFalse(self.destination.exists())

    def test_invalid_bounds(self):
        bad = bytearray(self.data)
        struct.pack_into("<I", bad, len(MAGIC) + 4, len(bad) + 1)
        with self.assertRaises(ValueError):
            inspect_header(bad)

    def test_no_overwrite(self):
        self.destination.mkdir()
        sentinel = self.destination / "keep.txt"
        sentinel.write_text("keep")
        with self.assertRaises(FileExistsError):
            self.run_stage()
        self.assertEqual("keep", sentinel.read_text())

    def test_no_symlink(self):
        real = self.root / "real.fbx"
        self.source.rename(real)
        self.source.symlink_to(real)
        with self.assertRaises(ValueError):
            self.run_stage()

    def test_invalid_clip_id(self):
        with self.assertRaises(ValueError):
            self.run_stage(clip_id="../escape")
        self.assertFalse(self.destination.exists())


if __name__ == "__main__":
    unittest.main()
