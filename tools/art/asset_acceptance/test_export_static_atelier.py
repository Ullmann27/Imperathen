from concurrent.futures import ThreadPoolExecutor
from copy import deepcopy
import hashlib
import importlib.util
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest

ART = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ART))
from export_static_atelier import apply_layout, encode_glb, export_asset, production_document, write_new
from validate_visual_assets import InvalidAsset, read_glb


def fixture() -> tuple[dict, bytes]:
    binary = struct.pack("<9f", 0, 0, 0, 1, 0, 0, 0, 1, 1)
    binary += struct.pack("<9f", *([0, 1, 0] * 3))
    binary += struct.pack("<3H", 0, 1, 2) + b"\0\0"
    document = {
        "asset": {"version": "2.0"}, "scene": 0,
        "extensionsUsed": ["KHR_lights_punctual"],
        "extensionsRequired": ["KHR_lights_punctual"],
        "extensions": {"KHR_lights_punctual": {"lights": [{"type": "point"}]}},
        "cameras": [{"type": "perspective", "perspective": {"yfov": 0.7, "znear": 0.1}}],
        "nodes": [
            {"name": "CAM_Studio", "camera": 0, "extras": {"hf_id": "studio-only"}},
            {"name": "Asset", "mesh": 0, "translation": [2, 0, 3]},
            {"name": "LGT_Studio", "extensions": {"KHR_lights_punctual": {"light": 0}}},
            {"name": "Handle_Grip", "translation": [2.1, 0.7, 3.0]},
        ],
        "scenes": [{"nodes": [0, 1, 2, 3]}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1}, "indices": 2}]}],
        "buffers": [{"byteLength": len(binary)}],
        "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": 36},
                        {"buffer": 0, "byteOffset": 36, "byteLength": 36},
                        {"buffer": 0, "byteOffset": 72, "byteLength": 6}],
        "accessors": [{"bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3", "min": [0, 0, 0], "max": [1, 1, 1]},
                      {"bufferView": 1, "componentType": 5126, "count": 3, "type": "VEC3"},
                      {"bufferView": 2, "componentType": 5123, "count": 3, "type": "SCALAR"}],
    }
    return document, binary


class StaticAtelierTests(unittest.TestCase):
    def test_studio_removed_and_marker_retained(self):
        source, _ = fixture()
        before = deepcopy(source)
        result, receipt = production_document(source)
        self.assertEqual([n["name"] for n in result["nodes"]], ["Asset", "Handle_Grip"])
        self.assertEqual(result["scenes"][0]["nodes"], [0, 1])
        self.assertNotIn("cameras", result)
        self.assertNotIn("extensions", result)
        self.assertEqual(receipt["removed_camera_components"], 1)
        self.assertEqual(receipt["removed_light_components"], 1)
        self.assertEqual(source, before)

    def test_parent_transform_and_children_survive(self):
        source, _ = fixture()
        source["nodes"][0].update({"children": [1, 2, 3], "translation": [10, 3, -2], "rotation": [0, 0.6, 0, 0.8]})
        source["scenes"][0]["nodes"] = [0]
        result, _ = production_document(source)
        parent = result["nodes"][0]
        self.assertEqual(parent["translation"], [10, 3, -2])
        self.assertEqual(parent["rotation"], [0, 0.6, 0, 0.8])
        self.assertEqual(parent["children"], [1, 2])
        self.assertNotIn("camera", parent)

    def test_studio_component_with_mesh_preserves_mesh(self):
        source, _ = fixture()
        source["nodes"][0]["mesh"] = 0
        result, _ = production_document(source)
        self.assertEqual(result["nodes"][0]["mesh"], 0)
        self.assertNotIn("camera", result["nodes"][0])

    def test_semantic_metadata_is_not_discarded(self):
        source, _ = fixture()
        source["nodes"][0]["extras"]["role"] = "SyncMarker3D"
        result, _ = production_document(source)
        self.assertEqual(result["nodes"][0]["extras"]["role"], "SyncMarker3D")

    def test_multiple_scenes_get_the_same_index_remap(self):
        source, _ = fixture()
        source["scenes"].append({"nodes": [1, 3]})
        result, _ = production_document(source)
        self.assertEqual(result["scenes"][0]["nodes"], [0, 1])
        self.assertEqual(result["scenes"][1]["nodes"], [0, 1])

    def test_cleanup_is_idempotent(self):
        source, _ = fixture()
        first, _ = production_document(source)
        second, receipt = production_document(first)
        self.assertEqual(first, second)
        self.assertEqual(receipt["removed_nodes"], [])

    def test_reject_animated_and_skinned_scene(self):
        for key in ("animations", "skins"):
            with self.subTest(key=key):
                source, _ = fixture()
                source[key] = [{}]
                with self.assertRaises(InvalidAsset):
                    production_document(source)

    def test_reject_unknown_optional_extension(self):
        source, _ = fixture()
        source["extensionsUsed"].append("EXT_arbitrary_node_references")
        with self.assertRaises(InvalidAsset):
            production_document(source)

    def test_reject_malformed_indices(self):
        for invalid in (True, -1, 99, "1"):
            with self.subTest(index=invalid):
                source, _ = fixture()
                source["nodes"][0]["children"] = [invalid]
                with self.assertRaises(InvalidAsset):
                    production_document(source)

    def test_binary_and_source_unchanged_after_real_export(self):
        document, binary = fixture()
        original = encode_glb(document, binary)
        with tempfile.TemporaryDirectory() as folder:
            source, output = Path(folder) / "source.glb", Path(folder) / "production.glb"
            source.write_bytes(original)
            report = export_asset(source, output)
            decoded, exported_bin, _ = read_glb(output.read_bytes())
            self.assertEqual(exported_bin, binary)
            self.assertEqual(source.read_bytes(), original)
            self.assertEqual(decoded["meshes"], document["meshes"])
            self.assertEqual(report["static_inspection"]["triangles_with_scene_instances"], 1)
            self.assertEqual(report["source_sha256"], hashlib.sha256(original).hexdigest())
            before = output.read_bytes()
            with self.assertRaises(FileExistsError):
                export_asset(source, output)
            self.assertEqual(output.read_bytes(), before)

    def test_broken_source_never_publishes_output(self):
        with tempfile.TemporaryDirectory() as folder:
            source, output = Path(folder) / "bad.glb", Path(folder) / "production.glb"
            source.write_bytes(b"glTF")
            with self.assertRaises(InvalidAsset):
                export_asset(source, output)
            self.assertFalse(output.exists())

    def test_exclusive_publication_handles_two_writers(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder) / "output.glb"

            def publish(data):
                try:
                    write_new(output, data)
                    return True
                except FileExistsError:
                    return False

            with ThreadPoolExecutor(max_workers=2) as pool:
                results = list(pool.map(publish, [b"A" * 1024, b"B" * 1024]))
            self.assertEqual(results.count(True), 1)
            self.assertIn(output.read_bytes(), [b"A" * 1024, b"B" * 1024])
            self.assertEqual(list(Path(folder).glob(".atelier-*")), [])

    def test_dangling_symlink_destination_is_not_replaced(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder) / "output.glb"
            target = Path(folder) / "missing.glb"
            output.symlink_to(target)
            with self.assertRaises(FileExistsError):
                write_new(output, b"candidate")
            self.assertTrue(output.is_symlink())
            self.assertFalse(target.exists())

    def test_layout_is_exact_source_bound(self):
        source, _ = fixture()
        document, _ = production_document(source)
        patch = {"source_sha256": "expected", "translations": [{"node": "Asset", "delta_m_gltf": [0.2, 0, -0.9]}]}
        with self.assertRaises(InvalidAsset):
            apply_layout(document, patch, "different")
        receipt = apply_layout(document, patch, "expected")
        self.assertEqual(document["nodes"][0]["translation"], [2.2, 0, 2.1])
        self.assertEqual(receipt[0]["from_m_gltf"], [2, 0, 3])
        self.assertEqual(document["nodes"][1]["name"], "Handle_Grip")

    def test_bad_layout_does_not_partially_apply(self):
        source, _ = fixture()
        document, _ = production_document(source)
        before = deepcopy(document)
        patch = {"source_sha256": "source", "translations": [
            {"node": "Asset", "delta_m_gltf": [0.2, 0, -0.9]},
            {"node": "Missing", "delta_m_gltf": [0, 0, 1]},
        ]}
        with self.assertRaises(InvalidAsset):
            apply_layout(document, patch, "source")
        self.assertEqual(document, before)

    def test_layout_rejects_nonfinite_offsets(self):
        source, _ = fixture()
        document, _ = production_document(source)
        patch = {"source_sha256": "source", "translations": [{"node": "Asset", "delta_m_gltf": [0, float("nan"), 0]}]}
        with self.assertRaises(InvalidAsset):
            apply_layout(document, patch, "source")

    def test_zero_exit_with_engine_error_is_a_failure(self):
        spec = importlib.util.spec_from_file_location("asset_gate_runner", Path(__file__).with_name("run.py"))
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as folder:
            result = module.run_stage([sys.executable, "-c", "print('ERROR: test engine failure'); print('ASSET_ENGINE_PASS')"], Path(folder) / "engine.log", 10)
            self.assertFalse(result["passed"])
            self.assertEqual(result["returncode"], 0)
            self.assertEqual(result["engine_error_markers"], 1)

    def test_colored_engine_error_is_not_a_false_pass(self):
        spec = importlib.util.spec_from_file_location("asset_gate_runner_colored", Path(__file__).with_name("run.py"))
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as folder:
            result = module.run_stage([sys.executable, "-c", "print('\\x1b[91mERROR: colored failure\\x1b[0m')"], Path(folder) / "engine.log", 10)
            self.assertFalse(result["passed"])
            self.assertEqual(result["engine_error_markers"], 1)


if __name__ == "__main__":
    unittest.main()
