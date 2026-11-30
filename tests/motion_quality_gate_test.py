"""Negative acceptance tests: missing, stale, malformed and excessive motion evidence."""
import importlib.util
import copy
import json
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import unittest
from unittest import mock

SPEC = importlib.util.spec_from_file_location("motion_quality_gate", Path(__file__).resolve().parents[1] / "tools/motion_quality_gate.py")
GATE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(GATE)


class MotionGateTests(unittest.TestCase):
    def test_every_profile_rejects_missing_nonfinite_boolean_and_excess(self):
        for profile, limits in {"rig": GATE.RIG_LIMITS, **GATE.FAMILY_LIMITS}.items():
            with self.subTest(profile=profile):
                self.assertFalse(GATE.metric_errors(dict(limits), limits, profile))
                for key, limit in limits.items():
                    for bad in (None, True, float("nan"), float("inf"), 10 ** 400, -.001, limit + .001):
                        values = dict(limits)
                        values[key] = bad
                        self.assertTrue(GATE.metric_errors(values, limits, profile), (key,bad))

    def test_future_classes_have_required_real_contact_metrics(self):
        self.assertIn("max_hoof_paw_slip_m", GATE.FAMILY_LIMITS["animal"])
        self.assertIn("max_seat_drift_m", GATE.FAMILY_LIMITS["rider"])
        self.assertIn("max_rolling_distance_error_ratio", GATE.FAMILY_LIMITS["wheeled"])
        self.assertIn("max_joint_limit_error_deg", GATE.FAMILY_LIMITS["articulated"])
        self.assertIn("max_socket_drift_m", GATE.FAMILY_LIMITS["attached"])

    def test_inventory_detects_new_animal_and_script_but_excludes_source_staging(self):
        with tempfile.TemporaryDirectory() as directory:
            p = Path(directory)
            for name in ("assets/new_horse.glb", "scripts/new_motion.gd", "assets/meshy/source/horse.glb",
                         ".godot/cache.res", "tests/test_motion.gd"):
                file = p / name
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_bytes(b"x")
            self.assertEqual(GATE.inventory(p), ({"assets/new_horse.glb"}, {"scripts/new_motion.gd"}))

    def test_authoring_originals_require_exact_exclusion_in_every_export_preset(self):
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory)
            source = sorted(GATE.AUTHORING_ORIGINALS)[0]
            for name in (source, "assets/new_authoring.blend", "assets/building.glb"):
                path = project / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b"structural inventory fixture")
            expected = {source, "assets/new_authoring.blend", "assets/building.glb"}
            self.assertEqual(GATE.inventory(project)[0], expected)
            presets = project / "export_presets.cfg"
            for invalid in (
                    '[preset.0]\nexclude_filter="*.blend"\n',
                    f'[preset.0]\nexclude_filter="{source}"\n[preset.1]\nexclude_filter=""\n',
                    f'[preset.0]\nexclude_filter="{source}"\n[preset.1]\n',
                    f'[preset.0.options]\nexclude_filter="{source}"\n',
                    f'[preset.0]\nexclude_filter="{source}"\nexclude_filter=""\n'):
                presets.write_text(invalid)
                self.assertEqual(GATE.inventory(project)[0], expected)
            presets.write_text(f'[preset.0]\nexclude_filter="{source}"\n'
                               f'[preset.1]\nexclude_filter="{source}"\n'
                               '[preset.1.options]\nquality=1\n')
            self.assertEqual(GATE.inventory(project)[0], expected - {source})
            # Even an explicit export exclusion cannot silently admit a new,
            # unaudited source as a motion-free authoring original.
            presets.write_text(presets.read_text().replace(source, source + ',assets/new_authoring.blend'))
            self.assertEqual(GATE.inventory(project)[0], expected - {source})
            runtime = project / "active.gd"
            runtime.write_text(f'extends Node3D\nconst Model = preload("res://{source}")\n')
            self.assertEqual(GATE.inventory(project)[0], expected)
            runtime.unlink()
            scene = project / "active.tscn"
            scene.write_text('[gd_scene format=3]\n'
                             f'[ext_resource type="PackedScene" path="res://{source}" id="1"]\n')
            self.assertEqual(GATE.inventory(project)[0], expected | {"active.tscn"})
            scene.unlink()
            relative = project / "active.tres"
            relative.write_text(f'[gd_resource format=3]\npath = "{source}"\n')
            self.assertEqual(GATE.inventory(project)[0], expected | {"active.tres"})

    def test_support_scene_cannot_hide_clips_rigs_or_instances(self):
        with tempfile.TemporaryDirectory() as directory:
            scene = Path(directory) / "mode.tscn"
            scene.write_text('[gd_scene format=3]\n[ext_resource type="Script" path="res://m.gd" id="1"]\n'
                             '[node name="Mode" type="Node3D"]\nscript = ExtResource("1")\n')
            self.assertEqual(GATE.support_scene_errors(scene), [])
            for hidden in ('[sub_resource type="Animation" id="a"]\n', '[node name="P" type="AnimationPlayer" parent="."]\n',
                           '[node name="R" type="Skeleton3D" parent="."]\n', '[ext_resource type="PackedScene" path="res://x.glb" id="2"]\n',
                           '[node name="X" parent="." instance=ExtResource("2")]\n'):
                with self.subTest(hidden=hidden):
                    scene.write_text('[gd_scene format=3]\n' + hidden)
                    self.assertTrue(GATE.support_scene_errors(scene))
        for path in ("main.tscn", "scenes/city_support_district.tscn"):
            self.assertIn(path, GATE.SUPPORT)
            self.assertEqual(GATE.support_scene_errors(Path(__file__).resolve().parents[1] / "prototype" / path), [])

    def test_missing_or_stale_or_failed_proof_stops_export(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)
            with self.assertRaisesRegex(ValueError,"missing"):
                GATE.require_export(path,path)
            proof = path / "motion-gate.json"
            proof.write_text(json.dumps({"passed":True,"source_fingerprint":"old"}))
            with mock.patch.object(GATE,"evaluate",return_value={"passed":True,"source_fingerprint":"new"}):
                with self.assertRaisesRegex(ValueError,"did not pass"):
                    GATE.require_export(path,path)
            proof.write_text(json.dumps({"passed":False}))
            with mock.patch.object(GATE,"evaluate",return_value={"passed":False}):
                with self.assertRaisesRegex(ValueError,"did not pass"):
                    GATE.require_export(path,path)
            proof.write_text(json.dumps({"passed":True,"source_fingerprint":"new"}))
            with mock.patch.object(GATE,"evaluate",return_value={"passed":True,"source_fingerprint":"new"}):
                self.assertTrue(GATE.require_export(path,path)["passed"])

    def test_no_visual_review_without_actual_capture(self):
        family = {"id":"horse","review_scope":["walk","trot"]}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            self.assertTrue(GATE.review_errors(root,family,[],"a"))
            review = {"family":"horse","status":"approved","reviewer":"tester","source_fingerprint":"a",
                      "scenarios":["walk","trot"],"captures":[]}
            self.assertTrue(GATE.review_errors(root,family,[review],"a"))
            capture = root / "docs/test.mp4"
            capture.parent.mkdir()
            # Test the byte-binding only; fixture is explicitly not video evidence.
            capture.write_bytes(b"test" * 600)
            review["captures"] = [{"path":"docs/test.mp4","sha256":GATE.digest(capture),"scenarios":["walk","trot"]}]
            # A correct SHA alone cannot turn arbitrary bytes into a video.
            self.assertTrue(GATE.review_errors(root,family,[review],"a"))
            with mock.patch.object(GATE, "capture_errors", return_value=[]):
                self.assertFalse(GATE.review_errors(root,family,[review],"a"))
                self.assertTrue(GATE.review_errors(root,family,[review],"b"))
            capture.write_bytes(b"changed" * 600)
            self.assertTrue(GATE.review_errors(root,family,[review],"a"))

    def test_traversal_not_allowed(self):
        for bad in ("../evidence.mp4","docs/../../bad.mp4","/tmp/a","docs\\file.mp4", ".",
                    "docs//file.mp4", "docs/./file.mp4", "C:/file.mp4", "docs/a\x00.mp4"):
            self.assertFalse(GATE.safe_relative(bad))

    def test_ambiguous_or_nonstandard_json_never_enters_gate(self):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "report.json"
            for value in ('{"passed":false,"passed":true}', '{"metric":NaN}',
                          '{"metric":Infinity}', '{"metric":1e999}'):
                with self.subTest(value=value):
                    path.write_text(value)
                    with self.assertRaises(ValueError):
                        GATE.json_read(path)

    def test_symlinked_runtime_directory_and_capture_parent_are_rejected(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            project, outside = root / "prototype", root / "outside"
            project.mkdir(); outside.mkdir()
            (outside / "unregistered.gd").write_text("extends Node\n")
            (project / "alias").symlink_to(outside, target_is_directory=True)
            with self.assertRaisesRegex(ValueError, "symlink"):
                GATE.inventory(project)
            (root / "docs").symlink_to(outside, target_is_directory=True)
            self.assertFalse(GATE.regular_file(root, root / "docs/unregistered.gd"))

    def test_nested_android_name_does_not_hide_runtime_scripts(self):
        with tempfile.TemporaryDirectory() as work:
            project = Path(work)
            path = project / "scripts/android/motion.gd"
            path.parent.mkdir(parents=True)
            path.write_text("extends Node\n")
            self.assertEqual(GATE.inventory(project), (set(), {"scripts/android/motion.gd"}))

    def test_only_proven_data_logic_scripts_skip_the_reviewed_list(self):
        data = 'extends RefCounted\n# moves nothing: Node3D position\nconst NOTE := "Skeleton3D.position"\n' \
               'static func cost(a: float) -> float:\n\treturn lerpf(a, 2.0, 0.5)\n'
        cases = {
            "scripts/domain/table.gd": data,
            "scripts/domain/child.gd": 'extends "res://scripts/domain/table.gd"\nconst T = preload("res://scripts/domain/table.gd")\n',
            "scripts/domain/uses_reviewed.gd": 'extends RefCounted\nconst R = preload("res://scripts/reviewed.gd")\n',
            # Everything below can reach the scene, a rig or a transform and stays unclassified.
            "scripts/node.gd": "extends Node\n",
            "scripts/no_base.gd": "var x := 1\n",
            "scripts/class_base.gd": "extends Soldier\n",
            "scripts/spatial.gd": "extends RefCounted\nfunc f(a):\n\ta.position.x += 1.0\n",
            "scripts/spaced.gd": "extends RefCounted\nfunc f(a):\n\ta . global_transform = a.t\n",
            "scripts/vector.gd": "extends RefCounted\nfunc f() -> Vector3:\n\treturn Vector3.ZERO\n",
            "scripts/player.gd": "extends RefCounted\nfunc f(a):\n\ta.play(\"march\")\n",
            "scripts/dynamic.gd": "extends RefCounted\nfunc f(a):\n\ta.set(\"position\", 1)\n",
            "scripts/dynamic_call.gd": "extends RefCounted\nfunc f(a):\n\ta.call(\"look_at\", 1)\n",
            "scripts/tree.gd": "extends RefCounted\nfunc f():\n\treturn Engine.get_main_loop()\n",
            "scripts/scene.gd": 'extends RefCounted\nconst S = preload("res://scenes/x.tscn")\n',
            "scripts/computed.gd": 'extends RefCounted\nfunc f(p):\n\treturn load(p)\n',
            "scripts/loads_node.gd": 'extends RefCounted\nconst N = preload("res://scripts/node.gd")\n',
            "scripts/loads_missing.gd": 'extends RefCounted\nconst N = preload("res://scripts/absent.gd")\n',
            "scripts/chain.gd": 'extends RefCounted\nconst N = preload("res://scripts/loads_node.gd")\n',
            "scripts/base_node.gd": 'extends "res://scripts/node.gd"\n',
            "scripts/unique.gd": "extends RefCounted\nfunc f(a):\n\treturn a.%Rig\n",
            "shaders/sway.gdshader": "shader_type spatial;\n",
            "scripts/reviewed.gd": "extends Node3D\n",
        }
        with tempfile.TemporaryDirectory() as work:
            project = Path(work)
            for name, text in cases.items():
                (project / name).parent.mkdir(parents=True, exist_ok=True)
                (project / name).write_text(text)
            self.assertEqual(GATE.data_logic_scripts(project, set(cases), {"scripts/reviewed.gd"}),
                             {"scripts/domain/table.gd", "scripts/domain/child.gd", "scripts/domain/uses_reviewed.gd"})

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "video tools unavailable")
    def test_capture_requires_real_decodable_frames(self):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "synthetic-codec-fixture.mp4"
            # This is only a codec/container fixture, not a game-quality approval.
            subprocess.run([shutil.which("ffmpeg"), "-v", "error", "-f", "lavfi", "-i",
                            "testsrc2=size=64x64:rate=30:duration=1", "-c:v", "libx264", "-threads", "1", str(path)],
                           check=True, capture_output=True, timeout=30)
            self.assertFalse(GATE.capture_errors(path))
            path.write_bytes(path.read_bytes()[:80])
            self.assertTrue(GATE.capture_errors(path))

    @staticmethod
    def clip(subject="assets/hero.glb", name="march"):
        return {"subject": subject, "name": name, "sample_hz": 60, "sample_count": 43,
                "duration_s": .7, "finite": True, "metrics": {key: 0 for key in GATE.RIG_LIMITS}}

    def test_each_raw_clip_is_validated_even_when_aggregate_claims_pass(self):
        clips = [self.clip(name="idle"), self.clip(name="march")]
        record = {"finite": True, "sample_count": 86, "clips": clips,
                  "errors": [], "metrics": {key: 0 for key in GATE.RIG_LIMITS}}
        self.assertFalse(GATE.rig_asset_errors(record, "hero"))
        for key, bad in (("finite", False), ("sample_count", 2), ("duration_s", 0)):
            changed = copy.deepcopy(record)
            changed["clips"][0][key] = bad
            self.assertTrue(GATE.rig_asset_errors(changed, "hero"))
        changed = copy.deepcopy(record)
        changed["clips"][0]["metrics"]["max_loop_seam_m"] = 1
        errors = GATE.rig_asset_errors(changed, "hero")
        self.assertTrue(any("exceeds" in error for error in errors))
        self.assertTrue(any("aggregate" in error for error in errors))

    def family_fixture(self):
        subject = "assets/hero.glb"
        family = {"id": "hero", "profile": "human", "status": "active", "resources": [subject],
                  "review_scope": ["walk", "stop"], "required_checks": ["motion_measurement"],
                  "open_requirements": []}
        metrics = {key: 0 for key in GATE.FAMILY_LIMITS["human"]}
        measured = {"subjects": [subject], "sample_hz": 60, "sample_count": 122,
                    "scenarios": ["walk", "stop"], "metrics": metrics,
                    "scenario_samples": [{"subject": subject, "scenario": scenario, "sample_count": 61,
                                          "sample_hz": 60, "finite": True, "metrics": dict(metrics)}
                                         for scenario in ("walk", "stop")],
                    "actual_runtime_clips": [self.clip()],
                    "runtime_rig_metrics": {key: 0 for key in GATE.RIG_LIMITS}}
        return family, measured

    def test_family_requires_every_subject_scenario_and_actual_runtime_metric(self):
        family, measured = self.family_fixture()
        self.assertFalse(GATE.family_sample_errors(family, measured))
        missing = copy.deepcopy(measured)
        missing["scenario_samples"].pop()
        self.assertTrue(any("required subject/scenario" in error
                            for error in GATE.family_sample_errors(family, missing)))
        hidden = copy.deepcopy(measured)
        hidden["actual_runtime_clips"][0]["metrics"]["max_linear_speed_m_s"] = 30
        self.assertTrue(any("exceeds" in error for error in GATE.family_sample_errors(family, hidden)))
        hidden = copy.deepcopy(measured)
        hidden["scenario_samples"][0]["metrics"]["max_support_slip_m"] = .01
        self.assertTrue(any("aggregate" in error for error in GATE.family_sample_errors(family, hidden)))

    def test_missing_family_producer_is_distinct_from_malformed_subjects(self):
        family, measured = self.family_fixture()
        for key, profile in (("horse_and_other_animals", "animal"), ("mounted_units", "rider")):
            candidate = dict(family, id=key, profile=profile)
            errors = GATE.family_sample_errors(candidate, {})
            self.assertEqual(errors, [f"{key}: actual family measurements are missing (no producer output)"])
            self.assertTrue(GATE.family_sample_errors(candidate, None))
        malformed = copy.deepcopy(measured)
        malformed["subjects"] = None
        self.assertEqual(GATE.family_sample_errors(family, malformed), ["hero.subjects must be an array"])
        empty = copy.deepcopy(measured)
        empty["subjects"] = []
        errors = GATE.family_sample_errors(family, empty)
        self.assertTrue(any("incomplete measured subjects" in error for error in errors))

    def test_evaluate_rejects_fatal_errors_failed_checks_and_evidence_changes(self):
        family, measured_family = self.family_fixture()
        with tempfile.TemporaryDirectory() as work:
            root = Path(work); evidence = root / "evidence"
            (root / "quality").mkdir(); evidence.mkdir()
            (root / "quality/motion_contract.json").write_text("{}")
            (root / "quality/motion_reviews.json").write_text('{"schema_version":1,"reviews":[]}')
            engine = {"passed": True, "motion_source_fingerprint": "a" * 64, "source_commit": "b" * 40,
                      "checks": [{"check": "motion_measurement", "passed": True, "exit_code": 0}]}
            clips = [self.clip(name="idle"), self.clip(name="march")]
            measured = {"schema_version": 1, "source_fingerprint": "a" * 64, "sample_hz": 60, "fatal": [], "complete": True,
                        "assets": {"assets/hero.glb": {"finite": True, "sample_count": 86, "clips": clips,
                                                      "errors": [], "metrics": {key: 0 for key in GATE.RIG_LIMITS}}},
                        "family_metrics": {"hero": measured_family}}
            def save():
                (evidence / "validation_report.json").write_text(json.dumps(engine))
                (evidence / "motion-measurements.json").write_text(json.dumps(measured))
            save()
            with mock.patch.object(GATE, "validate_inventory", return_value=({"hero": family}, [])), \
                 mock.patch.object(GATE, "source_fingerprint", return_value="a" * 64), \
                 mock.patch.object(GATE, "source_commit", return_value="b" * 40), \
                 mock.patch.object(GATE, "inventory", return_value=({"assets/hero.glb"}, set())), \
                 mock.patch.object(GATE, "review_errors", return_value=[]):
                self.assertTrue(GATE.evaluate(root, evidence)["passed"])
                measured["fatal"] = ["fixture aborted"]
                save()
                self.assertFalse(GATE.evaluate(root, evidence)["passed"])
                measured["fatal"] = []
                measured["complete"] = False
                save()
                self.assertFalse(GATE.evaluate(root, evidence)["passed"])
                measured["complete"] = True
                engine["checks"].append({"check": "extra_regression", "passed": False, "exit_code": 1})
                save()
                self.assertFalse(GATE.evaluate(root, evidence)["passed"])
                engine["checks"].pop(); save()
                with mock.patch.object(GATE, "source_fingerprint", side_effect=["a" * 64, "c" * 64]):
                    self.assertTrue(any("changed during" in item for item in GATE.evaluate(root, evidence)["failures"]))

    def test_malformed_review_entries_are_blockers_instead_of_attribute_errors(self):
        family = {"id": "hero", "review_scope": ["walk"]}
        self.assertTrue(GATE.review_errors(Path.cwd(), family, [None], "a"))
        self.assertTrue(GATE.review_errors(Path.cwd(), family, {}, "a"))

    def test_civilian_equipment_applicability_cannot_drop_core_motion(self):
        civilian = "assets/characters/frontier_civilian_man_0.glb"
        legionary = "assets/characters/frontier_legionary_0.glb"
        family = {"id": "frontier_people", "profile": "human", "resources": [civilian, legionary],
                  "review_scope": ["walk_run_stop", "military_equipment"],
                  "subject_scenarios": {civilian: ["walk_run_stop"],
                                        legionary: ["walk_run_stop", "military_equipment"]}}
        self.assertEqual(GATE.required_subject_scenarios(family)[civilian], {"walk_run_stop"})
        family["subject_scenarios"][civilian] = []
        with self.assertRaisesRegex(ValueError, "core motion"):
            GATE.required_subject_scenarios(family)
        family["subject_scenarios"][civilian] = ["walk_run_stop"]
        family["subject_scenarios"][legionary] = ["walk_run_stop"]
        with self.assertRaisesRegex(ValueError, "core motion"):
            GATE.required_subject_scenarios(family)

    def test_only_verified_derived_texture_uid_is_normalized(self):
        with tempfile.TemporaryDirectory() as work:
            project = Path(work)
            source = project / "assets/characters/frontier_fixture_0.glb"
            source.parent.mkdir(parents=True)
            # Synthetic byte-binding fixture, never a graphical acceptance asset.
            image = b"embedded synthetic texture bytes"
            binary = image + b"\0" * (-len(image) % 4)
            document = {"asset": {"version": "2.0"}, "buffers": [{"byteLength": len(binary)}],
                        "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": len(image)}],
                        "images": [{"bufferView": 0, "mimeType": "image/png", "name": "Embedded"}]}
            payload = json.dumps(document).encode()
            payload += b" " * (-len(payload) % 4)
            source.write_bytes(struct.pack("<4sIIII", b"glTF", 2, 28 + len(payload) + len(binary), len(payload), 0x4E4F534A)
                               + payload + struct.pack("<II", len(binary), 0x004E4942) + binary)
            texture = source.with_name("frontier_fixture_0_Embedded.png")
            settings = texture.with_name(texture.name + ".import")
            texture.write_bytes(image)
            settings.write_text('[remap]\nuid="uid://first"\n[params]\ncompress/mode=0\n')
            first = GATE.derived_texture_inputs(project, set())
            self.assertIsNone(first[texture])
            settings.write_text('[remap]\nuid="uid://second"\n[params]\ncompress/mode=0\n')
            self.assertEqual(first[settings], GATE.derived_texture_inputs(project, set())[settings])
            settings.write_text('[remap]\nuid="uid://second"\n[params]\ncompress/mode=2\n')
            self.assertNotEqual(first[settings], GATE.derived_texture_inputs(project, set())[settings])
            tracked = {texture.relative_to(project).as_posix()}
            self.assertNotIn(texture, GATE.derived_texture_inputs(project, tracked))
            texture.write_bytes(b"modified independently")
            with self.assertRaisesRegex(ValueError, "differs from its embedded"):
                GATE.derived_texture_inputs(project, set())


    def test_duplicate_embedded_image_names_bind_to_distinct_godot_outputs(self):
        with tempfile.TemporaryDirectory() as work:
            project = Path(work)
            source = project / "assets/meshy/characters/unit_fixture_0.glb"
            source.parent.mkdir(parents=True)
            images = [b"original diffuse bytes", b"original packed material bytes", b"original normals bytes"]
            binary = bytearray()
            views = []
            for image in images:
                views.append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(image)})
                binary.extend(image)
                binary.extend(b"\0" * (-len(binary) % 4))
            document = {"asset": {"version": "2.0"}, "buffers": [{"byteLength": len(binary)}],
                        "bufferViews": views,
                        "images": [{"bufferView": i, "mimeType": "image/jpeg", "name": "OriginalMeshyMap"}
                                   for i in range(len(images))]}
            payload = json.dumps(document).encode()
            payload += b" " * (-len(payload) % 4)
            source.write_bytes(struct.pack("<4sIIII", b"glTF", 2, 28 + len(payload) + len(binary), len(payload), 0x4E4F534A)
                               + payload + struct.pack("<II", len(binary), 0x004E4942) + binary)
            textures = [source.with_name(source.stem + "_OriginalMeshyMap" + (f"_{i}" if i else "") + ".jpg")
                        for i in range(len(images))]
            for i, texture in enumerate(textures):
                texture.write_bytes(images[i])
                texture.with_name(texture.name+".import").write_text('[remap]\nuid="uid://fresh"\n[params]\ncompress/mode=2\n')
            actual = GATE.derived_texture_inputs(project, set())
            for texture in textures:
                self.assertIn(texture, actual)
                self.assertIsNone(actual[texture])
                self.assertIn(b"compress/mode=2", actual[texture.with_name(texture.name+".import")])
            # Independently tracked bytes remain fingerprinted; altered
            # extraction outputs must never qualify as derived.
            tracked = {textures[1].relative_to(project).as_posix()}
            self.assertNotIn(textures[1], GATE.derived_texture_inputs(project, tracked))
            textures[1].write_bytes(images[0])
            with self.assertRaisesRegex(ValueError, "differs from its embedded"):
                GATE.derived_texture_inputs(project, set())

class StaticBuildingResourceTests(unittest.TestCase):
    SHAPE = ('[gd_resource type="ConcavePolygonShape3D" format=3]\n\n[resource]\n'
             'data = PackedVector3Array(0, 0, 0, 1, 0, 0, 0, 0, 1)\nbackface_collision = true\n')
    SCENE = ('[gd_scene load_steps=3 format=3]\n'
             '[ext_resource type="PackedScene" path="res://building.glb" id="1_visual"]\n'
             '[ext_resource type="Shape3D" path="res://collision.tres" id="2_collision"]\n'
             '[node name="Building" type="Node3D"]\n'
             '[node name="Visuals" parent="." instance=ExtResource("1_visual")]\n'
             '[node name="Solid" type="StaticBody3D" parent="."]\ncollision_mask = 0\n'
             '[node name="Collision" type="CollisionShape3D" parent="Solid"]\nshape = ExtResource("2_collision")\n'
             '[node name="Entrance" type="Marker3D" parent="."]\n'
             'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 5.5)\n')

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.project = Path(self.temporary.name)
        self.glb = self.project / "building.glb"
        self.shape = self.project / "collision.tres"
        self.scene = self.project / "building.tscn"
        self.write_glb()
        self.shape.write_text(self.SHAPE)
        self.scene.write_text(self.SCENE)

    def write_glb(self, extra=None):
        # Structural fixture only; not a model or visual acceptance receipt.
        document = {"asset": {"version": "2.0"}, **(extra or {})}
        payload = json.dumps(document).encode()
        payload += b" " * (-len(payload) % 4)
        self.glb.write_bytes(struct.pack("<4sIIII", b"glTF", 2, 20 + len(payload), len(payload), 0x4E4F534A) + payload)

    @staticmethod
    def wrapper(target):
        return ('[gd_scene load_steps=2 format=3]\n'
                f'[ext_resource type="PackedScene" path="res://{target}" id="1_static"]\n'
                '[node name="Root" type="Node3D"]\n'
                '[node name="Nested" type="Node3D" parent="." instance=ExtResource("1_static")]\n')

    def test_static_geometry_collision_and_nested_scene_pass(self):
        outer = self.project / "outer.tscn"
        outer.write_text(self.wrapper("building.tscn"))
        for path in (self.glb, self.shape, self.scene, outer):
            with self.subTest(path=path.name):
                self.assertTrue(GATE.inspect_static_resource(path, self.project))

    def test_godot_472_workplace_node_identity_headers_are_static_metadata(self):
        # Exact header layout/identities from the observed native workplace
        # ResourceSaver output. Only its external paths refer to tiny fixtures;
        # the six real workplace resources are independently inspected at bake.
        scene = ('[gd_scene format=3]\n\n'
                 '[ext_resource type="PackedScene" path="res://building.glb" id="1_a28dt"]\n'
                 '[ext_resource type="Shape3D" path="res://collision.tres" id="2_ubdoc"]\n\n'
                 '[node name="valdora_taberna_01" type="Node3D" unique_id=664439466]\n\n'
                 '[node name="OriginalVisuals" type="Node3D" parent="." unique_id=990182998 instance=ExtResource("1_a28dt")]\n\n'
                 '[node name="BuildingCollision" type="StaticBody3D" parent="." unique_id=91447856]\n'
                 'collision_mask = 0\n\n'
                 '[node name="CollisionShape3D" type="CollisionShape3D" parent="BuildingCollision" unique_id=691828610]\n'
                 'shape = ExtResource("2_ubdoc")\n')
        self.scene.write_text(scene)
        self.assertTrue(GATE.inspect_static_resource(self.scene, self.project))
        outer = self.project / "outer.tscn"
        outer.write_text(self.wrapper("building.tscn"))
        self.assertTrue(GATE.inspect_static_resource(outer, self.project))
        for changed in (
                scene.replace('unique_id=664439466', 'unique_id="664439466"'),
                scene.replace('unique_id=664439466', 'unique_id=-1'),
                scene.replace('unique_id=664439466', 'unique_id=0'),
                scene.replace('unique_id=664439466', 'unique_id=2147483648'),
                scene.replace('unique_id=664439466', 'unique_id=0.5'),
                scene.replace('unique_id=664439466', 'unique_id=ExtResource("1_a28dt")'),
                scene.replace('unique_id=664439466', 'unique_id=664439466 unique_id=12'),
                scene.replace('unique_id=990182998', 'unique_id=664439466'),
                scene.replace('unique_id=664439466', 'unique_id=664439466 owner="."'),
                scene.replace('type="StaticBody3D"', 'type="AnimationPlayer"'),
                scene.replace('collision_mask = 0', 'script = ExtResource("1_a28dt")'),
                scene.replace('type="Shape3D"', 'type="Script"'),
                scene.replace('collision_mask = 0', 'constant_linear_velocity = Vector3(1, 0, 0)'),
                scene + '[sub_resource type="Animation" id="hidden"]\n',
                scene + '[connection signal="ready" from="." to="." method="move"]\n'):
            with self.subTest(scene=changed):
                self.scene.write_text(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_node_identity_does_not_relax_glb_motion_or_resource_header_rules(self):
        scene = self.SCENE.replace('name="Building" type="Node3D"', 'name="Building" type="Node3D" unique_id=664439466')
        self.scene.write_text(scene)
        for extra in ({"skins": [{}]}, {"animations": [{}]}):
            with self.subTest(extra=extra):
                self.write_glb(extra)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))
        self.write_glb()
        for changed in (scene.replace('format=3]', 'format=3 unique_id=123]', 1),
                        scene.replace('id="1_visual"]', 'id="1_visual" unique_id=123]', 1)):
            with self.subTest(scene=changed):
                self.scene.write_text(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def baked_layout_fixture(self, overrides=True):
        # The observed ResourceSaver header uses a quoted index="44". The
        # tiny GLB supplies that exact child ordering, not accepted geometry.
        self.write_glb({"scene": 0, "scenes": [{"nodes": list(range(45))}],
                        "nodes": [{"name": f"Part_{i}.001", "mesh": 0} for i in range(44)]
                                 + [{"name": "TAB_Table_01", "mesh": 0}],
                        "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}],
                        "accessors": [{"count": 3}]})
        metadata = (f'metadata/source_sha256 = "{GATE.digest(self.glb)}"\n'
                    'metadata/source_triangles = 45\n'
                    f'metadata/layout_transform_count = {int(overrides)}\n')
        scene = self.SCENE.replace('[node name="Building" type="Node3D"]\n',
                                   '[node name="Building" type="Node3D"]\n' + metadata)
        if overrides:
            scene += ('[node name="TAB_Table_01" parent="Visuals" index="44" unique_id=737643009]\n'
                      'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 3.42, 0.0685, 1.85)\n')
        return scene + '[editable path="Visuals"]\n'

    def test_native_baked_layout_binds_existing_child_and_exact_source_metadata(self):
        for overrides in (True, False):
            self.scene.write_text(self.baked_layout_fixture(overrides))
            self.assertTrue(GATE.inspect_static_resource(self.scene, self.project))
            outer = self.project / "outer.tscn"
            outer.write_text(self.wrapper("building.tscn"))
            self.assertTrue(GATE.inspect_static_resource(outer, self.project))

    def test_baked_layout_rejects_unknown_nodes_indices_motion_and_editable_paths(self):
        scene = self.baked_layout_fixture()
        for changed in (
                *(scene.replace('index="44"', f'index={value}') for value in
                  ('44', '"-1"', '"044"', '"+44"', '"44.0"', '"45"', 'true', '"true"', 'ExtResource("1_visual")')),
                scene.replace('name="TAB_Table_01"', 'name="Missing"'),
                scene.replace('parent="Visuals" index=', 'parent="Solid" index='),
                scene.replace('index="44"', 'index="44" type="AnimationPlayer"'),
                scene.replace('index="44"', 'index="44" type="Node3D"'),
                scene.replace('index="44"', 'index="44" owner="."'),
                scene.replace('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 3.42, 0.0685, 1.85)',
                              'script = ExtResource("1_visual")'),
                scene.replace('index="44"', 'instance=ExtResource("1_visual") index="44"'),
                scene.replace('[editable path="Visuals"]', '[editable path="Missing"]'),
                scene.replace('[editable path="Visuals"]', '[editable path="../Visuals"]'),
                scene.replace('[editable path="Visuals"]', ''),
                scene + '[editable path="Visuals"]\n',
                scene + 'script = ExtResource("1_visual")\n',
                scene + '[node name="AfterEditable" type="Node3D" parent="."]\n',
                scene.replace('[editable path="Visuals"]',
                              '[node name="TAB_Table_01" parent="Visuals" index="44"]\nposition = Vector3(0, 0, 0)\n[editable path="Visuals"]')):
            with self.subTest(scene=changed):
                self.scene.write_text(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_baked_metadata_is_closed_literal_source_proof(self):
        scene = self.baked_layout_fixture()
        for changed in (
                scene.replace(GATE.digest(self.glb), '0' * 64),
                scene.replace('metadata/source_triangles = 45', 'metadata/source_triangles = 44'),
                scene.replace('metadata/source_triangles = 45', 'metadata/source_triangles = true'),
                scene.replace('metadata/source_triangles = 45', 'metadata/source_triangles = "45"'),
                scene.replace('metadata/source_triangles = 45', 'metadata/source_triangles = 1e999'),
                scene.replace('metadata/source_triangles = 45\n', ''),
                scene.replace('metadata/layout_transform_count = 1', 'metadata/layout_transform_count = 0'),
                scene.replace('metadata/layout_transform_count = 1', 'metadata/layout_transform_count = -1'),
                scene.replace('metadata/layout_transform_count = 1', 'metadata/layout_transform_count = 01'),
                scene.replace('metadata/layout_transform_count = 1', 'metadata/script = ExtResource("1_visual")'),
                scene.replace('metadata/source_sha256 = ', 'metadata/foreign = '),
                scene.replace(f'"{GATE.digest(self.glb)}"', 'ExtResource("1_visual")'),
                scene.replace(f'"{GATE.digest(self.glb)}"', '{"script":"move.gd"}')):
            with self.subTest(scene=changed):
                self.scene.write_text(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_baked_child_mapping_does_not_guess_nested_or_animated_imports(self):
        scene = self.baked_layout_fixture()
        original_hash = GATE.digest(self.glb)
        original = json.loads(self.glb.read_bytes()[20:].decode().strip())
        for extra in ({"skins": [{}]}, {"animations": [{}]},
                      {"scenes": [{"nodes": [44] + list(range(44))}]},
                      {"nodes": original["nodes"][:-1] + [{"name": "TAB_Table_01", "mesh": 0, "children": [0]}]},
                      {"nodes": [{"name": "TAB_Table_01", "mesh": 0}] + original["nodes"][1:]},
                      {"accessors": [{"count": True}]}, {"accessors": [{"count": 4}]}):
            with self.subTest(extra=extra):
                self.write_glb({**original, **extra})
                # Bind the changed bytes deliberately: source identity alone
                # must not bypass the independent graph/child restrictions.
                changed = scene.replace(original_hash, GATE.digest(self.glb))
                self.scene.write_text(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_scripts_animations_skeletons_and_unknown_nodes_are_rejected(self):
        for changed in (
                self.SCENE.replace('type="Marker3D"', 'type="AnimationPlayer"'),
                self.SCENE.replace('type="Marker3D"', 'type="Skeleton3D"'),
                self.SCENE.replace('type="StaticBody3D"', 'type="RigidBody3D"'),
                self.SCENE.replace('collision_mask = 0', 'script = ExtResource("1_visual")'),
                self.SCENE.replace('collision_mask = 0', 'constant_linear_velocity = Vector3(1, 0, 0)'),
                self.SCENE.replace('type="Shape3D"', 'type="Script"'),
                self.SCENE + '[sub_resource type="Animation" id="hidden"]\n',
                self.SCENE + '[connection signal="ready" from="." to="." method="move"]\n'):
            with self.subTest(scene=changed):
                self.scene.write_text(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_hidden_skin_or_animation_in_referenced_glb_is_rejected(self):
        for extra in ({"skins": [{}]}, {"animations": [{}]}):
            with self.subTest(extra=extra):
                self.write_glb(extra)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_shape_cannot_embed_resources_scripts_or_other_types(self):
        for changed in (
                self.SHAPE.replace('type="ConcavePolygonShape3D"', 'type="Resource"'),
                self.SHAPE + 'script = ExtResource("1")\n',
                self.SHAPE + '[sub_resource type="Script" id="1"]\n',
                self.SHAPE.replace('[resource]', '[ext_resource type="Script" path="res://move.gd" id="1"]\n[resource]'),
                self.SHAPE.replace('backface_collision = true', 'backface_collision = 1'),
                self.SHAPE + 'data = PackedVector3Array(0, 0, 0, 1, 0, 0, 0, 0, 1)\n'):
            with self.subTest(shape=changed):
                self.shape.write_text(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_glb_dependencies_cannot_escape_the_closed_static_graph(self):
        for extra in ({"buffers": [{"uri": "../outside.bin"}]},
                      {"images": [{"uri": "../outside.png"}]},
                      {"images": [{"uri": "https://example.invalid/outside.png"}]},
                      {"extensionsRequired": ["UNREVIEWED_import_extension"]},
                      {"extensionsUsed": ["UNREVIEWED_import_extension"]},
                      {"nodes": [{"extensions": {"UNREVIEWED_import_extension": {}}}]}):
            with self.subTest(extra=extra):
                self.write_glb(extra)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_only_reviewed_scalar_material_extensions_are_static(self):
        factors = {"KHR_materials_specular": {"specularFactor": 0.6399999856948853},
                   "KHR_materials_ior": {"ior": 1.4500000476837158},
                   "KHR_materials_transmission": {"transmissionFactor": 0.15000000596046448}}
        document = {"extensionsUsed": list(factors), "materials": [{"extensions": factors}]}
        self.write_glb(document)
        self.assertTrue(GATE.inspect_static_resource(self.scene, self.project))
        mutations = [
            {**document, "skins": [{}]}, {**document, "animations": [{}]},
            {**document, "nodes": [{"extensions": factors}]},
            {**document, "extensions": factors},
            {**document, "extensionsRequired": ["KHR_animation_pointer"]},
            {**document, "extensionsUsed": list(factors) + ["KHR_interactivity"]},
            {**document, "extensionsUsed": list(factors) + ["KHR_materials_ior"]},
            {**document, "extensionsUsed": []},
            {**document, "materials": [{"extras": {"extensions": factors}}]},
        ]
        for extension, field in (("KHR_materials_specular", "specularFactor"),
                                 ("KHR_materials_ior", "ior"),
                                 ("KHR_materials_transmission", "transmissionFactor")):
            for invalid in (True, "0.5", float("nan"), float("inf"), -0.1,
                            0.5 if extension == "KHR_materials_ior" else 1.1):
                mutations.append({"extensionsUsed": [extension],
                                  "materials": [{"extensions": {extension: {field: invalid}}}]})
        for parameters in ({"specularTexture": {"index": 0}}, {"specularFactor": .5, "script": "move.gd"},
                           {"specularFactor": .5, "extensions": {"KHR_animation_pointer": {}}}):
            mutations.append({"extensionsUsed": ["KHR_materials_specular"],
                              "materials": [{"extensions": {"KHR_materials_specular": parameters}}]})
        for changed in mutations:
            with self.subTest(document=changed):
                self.write_glb(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_local_png_dependencies_remain_inside_the_real_project(self):
        # Only raster identity is relevant here; engine decoding is a separate
        # required import check. Include the exact PNG IHDR and dimensions.
        png = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR" + struct.pack(">II", 1, 1)
        texture = self.project / "color.png"
        texture.write_bytes(png)
        self.write_glb({"images": [{"uri": "color.png"}]})
        self.assertTrue(GATE.inspect_static_resource(self.scene, self.project))
        nested = self.project / "assets" / "stable"
        nested.mkdir(parents=True)
        deep = nested / "stable.glb"
        self.write_glb({"images": [{"uri": "../../color.png"}]})
        deep.write_bytes(self.glb.read_bytes())
        self.assertTrue(GATE.inspect_static_resource(deep, self.project))
        alias = self.project / "alias.png"
        alias.symlink_to(texture)
        directory_alias = self.project / "alias_dir"
        directory_alias.symlink_to(nested, target_is_directory=True)
        for uri in ("../color.png", "/color.png", "https://host/color.png", "file:color.png",
                    "data:image/png;base64,AA", "%2e%2e/color.png", "./color.png", "missing.png",
                    "alias.png", "alias_dir/../color.png", "color.png?query", "color.gd", "color.png#part"):
            with self.subTest(uri=uri):
                self.write_glb({"images": [{"uri": uri}]})
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))
        for extra in ({"images": [{"uri": "color.png", "bufferView": 0}]},
                      {"images": [{"uri": "color.png", "mimeType": "image/jpeg"}]},
                      {"buffers": [{"uri": "color.png"}]},
                      {"nodes": [{"uri": "color.png"}]}):
            self.write_glb(extra)
            self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))
        self.write_glb({"images": [{"uri": "color.png"}]})
        texture.write_text('[gd_scene format=3]\n')
        self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))
        texture.write_bytes(png[:16] + struct.pack(">II", 0, 1))
        self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_authored_box_collision_is_static_without_unknown_subresources(self):
        # Structure and dimensions from the actual stable_collision.tscn.
        scene = ('[gd_scene format=3]\n'
                 '[sub_resource type="BoxShape3D" id="YardFloor"]\nsize = Vector3(7.45, 0.13, 7.22)\n'
                 '[node name="StableCollision" type="StaticBody3D"]\ncollision_mask = 0\n'
                 '[node name="YardFloor" type="CollisionShape3D" parent="."]\n'
                 'position = Vector3(0, -0.065, -3.69)\nshape = SubResource("YardFloor")\n')
        self.scene.write_text(scene)
        self.assertTrue(GATE.inspect_static_resource(self.scene, self.project))
        for changed in (scene.replace('BoxShape3D', 'Animation'),
                        scene.replace('size = Vector3(7.45, 0.13, 7.22)', 'size = Vector3(7.45, -0.13, 7.22)'),
                        scene.replace('size = Vector3(7.45, 0.13, 7.22)', 'size = Vector3(7.45, 0, 7.22)'),
                        scene.replace('size = Vector3(7.45, 0.13, 7.22)', 'size = Vector3(7.45, 1e999, 7.22)'),
                        scene.replace('id="YardFloor"]', 'id="YardFloor"]\nscript = ExtResource("1")'),
                        scene.replace('shape = SubResource("YardFloor")', 'shape = SubResource("Absent")'),
                        scene.replace('type="StaticBody3D"', 'type="RigidBody3D"'),
                        scene.replace('collision_mask = 0', 'constant_linear_velocity = Vector3(1, 0, 0)'),
                        scene + '[sub_resource type="BoxShape3D" id="YardFloor"]\nsize = Vector3(1, 1, 1)\n'):
            with self.subTest(scene=changed):
                self.scene.write_text(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_only_finite_complete_triangles_are_accepted(self):
        for data in ('', '0, 0, 0', '0, 0, 0, 1, 0, 0, 0, 0',
                     '0, 0, 0, 1, 0, 0, 0, 0, nan', '0, 0, 0, 1, 0, 0, 0, 0, inf',
                     '0, 0, 0, 1, 0, 0, 0, 0, 1e999', '0, 0, 0, 1, 0, 0, 0, 0, true'):
            with self.subTest(data=data):
                self.shape.write_text(self.SHAPE.replace('0, 0, 0, 1, 0, 0, 0, 0, 1', data))
                self.assertFalse(GATE.inspect_static_resource(self.shape, self.project))

    def test_scene_transform_references_and_parents_must_be_valid(self):
        for changed in (
                self.SCENE.replace('name="Building" type="Node3D"', 'name="Building"'),
                self.SCENE.replace('name="Entrance" type="Marker3D"', 'name="Entrance"'),
                self.SCENE.replace('name="Visuals"', 'name="Visuals" type="AnimationPlayer"'),
                self.SCENE.replace('load_steps=3', 'load_steps=2'),
                self.SCENE.replace('id="2_collision"', 'id="1_visual"'),
                self.SCENE.replace('shape = ExtResource("2_collision")', 'shape = ExtResource("1_visual")'),
                self.SCENE.replace('shape = ExtResource("2_collision")', 'shape = SubResource("2_collision")'),
                self.SCENE.replace('parent="Solid"', 'parent="Missing"'),
                self.SCENE.replace('parent="Solid"', 'parent="."'),
                self.SCENE.replace('instance=ExtResource("1_visual")', 'instance=ExtResource("missing")'),
                self.SCENE.replace('0, 0, 5.5)', '0, 0, 1e999)'),
                self.SCENE.replace('type="Marker3D"', 'type="Marker3D" type="Node3D"')):
            with self.subTest(scene=changed):
                self.scene.write_text(changed)
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))

    def test_resource_paths_cannot_escape_or_follow_symlinks(self):
        alias = self.project / "alias.glb"
        alias.symlink_to(self.glb)
        for target in ('res://../building.glb', 'res://nested/../building.glb', 'res://./building.glb',
                       'res://alias.glb', 'user://building.glb', '/tmp/building.glb', 'res://building.res'):
            with self.subTest(target=target):
                self.scene.write_text(self.SCENE.replace('res://building.glb', target))
                self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))
        self.assertFalse(GATE.inspect_static_resource(self.project / '..' / self.project.name / 'building.glb', self.project))

    def test_cycles_and_excessive_recursion_are_rejected(self):
        self.scene.write_text(self.wrapper('other.tscn'))
        (self.project / 'other.tscn').write_text(self.wrapper('building.tscn'))
        self.assertFalse(GATE.inspect_static_resource(self.scene, self.project))
        for i in range(17):
            target = f'deep_{i+1}.tscn' if i < 16 else 'building.glb'
            (self.project / f'deep_{i}.tscn').write_text(self.wrapper(target))
        self.assertFalse(GATE.inspect_static_resource(self.project / 'deep_0.tscn', self.project))

    def test_binary_or_unrecognized_resource_formats_remain_blocked(self):
        for name in ('collision.res', 'unknown.scn', 'unknown.gltf'):
            path = self.project / name
            path.write_bytes(b'not an inspected static resource')
            self.assertFalse(GATE.inspect_static_resource(path, self.project))


if __name__ == "__main__":
    unittest.main()
