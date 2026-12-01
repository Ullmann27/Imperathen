"""I-01 screenplay_source: original Band 1 lines are referenced without touching save data."""
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
MISSION = ROOT / "prototype/assets/story/missions/band1/I-01.json"
STEP_IDS = ["mother_morning", "fill_water", "father_morning"]
STATUSES = {"embedded", "adapted", "unbound", "review", "repeat"}


class I01ScreenplaySourceTest(unittest.TestCase):
    def setUp(self):
        self.doc = json.loads(MISSION.read_text(encoding="utf-8"))
        self.source = self.doc["screenplay_source"]

    def test_save_relevant_steps_unchanged(self):
        self.assertEqual([step["id"] for step in self.doc["steps"]], STEP_IDS)

    def test_lines_are_complete_and_unique(self):
        lines = self.source["lines"]
        self.assertEqual([line["id"] for line in lines], [f"B1.I01.L{n:02d}" for n in range(1, 11)])
        ids = {line["id"] for line in lines}
        for line in lines:
            self.assertIn(line["speaker_id"], self.source["cast"])
            self.assertTrue(line["text"].startswith("»") and line["text"].endswith("«"))
            self.assertTrue(line["subtitle"].endswith(line["text"]))
            self.assertIn(line["binding"]["status"], STATUSES)
            if line["binding"]["status"] == "repeat":
                original = next(item for item in lines if item["id"] == line["binding"]["repeat_of"])
                self.assertIn(original["id"], ids)
                self.assertEqual(original["text"], line["text"])

    def test_embedded_lines_are_verbatim_in_target(self):
        steps = {step["id"]: step for step in self.doc["steps"]}
        for line in self.source["lines"]:
            status = line["binding"]["status"]
            if status not in ("embedded", "adapted"):
                continue
            mission, kind, step_id, field = line["binding"]["target"].split("/")
            self.assertEqual((mission, kind), ("I-01", "step"))
            wording, target = line["text"].strip("»«"), steps[step_id][field]
            if status == "adapted":
                wording, target = wording.casefold(), target.casefold()
            self.assertIn(wording, target)

    def test_open_decisions_are_marked_without_changing_content(self):
        waiting = "wartet auf Entscheidung Heinz"
        lines = {line["id"]: line for line in self.source["lines"]}
        for line_id in ("B1.I01.L03", "B1.I01.L04", "B1.I01.L05", "B1.I01.L06", "B1.I01.L09"):
            self.assertEqual(lines[line_id]["binding"]["decision"], waiting)
        recordings = [r for item in self.source["open_decisions"] for r in item.get("recordings", [])]
        self.assertEqual(recordings, ["I-01.mother_morning", "I-01.fill_water.result"])
        self.assertTrue(all(item["decision"] == waiting for item in self.source["open_decisions"]))

    def test_scene_order_names_known_steps(self):
        known = set(STEP_IDS) | set(self.doc["slice"]["steps"].keys())
        for block in self.source["scene_order"]:
            for step_id in block.get("steps", []):
                self.assertIn(step_id, known)


if __name__ == "__main__":
    unittest.main()
