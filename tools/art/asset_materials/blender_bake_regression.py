"""Real Blender/Cycles regression for bake_pbr.py; run with --output NEW_DIR."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import sys
import unittest

import bpy
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_pbr import bake, parser
from prepare_pbr import digest
from inspect_meshy_glb import _parse_glb


def fixture(path: Path, mode: str = "valid") -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    mesh = bpy.data.meshes.new("LowMesh")
    low_vertices = [(-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0)]
    low_faces = [(0, 1, 2, 3)]
    if mode == "tiny_island":
        low_vertices += [(9, -1, 0), (11, -1, 0), (11, 1, 0), (9, 1, 0)]
        low_faces.append((4, 5, 6, 7))
    mesh.from_pydata(low_vertices, [], low_faces)
    mesh.update()
    low = bpy.data.objects.new("Low", mesh)
    scene.collection.objects.link(low)
    grip = bpy.data.objects.new("SOCKET_RIGHT_HAND", None)
    scene.collection.objects.link(grip)
    grip.parent = low
    grip.location = (.12, -.18, .04)
    private_mesh = mesh.copy()
    unrelated = bpy.data.objects.new("UNRELATED_PRIVATE_SOURCE_MUST_NOT_EXPORT", private_mesh)
    scene.collection.objects.link(unrelated)
    unrelated.location = (4, 3, 0)
    bpy.context.view_layer.update()
    keep_world = low.matrix_world.copy()
    low.parent = unrelated
    low.matrix_world = keep_world
    bpy.context.view_layer.update()
    if mode == "multiple_uv":
        mesh.uv_layers.new(name="NotTheBakeUV")
    uv = mesh.uv_layers.new(name="BakeUV")
    for loop in mesh.loops:
        co = mesh.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = (.05 + .45 * (co.x + 1), .05 + .45 * (co.y + 1))
    if mode == "tiny_island":
        tiny_uvs = ((.98, .02), (.9801, .02), (.9801, .0201), (.98, .0201))
        for loop, value in zip(mesh.polygons[1].loop_indices, tiny_uvs):
            uv.data[loop].uv = value
    if mode == "invalid_uv":
        for value in uv.data:
            value.uv = (.5, .5)
    if mode == "morph":
        low.shape_key_add(name="Basis")
        low.shape_key_add(name="Protected_Smile")
    size = 33
    vertices, faces = [], []
    for y in range(size):
        for x in range(size):
            px, py = (x / (size - 1) - .5) * 2.6, (y / (size - 1) - .5) * 2.6
            height = .018 * math.sin(px * 13) * math.cos(py * 9)
            vertices.append((px, py, height))
    for y in range(size - 1):
        for x in range(size - 1):
            first = y * size + x
            faces.append((first, first + 1, first + size + 1, first + size))
    high_mesh = bpy.data.meshes.new("HighMesh")
    high_mesh.from_pydata(vertices, [], faces)
    high_mesh.update()
    high = bpy.data.objects.new("High", high_mesh)
    scene.collection.objects.link(high)
    if mode == "miss":
        high.location.z = 3.0
    for name, color, roughness, metal in (
        ("PatinatedBronze", (.35, .07, .03, 1), .28, .90),
        ("PaintedPlaster", (.02, .08, .32, 1), .82, .0),
    ):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metal
        high_mesh.materials.append(mat)
    if mode == "object_slots":
        for slot in high.material_slots:
            effective = slot.material.copy()
            slot.link = "OBJECT"
            slot.material = effective
            # DATA materials deliberately differ, so a mistaken source choice
            # cannot pass merely because the fixture looked identical.
        for material in high_mesh.materials:
            material.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (0, 1, 0, 1)
    unsupported = {"transmission": ("Transmission Weight", 1.0),
                   "coat": ("Coat Weight", .4), "emission": ("Emission Strength", 2.0),
                   "subsurface": ("Subsurface Weight", .2), "specular": ("Specular IOR Level", .2)}
    if mode in unsupported:
        socket, value = unsupported[mode]
        high_mesh.materials[0].node_tree.nodes.get("Principled BSDF").inputs[socket].default_value = value
    for face in high_mesh.polygons:
        face.material_index = 0 if face.center.x < 0 else 1
        face.use_smooth = True
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True)


class BakeRegression(unittest.TestCase):
    output: Path
    records: dict = {}

    def arguments(self, mode: str):
        source = self.output / (mode + ".blend")
        fixture(source, mode)
        args = parser().parse_args([
            "--input", str(source), "--low", "Low", "--high", "High",
            "--asset-id", "bake_fixture_01", "--output", str(self.output / (mode + "_baked")),
            "--source", "Original analytic regression geometry; not a production art asset",
            "--license", "Project owner rights", "--size", "128", "--samples", "4",
            "--margin", "4", "--threads", "4",
        ])
        if mode == "multiple_uv":
            args.uv = "BakeUV"
        return args

    def test_real_projection_pbr_export_and_source_preservation(self):
        args = self.arguments("valid")
        original = digest(args.input)
        report = bake(args)
        self.assertEqual(digest(args.input), original)
        self.assertTrue(report["original_unchanged"])
        self.assertGreater(report["projection"]["target_texels"], 10000)
        self.assertEqual(report["projection"]["missed_texels"], 0)
        albedo = np.asarray(Image.open(args.output / "albedo.png"))
        normal = np.asarray(Image.open(args.output / "normal.png"))
        orm = np.asarray(Image.open(args.output / "orm.png"))
        self.assertGreater(int(albedo[64, 32, 0]), 150)
        self.assertLess(int(albedo[64, 32, 2]), 60)
        self.assertGreater(int(albedo[64, 96, 2]), 145)
        self.assertLess(int(albedo[64, 96, 0]), 50)
        self.assertAlmostEqual(int(orm[64, 32, 1]), round(.28 * 255), delta=2)
        self.assertAlmostEqual(int(orm[64, 96, 1]), round(.82 * 255), delta=2)
        self.assertAlmostEqual(int(orm[64, 32, 2]), round(.9 * 255), delta=2)
        self.assertEqual(int(orm[64, 96, 2]), 0)
        self.assertGreater(int(np.ptp(normal[15:-15, 15:-15, 0])), 10)
        self.assertTrue(report["glb"]["orm_shared_image"])
        self.assertEqual(report["preserved_markers"], ["SOCKET_RIGHT_HAND"])
        self.assertEqual(set(bpy.data.objects.keys()), {"Low", "SOCKET_RIGHT_HAND"})
        self.assertAlmostEqual(bpy.data.objects["SOCKET_RIGHT_HAND"].location.x, .12, places=6)
        self.assertEqual(report["glb"]["primitives"], report["glb"]["primitives_with_tangents"])
        exported_doc, _ = _parse_glb(args.output / "bake_fixture_01.glb")
        self.assertEqual({node["name"] for node in exported_doc["nodes"]}, {"Low", "SOCKET_RIGHT_HAND"})
        for name, value in report["files"].items():
            self.assertEqual(digest(args.output / name), value["sha256"])
        self.records["valid_projection"] = report
        with self.assertRaises(ValueError):
            bake(args)
        self.assertEqual(digest(args.input), original)

    def test_disjoint_projection_is_rejected_without_output(self):
        args = self.arguments("miss")
        original = digest(args.input)
        with self.assertRaisesRegex(RuntimeError, "Projection rejected"):
            bake(args)
        self.assertFalse(args.output.exists())
        self.assertEqual(digest(args.input), original)
        self.records["missing_projection_rejected"] = True

    def test_invalid_atlas_is_rejected_without_bake(self):
        args = self.arguments("invalid_uv")
        with self.assertRaisesRegex(ValueError, "UV atlas rejected"):
            bake(args)
        self.assertFalse(args.output.exists())
        self.records["invalid_uv_rejected"] = True

    def test_morph_target_is_never_flattened(self):
        args = self.arguments("morph")
        original = digest(args.input)
        with self.assertRaisesRegex(ValueError, "skinned or shape-key"):
            bake(args)
        self.assertEqual(digest(args.input), original)
        self.assertFalse(args.output.exists())
        self.records["shape_key_source_protected"] = True

    def test_unrasterized_unprojected_face_is_rejected(self):
        args = self.arguments("tiny_island")
        original = digest(args.input)
        with self.assertRaisesRegex(ValueError, "UV texel coverage rejected"):
            bake(args)
        self.assertFalse(args.output.exists())
        self.assertEqual(digest(args.input), original)
        self.records["unrasterized_low_face_rejected"] = True

    def test_unsupported_shading_is_rejected_explicitly(self):
        for mode in ("transmission", "coat", "emission", "subsurface", "specular"):
            with self.subTest(mode=mode):
                args = self.arguments(mode)
                original = digest(args.input)
                with self.assertRaisesRegex(ValueError, "unsupported Principled input"):
                    bake(args)
                self.assertFalse(args.output.exists())
                self.assertEqual(digest(args.input), original)
        self.records["unrepresented_material_features_rejected"] = True

    def test_object_linked_materials_use_effective_surface(self):
        args = self.arguments("object_slots")
        original = digest(args.input)
        report = bake(args)
        albedo = np.asarray(Image.open(args.output / "albedo.png"))
        orm = np.asarray(Image.open(args.output / "orm.png"))
        self.assertGreater(int(albedo[64, 32, 0]), 150)
        self.assertLess(int(albedo[64, 32, 1]), 90)
        self.assertGreater(int(albedo[64, 96, 2]), 145)
        self.assertAlmostEqual(int(orm[64, 32, 2]), round(.9 * 255), delta=2)
        self.assertEqual(report["projection"]["missed_texels"], 0)
        self.assertEqual(digest(args.input), original)
        self.records["object_linked_materials_preserved"] = True

    def test_selected_uv_is_the_only_exported_atlas(self):
        args = self.arguments("multiple_uv")
        report = bake(args)
        self.assertEqual(report["uv"]["uv_layer"], "BakeUV")
        self.assertEqual(list(bpy.data.objects["Low"].data.uv_layers.keys()), ["BakeUV"])
        doc, _ = _parse_glb(args.output / "bake_fixture_01.glb")
        for mesh in doc["meshes"]:
            for primitive in mesh["primitives"]:
                self.assertIn("TEXCOORD_0", primitive["attributes"])
                self.assertNotIn("TEXCOORD_1", primitive["attributes"])
        self.records["chosen_uv_exported_consistently"] = True


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--output", type=Path, required=True)
    opts = cli.parse_args(sys.argv[sys.argv.index("--") + 1:])
    opts.output.mkdir(parents=True, exist_ok=False)
    BakeRegression.output = opts.output
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(BakeRegression))
    (opts.output / "regression.json").write_text(json.dumps({
        "blender_version": bpy.app.version_string, "tests": result.testsRun,
        "failures": len(result.failures), "errors": len(result.errors),
        "records": BakeRegression.records,
    }, indent=2) + "\n")
    if not result.wasSuccessful():
        raise RuntimeError("Real Cycles regression failed")
    print("CYCLES_PBR_REGRESSION_PASS tests=" + str(result.testsRun))
