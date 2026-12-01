"""Synthetic contract tests for the fail-closed Runway GLB intake."""
from __future__ import annotations
import importlib.util
import json
from pathlib import Path
import struct
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("runway3d_intake", ROOT / "tools/integration/stage_runway_3d.py")
INTAKE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(INTAKE)

def glb(*, external_texture=False, omit_bin=False):
    # Synthetic glTF 2.0 fixture with an embedded vertex buffer and image.
    vertices = struct.pack("<18f", *(float(i % 3) for i in range(18)))
    pixels = b"\\x89PNG\\r\\n\\x1a\\n"
    blob = vertices + pixels
    data = {"asset": {"version": "2.0"}, "buffers": [{"byteLength": len(blob)}],
            "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": len(vertices)},
                            {"buffer": 0, "byteOffset": len(vertices), "byteLength": len(pixels)}],
            "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "material": 0}]}],
            "accessors": [{"bufferView": 0, "componentType": 5126, "type": "VEC3", "count": 6}],
            "materials": [{"pbrMetallicRoughness": {"baseColorTexture": {"index": 0}}}],
            "textures": [{"source": 0}],
            "images": [{"uri": "https://example.invalid/texture.png"}] if external_texture
                      else [{"bufferView": 1, "mimeType": "image/png"}]}
    encoded = json.dumps(data).encode()
    encoded += b" " * (-len(encoded) % 4)
    binchunk = b"" if omit_bin else struct.pack("<I4s", len(blob), b"BIN\\x00") + blob
    length = 20 + len(encoded) + len(binchunk)
    return struct.pack("<4sII", b"glTF", 2, length) + struct.pack(
        "<I4s", len(encoded), b"JSON") + encoded + binchunk

class Runway3DIntakeTest(unittest.TestCase):
    def test_valid_glb_reports_real_triangle_count(self):
        with tempfile.TemporaryDirectory() as td:
            p = Path(td) / "one.glb"
            p.write_bytes(glb())
            observed = INTAKE.inspect(p)
            self.assertEqual(observed["triangles"], 2)
            self.assertEqual(observed["materials"], 1)
            self.assertEqual(len(observed["sha256"]), 64)

    def test_corrupt_and_externally_textured_inputs_rejected(self):
        with tempfile.TemporaryDirectory() as td:
            p = Path(td) / "bad.glb"
            p.write_bytes(glb()[:-1])
            with self.assertRaises(ValueError):
                INTAKE.inspect(p)
            p.write_bytes(glb(external_texture=True))
            with self.assertRaises(ValueError):
                INTAKE.inspect(p)
            p.write_bytes(glb(omit_bin=True))
            with self.assertRaises(ValueError):
                INTAKE.inspect(p)

    def test_nine_asset_copy_readback_and_no_game_acceptance(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            src, target = root / "incoming", root / "staging"
            src.mkdir()
            entries = []
            for i in range(9):
                name = f"asset_{i}"
                entries.append({"id": name, "task_id": f"runway-{i}"})
                (src / f"{name}.glb").write_bytes(glb())
            manifest = root / "catalog.json"
            manifest.write_text(json.dumps({"assets": entries}), encoding="utf-8")
            receipt = INTAKE.stage(manifest, src, target)
            self.assertEqual(len(receipt["assets"]), 9)
            self.assertFalse(receipt["android_apk_verified"])
            self.assertFalse(receipt["game_integration_verified"])
            self.assertTrue((target / "receipt.json").is_file())
            with self.assertRaises(ValueError):
                INTAKE.stage(manifest, src, target)

    def test_missing_original_is_fail_closed(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            src, dst = root / "original", root / "stage"
            src.mkdir()
            manifest = root / "catalog.json"
            manifest.write_text(json.dumps({"assets": [
                {"id": f"asset_{i}", "task_id": str(i)} for i in range(9)
            ]}), encoding="utf-8")
            with self.assertRaises(FileNotFoundError):
                INTAKE.stage(manifest, src, dst)
            self.assertFalse(dst.exists())

if __name__ == "__main__":
    unittest.main()
