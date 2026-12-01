import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools" / "integration"))
from authoring_review import inventory, review_mapping, review_bvh, sha

BVH = b'''HIERARCHY
ROOT Hips
{
 OFFSET 0 90 0
 CHANNELS 6 Xposition Yposition Zposition Zrotation Xrotation Yrotation
 JOINT Head
 {
  OFFSET 0 50 0
  CHANNELS 3 Zrotation Xrotation Yrotation
  End Site
  {
   OFFSET 0 10 0
  }
 }
}
MOTION
Frames: 3
Frame Time: 0.0166666667
0 90 0 0 0 0 0 0 0
0 90 10 0 0 0 5 0 0
0 90 20 0 0 0 0 0 0
'''


class ReviewTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.doc = {"schema_version": 1, "mission": "I-01", "steps": [{"id": "water"}, {"id": "return"}],
                    "bridges": [{"id": "route"}], "slice": {"steps": {"choice": {"options": [{"id": "yes"}, {"id": "no"}]}}}}
        self.write("index.json", {"schema_version": 1, "order": ["I-01"]})
        self.write("I-01.json", self.doc)
        self.targets = inventory(self.root)
        self.source = b'{"Objects":[{"Properties":{"Id":"0x123"}}]}'
        self.mapping = {"source_sha256": sha(self.source), "save_order_sha256": self.targets["save_order_sha256"],
                        "target_files_sha256": self.targets["files_sha256"],
                        "bindings": [{"source_id": "0x123", "id_pointer": "/Objects/0/Properties/Id", "target": "I-01/step/water"}]}

    def write(self, name, value):
        (self.root / name).write_text(json.dumps(value), encoding="utf-8")

    def test_inventory(self):
        self.assertEqual(self.targets["indexed_steps"], ["water", "return"])
        self.assertEqual([x["save_index"] for x in self.targets["targets"]], [0, 1, None, None])
        self.assertEqual(self.targets["targets"][-1]["choices"], ["yes", "no"])

    def test_mapping(self):
        result = review_mapping(self.source, self.mapping, self.targets)
        self.assertEqual(result["verified_bindings"][0]["save_index"], 0)
        self.assertFalse(result["runtime_approved"])
        self.assertFalse(result["conditions_verified"])

    def test_unknown_target(self):
        self.mapping["bindings"][0]["target"] = "I-01/step/not_present"
        with self.assertRaises(ValueError):
            review_mapping(self.source, self.mapping, self.targets)

    def test_source_id_mismatch(self):
        self.mapping["bindings"][0]["source_id"] = "0x124"
        with self.assertRaises(ValueError):
            review_mapping(self.source, self.mapping, self.targets)

    def test_source_hash_mismatch(self):
        with self.assertRaises(ValueError):
            review_mapping(self.source + b" ", self.mapping, self.targets)

    def test_reordered_save(self):
        self.doc["steps"].reverse()
        self.write("I-01.json", self.doc)
        with self.assertRaises(ValueError):
            review_mapping(self.source, self.mapping, inventory(self.root))

    def test_changed_target_bytes(self):
        self.doc["steps"][0]["text"] = "changed"
        self.write("I-01.json", self.doc)
        with self.assertRaises(ValueError):
            review_mapping(self.source, self.mapping, inventory(self.root))

    def test_duplicate_mapping(self):
        self.mapping["bindings"].append(copy.deepcopy(self.mapping["bindings"][0]))
        with self.assertRaises(ValueError):
            review_mapping(self.source, self.mapping, self.targets)

    def test_duplicate_index(self):
        self.doc["steps"].append({"id": "water"})
        self.write("I-01.json", self.doc)
        with self.assertRaises(ValueError):
            inventory(self.root)

    def test_bvh_motion(self):
        report = review_bvh(BVH, 0.01)
        self.assertEqual(report["frames"], 3)
        self.assertAlmostEqual(report["fps"], 60, places=6)
        self.assertAlmostEqual(report["root_path_m"], 0.2)
        self.assertEqual(report["varying_rotation_channels"], 1)
        self.assertFalse(report["foot_contacts_verified"])
        self.assertFalse(report["runtime_approved"])

    def test_bvh_short_frame(self):
        with self.assertRaises(ValueError):
            review_bvh(BVH.replace(b"0 90 20 0 0 0 0 0 0", b"0 90 20"), 0.01)

    def test_bvh_nan(self):
        with self.assertRaises(ValueError):
            review_bvh(BVH.replace(b"0 90 20", b"nan 90 20"), 0.01)

    def test_bvh_static_rotation(self):
        with self.assertRaises(ValueError):
            review_bvh(BVH.replace(b"0 0 0 5 0 0", b"0 0 0 0 0 0"), 0.01)

    def test_bvh_duplicate_channels(self):
        with self.assertRaises(ValueError):
            review_bvh(BVH.replace(b"Zrotation Xrotation Yrotation", b"Zrotation Xrotation Xrotation"), 0.01)

    def test_bvh_invalid_scale(self):
        with self.assertRaises(ValueError):
            review_bvh(BVH, 0)


if __name__ == "__main__":
    unittest.main()
