"""The committed Meshy clip ledger counts every library clip once and matches the code."""
import importlib.util
import json
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("meshy_clip_ledger", ROOT / "tools/art/meshy_clip_ledger.py")
ledger = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(ledger)


class MeshyClipLedgerTest(unittest.TestCase):
    def test_every_catalog_clip_has_exactly_one_classified_row(self):
        built = ledger.build()
        catalog = json.loads(ledger.CATALOG.read_text(encoding="utf-8"))["clips"]
        keys = [row["key"] for row in built["clips"]]
        self.assertEqual(sorted(keys), sorted(catalog))
        self.assertEqual(len(keys), len(set(keys)))
        self.assertNotIn("zu_sichten", built["counts"])
        self.assertEqual(sum(built["counts"].values()), len(catalog))

    def test_unusable_and_deferred_rows_name_a_reason(self):
        for row in ledger.build()["clips"]:
            if row["status"] in ("ungeeignet", "zurueckgestellt"):
                self.assertTrue(row["note"], row["key"])
            if row["status"] == "eingeplant":
                self.assertTrue(row["state"], row["key"])

    def test_committed_ledger_matches_current_code_references(self):
        built = ledger.build()
        committed = json.loads(ledger.OUT_JSON.read_text(encoding="utf-8"))
        self.assertEqual(committed, built, "Run python3 tools/art/meshy_clip_ledger.py after wiring clips")
        self.assertEqual(ledger.OUT_MD.read_text(encoding="utf-8"), ledger.markdown(built))


if __name__ == "__main__":
    unittest.main()
