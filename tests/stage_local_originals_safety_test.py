"""Regression tests for isolated, pinned youth publication; synthetic bytes only."""
from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("stage_youth", ROOT / "tools/integration/stage_local_originals.py")
STAGE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(STAGE)


class YouthSafetyTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.work = Path(temporary.name)
        self.root = self.work / "root"
        self.root.mkdir()
        self.prebuilt = self.work / "prebuilt"
        self.prebuilt.mkdir()
        self.a, self.b = STAGE.OUTPUTS[:2]
        self.data = {self.a: b"expected first", self.b: b"expected second"}
        self.pins = {k: hashlib.sha256(v).hexdigest() for k, v in self.data.items()}
        for name, value in (("ROOT", self.root), ("OUTPUTS", list(self.data)), ("PINNED_OUTPUTS", self.pins)):
            p = patch.object(STAGE, name, value)
            p.start()
            self.addCleanup(p.stop)
        for name, value in (("tracked", False), ("ignored", True)):
            p = patch.object(STAGE, name, return_value=value)
            p.start()
            self.addCleanup(p.stop)
        self.paths = {}
        for item, data in self.data.items():
            dest = self.root / item
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(b"old-" + data)
            source = self.prebuilt / dest.name
            source.write_bytes(data)
            self.paths[item] = source

    def old_unchanged(self):
        for item, data in self.data.items():
            self.assertEqual((self.root / item).read_bytes(), b"old-" + data)

    def manifest(self, items=None):
        items = list(self.paths) if items is None else items
        (self.prebuilt / "SHA256SUMS").write_text("".join(
            self.pins[k] + "  " + self.paths[k].name + "\n" for k in items), encoding="utf-8")

    def test_bad_second_candidate_leaves_first_unchanged(self):
        self.paths[self.b].write_bytes(b"corrupt")
        with self.assertRaisesRegex(ValueError, "Unpinned candidate"):
            STAGE.publish_verified(self.paths)
        self.old_unchanged()

    def test_successful_verified_batch(self):
        STAGE.publish_verified(self.paths)
        for item, data in self.data.items():
            self.assertEqual((self.root / item).read_bytes(), data)

    def test_prebuilt_manifest_late_corruption_does_not_publish(self):
        self.manifest()
        self.paths[self.b].write_bytes(b"corrupt")
        with self.assertRaisesRegex(ValueError, "Unpinned candidate"):
            STAGE.copy_prebuilt(self.prebuilt)
        self.old_unchanged()

    def test_duplicate_prebuilt_rows_rejected(self):
        self.manifest([self.a, self.a])
        with self.assertRaisesRegex(SystemExit, "duplicate"):
            STAGE.copy_prebuilt(self.prebuilt)
        self.old_unchanged()

    def test_prebuilt_escape_rejected(self):
        (self.prebuilt / "SHA256SUMS").write_text(self.pins[self.a] + "  ../outside.glb\n")
        with self.assertRaisesRegex(ValueError, "escapes"):
            STAGE.copy_prebuilt(self.prebuilt)
        self.old_unchanged()

    def test_source_symlink_rejected(self):
        source = self.paths[self.a]
        source.rename(self.work / "original")
        source.symlink_to(self.work / "original")
        self.manifest()
        with self.assertRaisesRegex(ValueError, "escapes|Symlink"):
            STAGE.copy_prebuilt(self.prebuilt)
        self.old_unchanged()

    def test_destination_symlink_rejected(self):
        target = self.root / self.b
        target.rename(self.work / "previous")
        target.symlink_to(self.work / "previous")
        with self.assertRaisesRegex(ValueError, "escapes|Symlink"):
            STAGE.publish_verified(self.paths)
        self.assertEqual((self.root / self.a).read_bytes(), b"old-" + self.data[self.a])
        self.assertEqual((self.work / "previous").read_bytes(), b"old-" + self.data[self.b])

    def test_failed_second_replace_restores_first(self):
        original = STAGE.os.replace
        count = 0
        def fail_second(src, dest):
            nonlocal count
            count += 1
            if count == 2:
                raise OSError("synthetic failure")
            return original(src, dest)
        with patch.object(STAGE.os, "replace", side_effect=fail_second):
            with self.assertRaisesRegex(OSError, "synthetic failure"):
                STAGE.publish_verified(self.paths)
        self.old_unchanged()

    def test_tracked_destination_rejected_before_publication(self):
        with patch.object(STAGE, "tracked", side_effect=lambda item: item == self.b):
            with self.assertRaisesRegex(SystemExit, "Refusing"):
                STAGE.publish_verified(self.paths)
        self.old_unchanged()

    def test_inventory_measures_actual_animation_count(self):
        doc = {"animations": [{"name": "idle"}, {"name": "march"}],
               "skins": [{"joints": list(range(35))}]}
        raw = json.dumps(doc).encode()
        raw += b" " * ((-len(raw)) % 4)
        blob = struct.pack("<4sIIII", b"glTF", 2, 20 + len(raw), len(raw), 0x4E4F534A) + raw
        target = self.root / self.a
        target.write_bytes(blob)
        row = STAGE.output_inventory(self.root)[self.a]
        self.assertEqual(row["animation_names"], ["idle", "march"])
        self.assertEqual(row["skin_joint_counts"], [35])
        self.assertFalse(row["matches_pin"])

    def test_missing_and_wrong_outputs_distinguished(self):
        (self.root / self.b).unlink()
        rows = STAGE.output_inventory(self.root)
        self.assertTrue(rows[self.a]["present"])
        self.assertFalse(rows[self.a]["matches_pin"])
        self.assertFalse(rows[self.b]["present"])
        self.assertEqual(STAGE.verify_outputs(self.root), [self.a, self.b])

if __name__ == "__main__":
    unittest.main()
