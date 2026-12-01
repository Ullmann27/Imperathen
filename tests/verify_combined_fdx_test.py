"""Synthetic regressions for tools/story/verify_combined_fdx.py (no private text)."""

from pathlib import Path
import sys
import tempfile
import unittest
import zipfile
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/story"))
import verify_combined_fdx as tool  # noqa: E402

W = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"


def docx(path: Path, paragraphs: list[str]) -> None:
    body = "".join(f"<w:p><w:r><w:t>{escape(text)}</w:t></w:r></w:p>" for text in paragraphs)
    with zipfile.ZipFile(path, "w") as archive:
        archive.writestr("word/document.xml", f'<w:document xmlns:w="{W}"><w:body>{body}</w:body></w:document>')


def fdx(path: Path, paragraphs: list[tuple[str, str]]) -> None:
    body = "".join(f'<Paragraph Type="{kind}"><Text>{escape(text)}</Text></Paragraph>' for kind, text in paragraphs)
    path.write_text(f'<?xml version="1.0"?><FinalDraft DocumentType="Script" Version="1"><Content>{body}</Content></FinalDraft>', encoding="utf-8")


SOURCE = ["I-01 · Probe", "01 · MARCUS: „Komm mit.“", "02 · SPIELER: „Gleich.“"]
GOOD = [("Scene Heading", "I-01 · Probe"), ("Action", "Regen."), ("Character", "MARCUS"),
        ("Dialogue", "„Komm mit.“"), ("Character", "SPIELER"), ("Dialogue", "„Gleich.“")]
COUNTS = {"Scene Heading": 1, "Character": 2, "Dialogue": 2, "Action": 1}


class VerifyCombinedFdxTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)
        self.source = self.dir / "band1.docx"
        docx(self.source, SOURCE)

    def tearDown(self):
        self.tmp.cleanup()

    def run_with(self, paragraphs, counts=COUNTS):
        path = self.dir / "combined.fdx"
        fdx(path, paragraphs)
        return tool.verify(path, [self.source], counts)

    def test_identical_sources_match(self):
        report = self.run_with(GOOD)
        self.assertEqual(report["status"], "match", report["findings"])
        self.assertEqual(report["dialogue_lines_matched_exactly"], 2)

    def test_changed_line_is_reported_without_text(self):
        changed = list(GOOD)
        changed[5] = ("Dialogue", "„Später.“")
        report = self.run_with(changed)
        self.assertEqual(report["status"], "mismatch")
        self.assertEqual(report["findings"][0]["code"], "line_text_mismatch")
        self.assertNotIn("Später", str(report))

    def test_swapped_speaker_and_wrong_count_fail(self):
        swapped = list(GOOD)
        swapped[2], swapped[4] = ("Character", "SPIELER"), ("Character", "MARCUS")
        codes = {f["code"] for f in self.run_with(swapped, dict(COUNTS, Action=2))["findings"]}
        self.assertEqual(codes, {"speaker_sequence_mismatch", "count_mismatch"})

    def test_missing_scene_in_fdx_is_reported(self):
        docx(self.source, SOURCE + ["I-02 · Zweite", "01 · MARCUS: „Ja.“"])
        codes = [f["code"] for f in self.run_with(GOOD)["findings"]]
        self.assertIn("docx_mission_missing_in_fdx", codes)

    def test_entity_declarations_are_refused(self):
        path = self.dir / "evil.fdx"
        path.write_text('<?xml version="1.0"?><!DOCTYPE x [<!ENTITY a "b">]><FinalDraft><Content/></FinalDraft>')
        with self.assertRaises(ValueError):
            tool.verify(path, [self.source], COUNTS)


if __name__ == "__main__":
    unittest.main()
