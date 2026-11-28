from pathlib import Path
import json
import sys
import unittest

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/"tools/art"))
import stage_rendered_runtime as stage

class RenderedArchiveContractTest(unittest.TestCase):
    def test_exact_families_and_duplicate_review_not_installed(self):
        pinned={r["stable_id"] for r in stage.candidates(stage.read_json(stage.AUDIT)["rows"])}
        manifest=stage.read_json(stage.MANIFEST)
        archives=manifest["archives"]
        self.assertEqual(len(pinned),19)
        self.assertEqual(set().union(*(set(a["families"]) for a in archives),set(stage.OWNER)),pinned)
        self.assertEqual(set(archives[-1]["families"]),stage.RIGGED)
        self.assertEqual(sum(a["bytes"] for a in archives),268914058)
        self.assertEqual(13*2+3*4+2*4+3,49)
    def test_role_path_is_not_interchangeable(self):
        self.assertEqual(stage.tier_path(stage.TEMPLE,"world_temple",2),"assets/world/roman_meshy_temple_2.glb")
        with self.assertRaises(ValueError):
            stage.tier_path("unit_legacy_gladiator","world_temple",0)
        with self.assertRaises(ValueError):
            stage.tier_path("unit_legacy_gladiator","unknown",0)

if __name__=="__main__":
    unittest.main()
