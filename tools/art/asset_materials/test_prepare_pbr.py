import json
from pathlib import Path
import tempfile
import unittest

import numpy as np
from PIL import Image
from prepare_pbr import blend_seams, normal_map, parser, prepare, digest, pack_orm


class MaterialTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        y, x = np.indices((128, 128))
        self.albedo = self.root / "input.png"
        Image.fromarray(np.stack((2*x, 2*y, (x+y)%256), -1).astype(np.uint8)).save(self.albedo)
        self.output = self.root / "result"
        self.args = ["--albedo", str(self.albedo), "--output", str(self.output), "--source", "synthetic test", "--license", "original"]

    def tearDown(self):
        self.tmp.cleanup()

    def run_prepare(self, *extra):
        return prepare(parser().parse_args(self.args + list(extra)))

    def test_exact_edges_and_untouched_interior(self):
        a = np.random.default_rng(42).random((128,128,3)).astype(np.float32)
        b = blend_seams(a, 16)
        np.testing.assert_array_equal(b[0], b[-1])
        np.testing.assert_array_equal(b[:,0], b[:,-1])
        np.testing.assert_array_equal(b[16:-16,16:-16], a[16:-16,16:-16])

    def test_flat_normal(self):
        n = normal_map(np.zeros((128,128), dtype=np.float32), .003)
        np.testing.assert_array_equal(n, np.broadcast_to([.5,.5,1.], n.shape))

    def test_normal_unit_length(self):
        a = np.random.default_rng(9).random((128,128)).astype(np.float32)
        n = normal_map(a, .003) * 2 - 1
        np.testing.assert_allclose(np.linalg.norm(n,axis=2), 1., atol=2e-7)

    def test_orm_and_provenance(self):
        before = digest(self.albedo)
        report = self.run_prepare("--roughness", ".6", "--metallic", ".2")
        a = np.asarray(Image.open(self.output/"orm.png"))
        np.testing.assert_array_equal(a, np.broadcast_to([255,153,51],a.shape))
        self.assertEqual(report["ao_source"], "neutral_white_not_baked")
        self.assertEqual(report["edge_error_albedo_after"], 0)
        self.assertEqual(digest(self.albedo), before)
        for entry in report["files"].values():
            self.assertEqual(digest(self.output/entry["file"]), entry["sha256"])
        self.assertEqual(json.loads((self.output/"manifest.json").read_text()), report)

    def test_supplied_ao(self):
        p = self.root/"ao.png"
        Image.new("L",(128,128),64).save(p)
        self.run_prepare("--ao",str(p))
        self.assertTrue(np.all(np.asarray(Image.open(self.output/"orm.png"))[:,:,0]==64))

    def test_inference_is_labeled(self):
        r = self.run_prepare("--infer-relief","--infer-roughness")
        self.assertEqual(r["normal_source"],"albedo_luma_heuristic")
        self.assertEqual(r["roughness_source"],"albedo_heuristic")
        self.assertGreater(np.ptp(np.asarray(Image.open(self.output/"normal.png"))[:,:,0]),0)

    def test_no_overwrite(self):
        self.run_prepare()
        before = digest(self.output/"albedo.png")
        with self.assertRaises(FileExistsError): self.run_prepare()
        self.assertEqual(before,digest(self.output/"albedo.png"))

    def test_reject_mismatch(self):
        p = self.root/"ao.png"
        Image.new("L",(256,256),64).save(p)
        with self.assertRaises(ValueError): self.run_prepare("--ao",str(p))
        self.assertFalse(self.output.exists())

    def test_reject_colored_data(self):
        with self.assertRaises(ValueError): self.run_prepare("--ao",str(self.albedo))
        self.assertFalse(self.output.exists())

    def test_reject_transparency(self):
        Image.new("RGBA",(128,128),(0,0,0,100)).save(self.albedo)
        with self.assertRaises(ValueError): self.run_prepare()
        self.assertFalse(self.output.exists())

    def test_reject_nan(self):
        with self.assertRaises(ValueError): self.run_prepare("--roughness","nan")
        self.assertFalse(self.output.exists())

    def test_reject_conflicting_inference(self):
        with self.assertRaises(ValueError): self.run_prepare("--height",str(self.albedo),"--infer-relief")
        self.assertFalse(self.output.exists())

    def test_preserve_authored_normal_instead_of_flattening(self):
        path = self.root / "authored_normal.png"
        Image.new("RGB", (128, 128), (128, 204, 230)).save(path)
        report = self.run_prepare("--normal-map", str(path), "--seam-width", "0")
        normal = np.asarray(Image.open(self.output / "normal.png"))
        self.assertGreater(int(normal[40, 40, 1]), 200)
        self.assertEqual(report["normal_source"], "supplied_normal_map")
        self.assertEqual(report["input_sha256"]["normal"], digest(path))

    def test_directx_normal_green_is_converted_once(self):
        path = self.root / "directx_normal.png"
        Image.new("RGB", (128, 128), (128, 51, 230)).save(path)
        self.run_prepare("--normal-map", str(path), "--normal-convention", "directx")
        normal = np.asarray(Image.open(self.output / "normal.png"))
        self.assertGreater(int(normal[40, 40, 1]), 200)

    def test_reject_conflicting_normal_inputs(self):
        with self.assertRaises(ValueError):
            self.run_prepare("--normal-map", str(self.albedo), "--infer-relief")
        self.assertFalse(self.output.exists())

    def test_reject_invalid_normal_and_dimension(self):
        path = self.root / "invalid_normal.png"
        Image.new("RGB", (128, 128), (128, 128, 128)).save(path)
        with self.assertRaises(ValueError):
            self.run_prepare("--normal-map", str(path))
        Image.new("RGB", (256, 256), (128, 128, 255)).save(path)
        with self.assertRaises(ValueError):
            self.run_prepare("--normal-map", str(path))
        self.assertFalse(self.output.exists())

    def test_orm_rejects_nonfinite_or_incompatible_maps(self):
        a = np.ones((4, 4), dtype=np.float32)
        with self.assertRaises(ValueError): pack_orm(a, a * np.nan, a)
        with self.assertRaises(ValueError): pack_orm(a, a * 2, a)
        with self.assertRaises(ValueError): pack_orm(a, a[:2], a)

    def test_ao_never_multiplies_albedo(self):
        self.run_prepare("--seam-width", "0")
        before = np.asarray(Image.open(self.output / "albedo.png")).copy()
        self.output = self.root / "with_ao"
        self.args[self.args.index("--output") + 1] = str(self.output)
        ao = self.root / "dark_ao.png"
        Image.new("L", (128, 128), 10).save(ao)
        self.run_prepare("--ao", str(ao), "--seam-width", "0")
        np.testing.assert_array_equal(before, np.asarray(Image.open(self.output / "albedo.png")))


if __name__ == "__main__": unittest.main()
