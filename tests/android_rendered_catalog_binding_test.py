"""Regression for exact staged identity/LOD binding, independent of Godot and private assets."""
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import verify_rendered_apk_assets as gate


class RenderedCatalogBindingTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.project = Path(self.temp.name)
        self.review_path = self.project / "assets/meshy/recovery_catalog.json"
        self.city_path = self.project / "assets/world/city_catalog.json"
        self.catalog = {"format": "imperathen-meshy-recovery-catalog", "families": []}
        self.city = {"families": []}
        self.receipt = {"requested": 19, "staged": 19, "runtime_glbs": 49, "assets": []}
        for role, count, levels in (("static_review", 13, 2), ("animated_candidate", 3, 4),
                                    ("owner_story", 2, 4), ("world_temple", 1, 3)):
            for i in range(count):
                stable_id = "building_roman_imperial_temple" if role == "world_temple" else f"{role}_{i}"
                row = {"stable_id": stable_id, "task_id": "task_" + stable_id, "role": role, "tiers": []}
                tiers = []
                for level in range(levels):
                    relative = (f"assets/world/roman_meshy_temple_{level}.glb" if role == "world_temple" else
                                f"assets/meshy/{'recovery' if role == 'static_review' else 'characters'}/{stable_id}_{level}.glb")
                    data = relative.encode()
                    path = self.project / relative
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(data)
                    row["tiers"].append({"level": level, "path": relative, "bytes": len(data),
                                         "sha256": hashlib.sha256(data).hexdigest()})
                    tiers.append({"level": level, "path": "res://" + relative})
                self.receipt["assets"].append(row)
                if role == "static_review":
                    self.catalog["families"].append({"id": "recovered_" + stable_id,
                        "source_task_id": row["task_id"], "category": "source_review",
                        "rig_status": "review_only_not_an_npc", "tiers": tiers})
                elif role != "world_temple":
                    self.city["families"].append({"id": "meshy/characters/" + stable_id,
                        "category": "models", "tiers": tiers})
        self.write_catalogs()

    def write_catalogs(self):
        for obj, path, key in ((self.catalog, self.review_path, "catalog_sha256"),
                               (self.city, self.city_path, "city_catalog_sha256")):
            path.write_text(json.dumps(obj), encoding="utf-8")
            self.receipt[key] = hashlib.sha256(path.read_bytes()).hexdigest()

    def test_exact_binding(self):
        gate.verify_staged_derivatives(self.project, self.receipt, self.catalog)

    def test_same_valid_bytes_but_swapped_review_families(self):
        a, b = self.catalog["families"][:2]
        a["tiers"], b["tiers"] = b["tiers"], a["tiers"]
        self.write_catalogs()
        with self.assertRaisesRegex(ValueError, "Review catalogue binding mismatch"):
            gate.verify_staged_derivatives(self.project, self.receipt, self.catalog)

    def test_city_lod_swap_with_recomputed_hash(self):
        tiers = self.city["families"][0]["tiers"]
        tiers[0]["path"], tiers[1]["path"] = tiers[1]["path"], tiers[0]["path"]
        self.write_catalogs()
        with self.assertRaisesRegex(ValueError, "Runtime city catalogue binding mismatch"):
            gate.verify_staged_derivatives(self.project, self.receipt, self.catalog)

    def test_review_family_cannot_claim_runtime_rig(self):
        self.catalog["families"][0]["rig_status"] = "animated"
        self.write_catalogs()
        with self.assertRaisesRegex(ValueError, "Review catalogue binding mismatch"):
            gate.verify_staged_derivatives(self.project, self.receipt, self.catalog)

    def test_duplicate_identity_rejected(self):
        self.receipt["assets"][1]["stable_id"] = self.receipt["assets"][0]["stable_id"]
        with self.assertRaisesRegex(ValueError, "duplicate stable family"):
            gate.verify_staged_derivatives(self.project, self.receipt, self.catalog)

    def test_receipt_path_cannot_claim_another_family(self):
        self.receipt["assets"][0]["tiers"][0]["path"] = self.receipt["assets"][1]["tiers"][0]["path"]
        with self.assertRaisesRegex(ValueError, "Derivative path does not match"):
            gate.verify_staged_derivatives(self.project, self.receipt, self.catalog)

    def test_missing_city_family_rejected(self):
        self.city["families"].pop()
        self.write_catalogs()
        with self.assertRaisesRegex(ValueError, "Runtime city catalogue binding mismatch"):
            gate.verify_staged_derivatives(self.project, self.receipt, self.catalog)


if __name__ == "__main__":
    unittest.main()
