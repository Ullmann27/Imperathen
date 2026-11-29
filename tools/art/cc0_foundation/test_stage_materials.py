from __future__ import annotations
import json
from pathlib import Path
import tempfile
import unittest
import numpy as np
from PIL import Image
import stage_materials as stage


class SourceAdapterTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)

    def tearDown(self):
        self.temporary.cleanup()

    def source_manifest(self) -> Path:
        files = []
        for role in stage.ROLES:
            path = self.root / f"{role}.png"
            if role == "base_color":
                Image.new("RGB", (256, 256), (128, 64, 32)).save(path)
            elif role == "normal":
                Image.new("RGB", (256, 256), (128, 128, 255)).save(path)
            else:
                Image.fromarray(np.tile(np.linspace(0, 65535, 256, dtype=np.uint16), (256, 1))).save(path)
            files.append({"asset_id": "test_surface", "role": role, "relative_path": path.name,
                "source_page": "https://polyhaven.com/a/test_surface", "physical_width_m": 2.0,
                "license": "CC0-1.0", "downloaded": True, "normal_convention": "OpenGL +Y" if role == "normal" else None,
                "colorspace": "sRGB" if role == "base_color" else "Non-Color", "bytes": path.stat().st_size, "sha256": stage.sha256(path)})
        path = self.root / "manifest.json"
        path.write_text(json.dumps({"schema_version": 1, "files": files}))
        return path

    def test_16bit_roughness_retains_range(self):
        manifest = self.source_manifest()
        output = self.root / "runtime"
        stage.stage(manifest, output, 128, "test_surface")
        with Image.open(output / "test_surface/orm.png") as image:
            channels = np.asarray(image)
        self.assertTrue(np.all(channels[:, :, 0] == 255))
        self.assertTrue(np.all(channels[:, :, 2] == 0))
        self.assertLess(channels[64, 16, 1], 50)
        self.assertGreater(channels[64, 110, 1], 200)
        self.assertTrue(115 < channels[64, 64, 1] < 140)
        report = json.loads((output / "test_surface/manifest.json").read_text())
        self.assertTrue(report["originals_unchanged"])
        self.assertEqual(report["transforms"]["roughness"]["input_bit_depth"], 16)
        with self.assertRaises(FileExistsError):
            stage.stage(manifest, output, 128, "test_surface")

    def test_albedo_downsample_is_linear_light(self):
        pattern = (np.indices((256, 256)).sum(axis=0) % 2 * 255).astype(np.uint8)
        path, output = self.root / "checker.png", self.root / "small.png"
        Image.fromarray(np.stack([pattern] * 3, axis=2)).save(path)
        stage.normalize_source(path, output, "base_color", 128)
        with Image.open(output) as image:
            red = image.getpixel((64, 64))[0]
        self.assertTrue(186 <= red <= 189)

    def test_tampered_source_rejected_before_output(self):
        manifest = self.source_manifest()
        (self.root / "base_color.png").write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "hash/length"):
            stage.stage(manifest, self.root / "output", 128, "test_surface")
        self.assertFalse((self.root / "output").exists())

    def test_data_gamma_mislabel_rejected(self):
        manifest = self.source_manifest()
        content = json.loads(manifest.read_text())
        content["files"][2]["colorspace"] = "sRGB"
        manifest.write_text(json.dumps(content))
        with self.assertRaisesRegex(ValueError, "Non-Color"):
            stage.collect_materials(manifest)

    def test_near_opaque_alpha_recorded_significant_alpha_rejected(self):
        path, output = self.root / "normal.png", self.root / "small.png"
        Image.new("RGBA", (128, 128), (127, 128, 255, 250)).save(path)
        report = stage.normalize_source(path, output, "normal", 128)
        self.assertEqual(report["source_alpha_range"], [250, 250])
        Image.new("RGBA", (128, 128), (127, 128, 255, 128)).save(path)
        with self.assertRaisesRegex(ValueError, "transparency"):
            stage.normalize_source(path, output, "normal", 128)


if __name__ == "__main__":
    unittest.main()
