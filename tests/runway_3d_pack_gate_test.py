"""Synthetic, explicitly non-visual regression of the Runway 3D APK gate."""
from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path
import struct
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("runway_pack_gate", ROOT / "tools/ci/runway_3d_pack_gate.py")
GATE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(GATE)


def mesh_bytes(triangle_count: int) -> bytes:
    count = triangle_count * 3
    coords = struct.pack("<" + str(count * 3) + "f",
                         *(float(k % 7) for k in range(count * 3)))
    image = b"\x89PNG\r\n\x1a\n" + b"\x00" * 24
    binary = coords + image
    model = {
        "asset": {"version": "2.0"},
        "buffers": [{"byteLength": len(binary)}],
        "bufferViews": [
            {"buffer": 0, "byteOffset": 0, "byteLength": len(coords)},
            {"buffer": 0, "byteOffset": len(coords), "byteLength": len(image)}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "material": 0}]}],
        "accessors": [{"bufferView": 0, "componentType": 5126, "type": "VEC3", "count": count}],
        "materials": [{"pbrMetallicRoughness": {"baseColorTexture": {"index": 0}}}],
        "textures": [{"source": 0}],
        "images": [{"bufferView": 1, "mimeType": "image/png"}],
    }
    encoded = json.dumps(model).encode("utf-8")
    encoded += b" " * (-len(encoded) % 4)
    return (struct.pack("<4sII", b"glTF", 2, 20 + len(encoded) + 8 + len(binary))
            + struct.pack("<I4s", len(encoded), b"JSON") + encoded
            + struct.pack("<I4s", len(binary), b"BIN\x00") + binary)


class PackGateTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        folder = self.root / "prototype/assets/runway3d"
        folder.mkdir(parents=True)
        profiles = self.root / "prototype/assets/quality_profiles.json"
        profiles.write_text(json.dumps({"profiles": {p: {} for p in
            ("low", "balanced", "high", "very_high")}}), encoding="utf-8")
        catalog = []
        sources = []
        self.originals = []
        for ordinal in range(9):
            slug = f"asset_{ordinal}"
            task_id = f"runway-task-{ordinal}"
            path = folder / f"{slug}.glb"
            path.write_bytes(mesh_bytes(12))
            (folder / f"{slug}_lod1.glb").write_bytes(mesh_bytes(6))
            (folder / f"{slug}_lod2.glb").write_bytes(mesh_bytes(3))
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            catalog.append({"id": slug, "task_id": task_id, "source_triangles": 12,
                            "glb_path": f"prototype/assets/runway3d/{slug}.glb"})
            sources.append({"id": slug, "runway_task_id": task_id,
                            "sha256": digest, "triangles": 12})
            self.originals.append(path)
        self.registry = self.root / "registry.json"
        self.receipt = self.root / "receipt.json"
        self.registry.write_text(json.dumps({"assets": catalog}), encoding="utf-8")
        self.receipt.write_text(json.dumps({"assets": sources}), encoding="utf-8")

    def tearDown(self):
        self.temp.cleanup()

    def test_exact_nine_real_glb_lods_can_pass_without_false_game_claims(self):
        proof = GATE.audit(self.root, self.registry, self.receipt)
        self.assertTrue(proof["asset_bytes_verified"], proof["errors"])
        self.assertEqual(proof["complete_3d_models"], 9)
        self.assertFalse(proof["world_placement_verified"])
        self.assertFalse(proof["collider_navmesh_verified"])
        self.assertFalse(proof["visual_fold7_verified"])
        self.assertFalse(proof["apk_export_verified"])

    def test_missing_lod_fails_closed(self):
        self.originals[0].with_name("asset_0_lod1.glb").unlink()
        proof = GATE.audit(self.root, self.registry, self.receipt)
        self.assertFalse(proof["asset_bytes_verified"])
        self.assertTrue(any("missing" in err for err in proof["errors"]))

    def test_changed_original_fails_source_hash(self):
        self.originals[0].write_bytes(mesh_bytes(15))
        proof = GATE.audit(self.root, self.registry, self.receipt)
        self.assertFalse(proof["asset_bytes_verified"])
        self.assertTrue(any("source" in err or "original" in err for err in proof["errors"]))

    def test_duplicate_lod_and_wrong_source_task_fail(self):
        level = self.originals[0].with_name("asset_0_lod1.glb")
        level.write_bytes(self.originals[0].read_bytes())
        sources = json.loads(self.receipt.read_text(encoding="utf-8"))
        sources["assets"][1]["runway_task_id"] = "different"
        self.receipt.write_text(json.dumps(sources), encoding="utf-8")
        proof = GATE.audit(self.root, self.registry, self.receipt)
        self.assertFalse(proof["asset_bytes_verified"])
        self.assertTrue(any("task ID" in err for err in proof["errors"]))
        self.assertTrue(any("LOD" in err for err in proof["errors"]))


if __name__ == "__main__":
    unittest.main()
