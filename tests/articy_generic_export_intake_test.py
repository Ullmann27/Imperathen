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

    def test_import_source_fdx_archive_rejected(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            p = root / "combined.zip"
            with zipfile.ZipFile(p, "w") as z:
                z.writestr("original/band_01.fdx", b"<FinalDraft/>")
                z.writestr("Objects.json", '{"Objects":[{"Id":"0x1"}]}')
            with self.assertRaisesRegex(ValueError, "not an articy Generic Engine export"):
                INTAKE.audit(p, root / "out")
            self.assertFalse((root / "out").exists())

    def test_direct_authoring_source_markers_rejected(self):
        samples = [{"schema": name} for name in INTAKE.require_articy_export_json.__globals__["ARTICY_IMPORT_SOURCE_SCHEMAS"]]
        samples += [{"source_only": True}, {"native_articy_project": False},
                    {"articy_native_project_created": False},
                    {"nature": "authoring_reference_not_a_native_articy_project"}]
        for doc in samples:
            with self.subTest(doc=doc), tempfile.TemporaryDirectory() as td:
                root = Path(td)
                p = root / "package.json"
                p.write_text(json.dumps(doc))
                with self.assertRaisesRegex(ValueError, "not an articy Generic Engine export"):
                    INTAKE.audit(p, root / "out")
                self.assertFalse((root / "out").exists())

    def test_desktop_preflight_and_receipts_rejected_even_without_flags(self):
        schemas = ("imperathen.desktop-source-preflight/v1", "imperathen.authoring-production-index/v1",
                   "imperathen.desktop-workspace/v1", "imperathen.desktop-export-transfer/v1")
        for schema in schemas:
            with self.subTest(schema=schema), tempfile.TemporaryDirectory() as td:
                root = Path(td)
                p = root / "package.json"
                p.write_text(json.dumps({"schema": schema, "scene_and_dialogue_ledger": []}))
                with self.assertRaisesRegex(ValueError, "not an articy Generic Engine export"):
                    INTAKE.audit(p, root / "out")
                self.assertFalse((root / "out").exists())

    def test_structural_success_does_not_verify_native_provenance(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            p = root / "package.json"
            p.write_text('{"Objects":[{"Id":"0x1"}]}')
            receipt = INTAKE.audit(p, root / "out")
            self.assertFalse(receipt["provider_provenance_verified"])
            self.assertFalse(receipt["native_export_verified"])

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
