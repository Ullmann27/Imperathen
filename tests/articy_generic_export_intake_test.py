"""Non-mutating integration tests for exported articy:draft X narrative archives."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("articy_intake",
                                              ROOT / "tools/story/stage_articy_generic_export.py")
INTAKE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(INTAKE)


class ArticyIntakeTest(unittest.TestCase):
    def test_valid_segmented_generic_export_without_quest_mutation(self):
        with tempfile.TemporaryDirectory() as td:
            base = Path(td)
            source, out = base / "source.zip", base / "staging"
            with zipfile.ZipFile(source, "w") as archive:
                archive.writestr("packages/dialogue.json",
                                 json.dumps({"node": "fake-authoring-object", "lines": ["one", "two"]}))
                archive.writestr("packages/characters.json", '[{"id": "person_a"}]')
                archive.writestr("assets/portrait.png", b"\x89PNG\r\n\x1a\n")
            receipt = INTAKE.audit(source, out)
            self.assertEqual(receipt["package_count"], 2)
            self.assertFalse(receipt["gameplay_merged"])
            self.assertFalse(receipt["savegame_compatible"])
            self.assertFalse(receipt["branch_conditions_verified"])
            self.assertTrue((out / "package_0001.json").is_file())
            self.assertFalse((out / "portrait.png").exists())
            with self.assertRaises(ValueError):
                INTAKE.audit(source, out)

    def test_unsafe_archive_paths_rejected(self):
        for dangerous in ("../escape.json", "/absolute.json", "x\\y.json", "C:/bad.json"):
            with self.subTest(dangerous=dangerous), tempfile.TemporaryDirectory() as td:
                root = Path(td)
                source = root / "narrative.zip"
                with zipfile.ZipFile(source, "w") as z:
                    z.writestr(dangerous, '{"id":"x"}')
                with self.assertRaises(ValueError):
                    INTAKE.audit(source, root / "out")
                self.assertFalse((root / "out").exists())

    def test_ambiguous_json_rejected_before_staging(self):
        invalid = [b'{"id":"one","id":"two"}', b'{"value":NaN}',
                   b"not-json", b"[]", b"{}"]
        for document in invalid:
            with self.subTest(document=document), tempfile.TemporaryDirectory() as td:
                root = Path(td)
                p = root / "narrative.json"
                p.write_bytes(document)
                with self.assertRaises(ValueError):
                    INTAKE.audit(p, root / "out")
                self.assertFalse((root / "out").exists())

    def test_valid_direct_json_staged_without_interpretation(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            p = root / "export.json"
            payload = {"Document": {"TechnicalName": "I01", "UnknownRulesetField": True}}
            p.write_text(json.dumps(payload), encoding="utf-8")
            receipt = INTAKE.audit(p, root / "out")
            self.assertEqual(receipt["package_count"], 1)
            self.assertEqual(json.loads((root / "out/package_0001.json").read_text()), payload)
            self.assertFalse(receipt["dialogue_links_verified"])

    def test_duplicate_archive_member_names_rejected(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            p = root / "duplicate.zip"
            with zipfile.ZipFile(p, "w") as z:
                z.writestr("A.json", '{"a":1}')
                z.writestr("a.JSON", '{"b":2}')
            with self.assertRaises(ValueError):
                INTAKE.audit(p, root / "out")


if __name__ == "__main__":
    unittest.main()
