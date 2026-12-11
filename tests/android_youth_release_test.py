"""Offline checks for tools/characters/verify_youth_release.py and its APK wiring.

Owner decision of 11.12.2026: the APK workflow uses the boy of archive pin
b79405f4 only if model, rig and detail levels match the released boy, with no
stand-in and no credentials; anything missing stops the job. Small synthetic
GLB files stand in for the boy here, so every failure path runs without the
real models.
"""
from __future__ import annotations

import importlib.util
import json
import struct
import tempfile
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("verify_youth_release", ROOT / "tools/characters/verify_youth_release.py")
verify_youth_release = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(verify_youth_release)
FAMILY = verify_youth_release.FAMILY
PIN = "b79405f4a886c5ec20aabf6e380f8275a1cac758"
STAGE_STEP = "Stage the commissioned combat cast from the approved public figure archive"
VERIFY_STEP = "Stop unless the staged Meshy boy is the released boy"


def glb(joints: list[str], vertices: int, shape_keys: int = 0, matrix_seed: float = 1.0) -> bytes:
    """A minimal glTF 2.0 binary with one skinned mesh."""
    binary = b"".join(struct.pack("<16f", *([matrix_seed] + [0.0] * 15)) for _ in joints)
    binary += bytes(12 * vertices) + bytes(2 * vertices)
    nodes = [{"name": name, "children": [index + 1] if index + 1 < len(joints) else []} for index, name in enumerate(joints)]
    nodes.append({"name": "Mesh", "mesh": 0, "skin": 0})
    primitive = {"attributes": {"POSITION": 1, "JOINTS_0": 1, "WEIGHTS_0": 1}, "indices": 2}
    if shape_keys:
        primitive["targets"] = [{"POSITION": 1} for _ in range(shape_keys)]
    gltf = {
        "asset": {"version": "2.0"},
        "nodes": nodes,
        "skins": [{"joints": list(range(len(joints))), "inverseBindMatrices": 0}],
        "meshes": [{"primitives": [primitive]}],
        "accessors": [{"bufferView": 0, "count": len(joints), "componentType": 5126, "type": "MAT4"},
                      {"bufferView": 1, "count": vertices, "componentType": 5126, "type": "VEC3"},
                      {"bufferView": 2, "count": vertices, "componentType": 5123, "type": "SCALAR"}],
        "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": 64 * len(joints)},
                        {"buffer": 0, "byteOffset": 64 * len(joints), "byteLength": 12 * vertices},
                        {"buffer": 0, "byteOffset": 64 * len(joints) + 12 * vertices, "byteLength": 2 * vertices}],
        "buffers": [{"byteLength": len(binary)}],
        "animations": [{"name": "idle"}, {"name": "march"}],
        "materials": [{"name": "Meshy_story_player_youth"}],
        "images": [{"uri": "a.jpg"}],
    }
    text = json.dumps(gltf).encode()
    text += b" " * (-len(text) % 4)
    binary += b"\0" * (-len(binary) % 4)
    body = struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(binary), b"BIN\0") + binary
    return struct.pack("<4sII", b"glTF", 2, 12 + len(body)) + body


JOINTS = ["Pelvis", "Spine", "mixamorig:LeftHandThumb4"]


def release_files() -> dict[str, bytes]:
    files = {}
    for level, vertices in enumerate((40, 20, 10, 5)):
        files[f"{FAMILY}_{level}.glb"] = glb(JOINTS, vertices)
        files[f"{FAMILY}_{level}.glb.import"] = f"import {level}".encode()
        for texture in ("Image_0", "Image_1", "normal"):
            name = f"{FAMILY}_{level}_{texture}.jpg"
            files[name] = f"{level}-{texture}".encode()
            files[name + ".import"] = f"{level}-{texture}-import".encode()
    assert len(files) == 32
    return files


class TestYouthRelease(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.directory = Path(temporary.name) / "characters"
        self.directory.mkdir()
        for name, data in release_files().items():
            (self.directory / name).write_bytes(data)
        levels = []
        for level in range(4):
            signature = verify_youth_release.signature(self.directory / f"{FAMILY}_{level}.glb")
            for skin in signature["skins"]:
                del skin["joint_names"]
            levels.append(signature)
        self.reference = {
            "family": FAMILY, "archive": {"commit": PIN}, "rig": {"joints": len(JOINTS), "joint_names": JOINTS},
            "files": {path.name: verify_youth_release.digest(path) for path in sorted(self.directory.iterdir())},
            "levels": levels,
        }

    def problems(self) -> list[str]:
        return verify_youth_release.verify(self.reference, self.directory)[0]

    def test_released_boy_passes(self) -> None:
        self.assertEqual(self.problems(), [])

    def test_missing_level_stops(self) -> None:
        (self.directory / f"{FAMILY}_3.glb").unlink()
        self.assertIn(f"{FAMILY}_3.glb: missing or not a regular file", self.problems())

    def test_changed_texture_stops(self) -> None:
        (self.directory / f"{FAMILY}_1_normal.jpg").write_bytes(b"other")
        self.assertIn(f"{FAMILY}_1_normal.jpg: bytes differ from the release", self.problems())

    def test_link_instead_of_file_stops(self) -> None:
        target = self.directory / f"{FAMILY}_2_Image_0.jpg"
        copy = self.directory.parent / "elsewhere.jpg"
        copy.write_bytes(target.read_bytes())
        target.unlink()
        target.symlink_to(copy)
        self.assertIn(f"{FAMILY}_2_Image_0.jpg: missing or not a regular file", self.problems())

    def test_unreleased_face_variant_stops(self) -> None:
        # The local boy of 10.12.2026 carries five unreleased face shapes on level 0.
        (self.directory / f"{FAMILY}_0.glb").write_bytes(glb(JOINTS, 48, shape_keys=5))
        problems = self.problems()
        self.assertIn(f"{FAMILY}_0.glb: bytes differ from the release", problems)
        self.assertIn(f"{FAMILY}_0.glb: mesh differs from the release (vertices, indices, attributes or shape keys)", problems)

    def test_other_rig_stops(self) -> None:
        (self.directory / f"{FAMILY}_2.glb").write_bytes(glb(["Pelvis", "Spine", "Thumb"], 10))
        self.assertIn(f"{FAMILY}_2.glb: rig differs from the release (joint names)", self.problems())
        (self.directory / f"{FAMILY}_2.glb").write_bytes(glb(JOINTS, 10, matrix_seed=2.0))
        self.assertIn(f"{FAMILY}_2.glb: rig differs from the release (inverse bind matrices)", self.problems())

    def test_extra_file_next_to_the_boy_stops(self) -> None:
        (self.directory / f"{FAMILY}_4.glb").write_bytes(glb(JOINTS, 4))
        self.assertIn(f"{FAMILY}_4.glb: not part of the release (no other boy or variant may lie next to him)",
                      self.problems())

    def test_missing_directory_stops(self) -> None:
        problems = verify_youth_release.verify(self.reference, self.directory.parent / "absent")[0]
        self.assertTrue(any(problem.startswith("staged directory is missing") for problem in problems))

    def test_reference_must_name_the_approved_pin(self) -> None:
        self.reference["archive"]["commit"] = "0" * 40
        self.assertIn("reference pin is not the owner-approved archive pin of stage_combat_cast.py", self.problems())

    def test_tracked_reference_is_the_pinned_boy(self) -> None:
        reference = json.loads(verify_youth_release.REFERENCE.read_text(encoding="utf-8"))
        self.assertEqual(reference["archive"]["commit"], PIN)
        self.assertEqual(reference["archive"]["commit"], verify_youth_release.approved_pin())
        self.assertEqual(len(reference["files"]), 32)
        self.assertEqual(len(reference["levels"]), 4)
        self.assertEqual(reference["rig"]["joints"], 70)
        self.assertEqual(len(reference["rig"]["joint_names"]), 70)
        self.assertEqual({level["skins"][0]["inverse_bind_sha256"] for level in reference["levels"]},
                         {reference["levels"][0]["skins"][0]["inverse_bind_sha256"]})
        self.assertTrue(all(not primitive["shape_keys"] for level in reference["levels"]
                            for mesh in level["meshes"] for primitive in mesh["primitives"]))


class TestApkWiring(unittest.TestCase):
    """Both GitHub workflows that export an APK stage, verify and require the released boy."""
    WORKFLOWS = {
        "fold7-city-apk.yml": ("real-city-arm64-qa-apk", "Real Godot world and all independent release gates on one source",
                               "Build validated ARM64"),
        "fold7-unreleased-qa.yml": ("signed-independent-arm64-city",
                                    "Reject broken app functionality but keep separate release-motion finding",
                                    "Export, sign and independently validate"),
    }

    def jobs(self):
        for workflow, (job_name, gates, export) in self.WORKFLOWS.items():
            job = yaml.safe_load((ROOT / ".github/workflows" / workflow).read_text(encoding="utf-8"))["jobs"][job_name]
            names = [step.get("name") or "" for step in job["steps"]]
            runs = [str(step.get("run", "")) for step in job["steps"]]
            yield workflow, job, names, runs, gates, export

    def test_boy_is_staged_from_the_pin_and_verified_before_import(self) -> None:
        for workflow, job, names, runs, _, _ in self.jobs():
            with self.subTest(workflow=workflow):
                stage = names.index(STAGE_STEP)
                verify = names.index(VERIFY_STEP)
                self.assertIn("--with-youth", runs[stage])
                self.assertIn("--with-motions", runs[stage])
                self.assertNotIn("--commit", runs[stage])
                self.assertEqual(verify, stage + 1)
                self.assertIn("python3 tools/characters/verify_youth_release.py", runs[verify])
                self.assertIn("IMPERATHEN_REQUIRE_MESHY_YOUTH=1", runs[verify])
                self.assertNotIn("continue-on-error", job["steps"][verify])
                godot = next(index for index, run in enumerate(runs) if "--import" in run or "check_prototype.py" in run)
                self.assertLess(verify, godot)

    def test_release_gate_requires_the_boy_before_export(self) -> None:
        for workflow, job, names, runs, gates_name, export_name in self.jobs():
            with self.subTest(workflow=workflow):
                gates = names.index(gates_name)
                self.assertIn("meshy_youth_release_test.gd", runs[gates])
                self.assertIn("MESHY_YOUTH_RELEASE_PASS", runs[gates])
                loops = [line for line in runs[gates].splitlines() if line.strip().startswith("for name in ")]
                for loop in loops:
                    self.assertIn(" meshy_youth ", loop + " ")
                export = next(index for index, name in enumerate(names) if name.startswith(export_name))
                self.assertLess(gates, export)

    def test_no_credentials_reach_the_boy_steps(self) -> None:
        for workflow, job, names, _, _, _ in self.jobs():
            for name in (STAGE_STEP, VERIFY_STEP):
                with self.subTest(workflow=workflow, step=name):
                    step = job["steps"][names.index(name)]
                    self.assertNotIn("secrets.", json.dumps(step))
                    self.assertNotIn("TOKEN", json.dumps(step).upper())


class TestBakeWiring(unittest.TestCase):
    """Every job that rebakes the melee tracks measures the Meshy boy's and the
    grown player's own strike clips, so it stages, verifies and requires the
    released boy and the motion packs before the bake."""

    def bake_jobs(self):
        found = 0
        for path in sorted((ROOT / ".github/workflows").glob("*.yml")):
            jobs = yaml.safe_load(path.read_text(encoding="utf-8")).get("jobs", {})
            for job_name, job in jobs.items():
                steps = job.get("steps", [])
                runs = [str(step.get("run", "")) for step in steps]
                if any("tools/rebake_melee_kicks.py" in run for run in runs):
                    found += 1
                    yield path.name, job_name, job, [step.get("name") or "" for step in steps], runs
        self.assertGreaterEqual(found, 4)

    def test_bake_runs_only_after_the_verified_boy_and_motions(self) -> None:
        for workflow, job_name, job, names, runs in self.bake_jobs():
            with self.subTest(workflow=workflow, job=job_name):
                stage = names.index(STAGE_STEP)
                verify = names.index(VERIFY_STEP)
                bake = next(index for index, run in enumerate(runs) if "tools/rebake_melee_kicks.py" in run)
                self.assertIn("--with-youth", runs[stage])
                self.assertIn("--with-motions", runs[stage])
                self.assertNotIn("--commit", runs[stage])
                self.assertEqual(verify, stage + 1)
                self.assertIn("python3 tools/characters/verify_youth_release.py", runs[verify])
                self.assertIn("IMPERATHEN_REQUIRE_MESHY_YOUTH=1", runs[verify])
                self.assertNotIn("continue-on-error", job["steps"][verify])
                self.assertLess(verify, bake)
                for name in (STAGE_STEP, VERIFY_STEP):
                    step = json.dumps(job["steps"][names.index(name)])
                    self.assertNotIn("secrets.", step)
                    self.assertNotIn("TOKEN", step.upper())


if __name__ == "__main__":
    unittest.main()
