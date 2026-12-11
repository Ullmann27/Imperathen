"""Regression of source-only FDX parity without any private script contents."""
from copy import deepcopy
import io
import json
from pathlib import Path
import sys
import unittest
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools" / "integration"))
import desktop_source_preflight as CHECK


def fdx(*parts: tuple[str, str]) -> bytes:
    body = "".join(f'<Paragraph Type="{kind}"><Text>{text}</Text></Paragraph>' for kind, text in parts)
    return f'<FinalDraft DocumentType="Script"><Content>{body}</Content></FinalDraft>'.encode()


class DesktopPreflightTest(unittest.TestCase):
    def setUp(self) -> None:
        steps = ["first", "second"]
        self.targets = {
            "schema": CHECK.TARGET_SCHEMA, "mission_order": ["I-01"], "indexed_steps": steps,
            "save_order_sha256": CHECK.digest(json.dumps(steps, separators=(",", ":")).encode()),
            "files_sha256": {"index.json": "a" * 64, "I-01.json": "b" * 64},
            "targets": [{"key": "I-01/step/first", "save_index": 0, "choices": ["help", "decline"]},
                        {"key": "I-01/step/second", "save_index": 1, "choices": []},
                        {"key": "I-01/bridge/elsewhere", "save_index": None, "choices": []}],
        }
        self.timeline = {"missions": [{"id": "I-01"}, {"id": "II-01"}]}
        self.ids = {"I-01", "II-01"}

    def test_exact_fdx_dialogue_and_parenthetical(self) -> None:
        scenes, count = CHECK.parse_fdx(fdx(("Action", "Intro"), ("Scene Heading", "I-01 · Scene"),
            ("Character", "ROLE"), ("Parenthetical", "(quiet)"), ("Dialogue", "  A &amp; B  ")))
        self.assertEqual(count, 5)
        self.assertEqual(scenes[0].dialogue, [CHECK.FdxLine("ROLE", "  A & B  ", "quiet")])

    def test_duplicate_fdx_scene_rejected(self) -> None:
        with self.assertRaisesRegex(ValueError, "Duplicate FDX scene ID"):
            CHECK.parse_fdx(fdx(("Scene Heading", "I-01 · First"), ("Scene Heading", "I-01 · Duplicate")))

    def test_fdx_dialogue_requires_speaker(self) -> None:
        with self.assertRaisesRegex(ValueError, "has no valid Character"):
            CHECK.parse_fdx(fdx(("Scene Heading", "I-01 · Scene"), ("Dialogue", "Line without a speaker")))

    def test_fdx_speaker_cannot_leak_to_next_scene(self) -> None:
        with self.assertRaisesRegex(ValueError, "orphaned speaker"):
            CHECK.parse_fdx(fdx(("Scene Heading", "I-01 · Scene"), ("Character", "ROLE"),
                               ("Scene Heading", "I-02 · Next"), ("Dialogue", "Line")))

    def test_fdx_external_entities_never_parsed(self) -> None:
        sample = b'<!DOCTYPE FinalDraft [<!ELEMENT FinalDraft ANY>]><FinalDraft DocumentType="Script" />'
        with self.assertRaisesRegex(ValueError, "DTD or entities"):
            CHECK.parse_fdx(sample)

    def test_docx_preserves_block_order_and_run_spacing(self) -> None:
        document = f'<w:document xmlns:w="{CHECK.WORD_NS[1:-1]}"><w:body><w:p><w:r><w:t xml:space="preserve">A </w:t><w:tab/><w:t>B</w:t><w:br w:type="page"/><w:br/><w:noBreakHyphen/></w:r><w:hyperlink><w:r><w:t>C</w:t></w:r></w:hyperlink></w:p><w:tbl><w:tr><w:tc><w:p><w:r><w:t>table</w:t></w:r></w:p></w:tc></w:tr></w:tbl><w:p/></w:body></w:document>'
        buffer = io.BytesIO()
        with zipfile.ZipFile(buffer, "w") as archive:
            archive.writestr("word/document.xml", document)
        self.assertEqual(CHECK.docx_paragraphs(buffer.getvalue()), ["A \tB\n-C", ""])

    def test_json_duplicate_keys_rejected(self) -> None:
        with self.assertRaisesRegex(ValueError, "Duplicate JSON key"):
            CHECK.json_object(b'{"schema":"source","schema":"other"}')

    def test_existing_save_and_choices_are_separate(self) -> None:
        result = CHECK.verify_runtime(self.targets, self.timeline, self.ids)
        self.assertEqual(result["stable_save_steps"], 2)
        self.assertEqual(result["runtime_choices"], 2)
        self.assertIsNone(result["missions"]["I-01"][2]["save_index"])

    def test_swap_save_indexes_rejected(self) -> None:
        changed = deepcopy(self.targets)
        changed["targets"][0]["save_index"], changed["targets"][1]["save_index"] = 1, 0
        with self.assertRaisesRegex(ValueError, "Save order changed"):
            CHECK.verify_runtime(changed, self.timeline, self.ids)

    def test_optional_edge_cannot_occupy_persistent_index(self) -> None:
        changed = deepcopy(self.targets)
        changed["targets"][2]["save_index"] = 2
        with self.assertRaisesRegex(ValueError, "Optional path"):
            CHECK.verify_runtime(changed, self.timeline, self.ids)

    def test_timeline_drift_rejected(self) -> None:
        with self.assertRaisesRegex(ValueError, "campaign timeline"):
            CHECK.verify_runtime(self.targets, self.timeline, {"I-01", "II-02"})

    def test_duplicate_choices_rejected(self) -> None:
        changed = deepcopy(self.targets)
        changed["targets"][0]["choices"] = ["help", "help"]
        with self.assertRaisesRegex(ValueError, "Duplicate target or choices"):
            CHECK.verify_runtime(changed, self.timeline, self.ids)


if __name__ == "__main__":
    unittest.main()
