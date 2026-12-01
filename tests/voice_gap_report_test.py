import sys
from pathlib import Path
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools" / "story"))
import voice_gap_report as report


class VoiceGapReportTest(unittest.TestCase):
    def test_every_recording_is_classified_once(self):
        data = report.report()
        self.assertEqual(len(data["recordings"]), len(report.json.loads(report.MANIFEST.read_text(encoding="utf-8"))["lines"]))
        self.assertTrue(all(r["status"] in {"bound", "stale_text", "unbound"} for r in data["recordings"]))

    def test_gaps_are_npc_lines_without_exact_recording(self):
        data = report.report()
        for gap in data["gaps"]:
            self.assertNotIn(gap["speaker_id"], report.NARRATION)
            self.assertEqual(gap["line_ids"], [])
        self.assertTrue(all(entry["line_ids"] for entry in data["covered"]))

    def test_prologue_lines_bind_to_their_recordings(self):
        bound = {r["line_id"]: r for r in report.report()["recordings"]}
        self.assertEqual(bound["I-00.i00_caesar"]["status"], "bound")
        self.assertEqual(bound["I-00.i00_labienus"]["status"], "bound")


if __name__ == "__main__":
    unittest.main()
