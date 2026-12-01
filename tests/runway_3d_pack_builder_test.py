"""Synthetic non-Blender tests for the fail-closed Runway 3D pack builder."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("runway3d_pack_builder", ROOT / "tools/art/build_runway3d_pack.py")
BUILDER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(BUILDER)


def catalog():
    return {"assets": [
        {"id": f"asset_{i}", "task_id": f"runway-task-{i}",
         "glb_path": f"prototype/assets/runway3d/asset_{i}.glb"} for i in range(9)
    ]}


class PackBuilderTest(unittest.TestCase):
    def test_exactly_18_lod_jobs_for_nine_distinct_models(self):
        plan = BUILDER.plan(catalog())
        self.assertEqual(len(plan), 18)
        self.assertEqual(len({entry["output"] for entry in plan}), 18)
        self.assertEqual(len([x for x in plan if x["ratio"] == 0.36 and x["texture_max"] == 1024]), 9)
        self.assertEqual(len([x for x in plan if x["ratio"] == 0.12 and x["texture_max"] == 512]), 9)

    def test_repeated_source_task_id_is_not_trusted(self):
        data = catalog()
        data["assets"][5]["task_id"] = data["assets"][0]["task_id"]
        with self.assertRaises(ValueError):
            BUILDER.plan(data)

    def test_external_glb_path_is_rejected(self):
        data = catalog()
        data["assets"][0]["glb_path"] = "/tmp/outside.glb"
        with self.assertRaises(ValueError):
            BUILDER.plan(data)

    def test_missing_original_glbs_never_create_installable_pack(self):
        with tempfile.TemporaryDirectory() as td:
            base = Path(td)
            source, output = base / "sources", base / "pack"
            source.mkdir()
            fake_blender = base / "blender"
            fake_blender.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
            fake_blender.chmod(0o755)
            with self.assertRaises(FileNotFoundError):
                BUILDER.build(source, output, fake_blender)
            self.assertFalse(output.exists())

    def test_existing_destination_is_immutable(self):
        with tempfile.TemporaryDirectory() as td:
            base = Path(td)
            source, output = base / "sources", base / "pack"
            source.mkdir()
            output.mkdir()
            fake_blender = base / "blender"
            fake_blender.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
            fake_blender.chmod(0o755)
            with self.assertRaises(ValueError):
                BUILDER.build(source, output, fake_blender)


if __name__ == "__main__":
    unittest.main()
