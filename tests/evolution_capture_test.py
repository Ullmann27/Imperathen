"""Synthetic receipt/media fixtures test rejection and binding, never Godot QA.

No renderer, display server, gameplay process or APK is started by this suite.
Video decoding is separately tested with controlled ffprobe process results.
"""
import copy
from contextlib import redirect_stderr
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from cinematic import capture_evolution_snapshot as capture


class CaptureContracts(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.output = self.root / "capture"
        self.output.mkdir()
        self.source = {"source_commit": "a" * 40, "source_fingerprint": "b" * 64, "contract_sha256": {"fixture": "c" * 64}}
        identity = mock.patch.object(capture, "identity", return_value=self.source)
        identity.start()
        self.addCleanup(identity.stop)
        video = mock.patch.object(capture, "probe_video")
        self.video = video.start()
        self.addCleanup(video.stop)
        self.rows = {}
        for family, prefix in (("civil_youth", "hero_meshy_italia_civil_"), ("original_youth", "hero_meshy_italia_"), ("marcus", "marcus_quality_")):
            resources = ["assets/characters/" + prefix + str(level) + ".glb" for level in range(4)]
            for path in resources:
                self.asset(path)
            self.rows[family] = {"id": family, "status": "active", "resources": resources, "review_scope": ["fixture_scope"]}
        self.write(self.root / "quality/motion_contract.json", {"families": list(self.rows.values())})
        self.make_i01()
        for family in capture.FAMILIES:
            self.make_motion(family)
        self.make_opening()
        self.manifest = {"status": "captured_unreviewed", "capture_completed": True, "errors": [],
                         "source_before": copy.deepcopy(self.source), "source_after": copy.deepcopy(self.source),
                         "source_unchanged": True, "display": ":synthetic-contract-fixture",
                         "visual_quality_approved": False, "android_device_test": False, "measured_fps": False,
                         "jobs": list(capture.JOB_IDS)}
        self.seal()

    def write(self, path, value):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(value) + "\n")

    def asset(self, relative):
        path = self.root / "prototype" / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b"not a GLB; only a raw-resource hash fixture")
        return path

    def image(self, relative):
        path = self.output / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        Image.new("RGB", (32, 32), (56, 100, 144)).save(path)

    def job(self, name, marker):
        destination = self.output / name
        destination.mkdir()
        record = {"command": ["fixture-engine", "--display-driver", "x11"], "exit_code": 0, "timed_out": False}
        self.write(destination / "runtime-process.json", record)
        self.write(destination / "encoding-process.json", {"exit_code": 0, "timed_out": False})
        (destination / "runtime.log").write_text("Godot Engine v4.7.2.stable.fixture\n" + marker + "\n")
        (destination / "encoding.log").write_text("")
        (destination / "capture.mp4").write_bytes(b"not a video; probe_video is explicitly mocked in parser fixtures")

    def set_i01(self, result):
        self.write(self.output / "i01/i01-playthrough-result.json", result)
        (self.output / "i01/runtime.log").write_text("Godot Engine v4.7.2.stable.fixture\nI01_PLAYTHROUGH_RESULT " + json.dumps(result) + "\nI01_PLAYTHROUGH_PASS checks=1 failures=0\n")

    def make_i01(self):
        self.job("i01", "I01_PLAYTHROUGH_PASS")
        actors = {}
        for name, path in (("player", self.rows["civil_youth"]["resources"][0]), ("marcus", self.rows["marcus"]["resources"][0]),
                           ("julia", "assets/characters/frontier_parent_julia_0.glb"), ("silvanus", "assets/characters/frontier_parent_silvanus_0.glb")):
            raw = self.asset(path)
            actors[name] = {"present": True, "visible": True, "model_path": "res://" + path, "body_scene_path": "res://" + path,
                            "raw_sha256": capture.digest(raw), "visible_meshes": 1, "visible_skinned_meshes": 1, "bones": 35}
        result = {"checks": 1, "failures": [], "requested_marcus": True, "final": {"screen": "opening", "sequence_id": "i03_vid_a"},
                  "events": ["I-01.water.well"], "phases": [{"kind": "interaction", "water": "jug"}],
                  "observations": [{"label": "marcus_reached", "actors": actors}],
                  "water_capture": {"enabled": True, "display": "X11", "source_hz": 60, "every_ticks": 5,
                                    "fps": 12, "frames": 2, "gameplay_ticks": 10, "seconds": 10 / 60, "pattern": "water/frame-%05d.png"}}
        self.set_i01(result)
        for still in capture.STILLS:
            self.image("i01/" + still + ".png")
        for index in range(2):
            self.image("i01/water/frame-%05d.png" % index)

    def make_motion(self, family):
        job = "motion-" + family
        self.job(job, "MOTION_CAPTURE_RECORDED")
        row = self.rows[family]
        plan = {"family": family, "id": job, "kind": "person", "actor_paths": row["resources"], "subjects": row["resources"],
                "requested_scenarios": row["review_scope"], "limit_seconds": 0, "source_fingerprint": self.source["source_fingerprint"],
                "resource_sha256": {path: capture.digest(self.root / "prototype" / path) for path in row["resources"]}}
        self.write(self.output / job / "capture-plan.json", plan)
        actions = ["idle", "talk", "march", "run", "stop", "work", "hit", "lod", "death"]
        actions += ["attack", "block"] if family == "marcus" else ["unarmed"] * 12
        segments = [{"action": action, "completed": True, "first_frame": index, "frame_count": 1} for index, action in enumerate(actions)]
        receipt = {"family": family, "batch": job, "status": "captured_unreviewed", "errors": [],
                   "source_fingerprint": self.source["source_fingerprint"], "subjects_requested": row["resources"],
                   "requested_scenarios": row["review_scope"], "simulation_hz": 60, "playback_fps": 30,
                   "android_device_test": False, "measured_fps": False, "engine": "4.7.2.stable.fixture", "renderer": "gl_compatibility",
                   "observed_resources": row["resources"], "rendered_segments": segments, "frame_count": len(actions)}
        self.write(self.output / job / "rendered.json", receipt)
        for index, action in enumerate(actions):
            self.image(job + "/frames/frame-%06d.jpg" % index)
            self.image(job + "/shot-%02d-%s.png" % (index, action))

    def make_opening(self):
        self.job("opening", "OPENING_GRAPHICS_REVIEW []")
        receipt = {"errors": [], "status": "captured_unreviewed", "visual_quality_approved": False, "android_device_test": False,
                   "hardware_fps_claim": False, "initial_sequence": "i00_aquileia", "state_before_sha256": "a" * 64,
                   "state_after_sha256": "a" * 64, "player_unchanged": True, "renderer": "gl_compatibility",
                   "handoff": {"from_sequence": "i00_aquileia", "to_sequence": "childhood_home", "screen": "opening",
                               "opening_camera_current": True, "gameplay_camera_current": False},
                   "captures": [{"file": "history-to-childhood-home.png", "pixels": [32, 32]}],
                   "motion": {"playback_fps": 12, "excerpt": False, "captured_from_actual_renderer": True, "real_time_benchmark": False,
                              "stage_clock": "unpaused_explicit_film_time", "historical_frames": 10, "bone_change_frames": 9,
                              "wind_change_frames": 9, "beat_durations": [1 / 6] * 6, "frames": 12}}
        self.write(self.output / "opening/runtime-review.json", receipt)
        self.image("opening/history-to-childhood-home.png")
        for index in range(12):
            self.image("opening/motion/frame-%05d.png" % index)

    def seal(self):
        self.manifest["files"] = capture.files(self.output)
        self.write(self.output / capture.MANIFEST, self.manifest)

    def test_complete_fixture_binds_every_receipt_frame_and_video_without_approval(self):
        result = capture.validate_capture(self.root, self.output)
        self.assertEqual(self.video.call_count, 5)
        self.assertEqual(result["artifact_sha256"], capture.files(self.output))
        self.assertIs(result["visual_quality_approved"], False)

    def test_source_change_false_approval_and_missing_job_are_rejected(self):
        for key, value in (("source_after", {**self.source, "source_commit": "d" * 40}), ("visual_quality_approved", True),
                           ("display", "headless"), ("errors", ["failure"]), ("jobs", list(capture.JOB_IDS)[:-1])):
            with self.subTest(key=key):
                original = self.manifest[key]
                self.manifest[key] = value
                self.seal()
                with self.assertRaises(ValueError):
                    capture.validate_capture(self.root, self.output)
                self.manifest[key] = original

    def test_changed_bytes_and_missing_frames_are_rejected(self):
        frame = self.output / "i01/water/frame-00001.png"
        frame.unlink()
        with self.assertRaisesRegex(ValueError, "hashes"):
            capture.validate_capture(self.root, self.output)
        self.seal()
        with self.assertRaisesRegex(ValueError, "non-contiguous"):
            capture.validate_capture(self.root, self.output)

    def test_zero_exit_with_native_error_is_rejected(self):
        log = self.output / "opening/runtime.log"
        log.write_text(log.read_text() + "SCRIPT ERROR: native capture failed\n")
        self.seal()
        with self.assertRaisesRegex(ValueError, "contains errors"):
            capture.validate_capture(self.root, self.output)

    def test_water_receipt_requires_actual_frames_completion_and_actor_bytes(self):
        original = capture.read(self.output, "i01/i01-playthrough-result.json")
        for mutation in ("headless", "wrong_ticks", "not_marcus", "duplicate_event", "stale_actor"):
            with self.subTest(mutation=mutation):
                result = copy.deepcopy(original)
                if mutation == "headless": result["water_capture"]["display"] = "headless"
                if mutation == "wrong_ticks": result["water_capture"]["gameplay_ticks"] = 11
                if mutation == "not_marcus": result["final"]["sequence_id"] = "childhood_home"
                if mutation == "duplicate_event": result["events"].append("I-01.water.well")
                if mutation == "stale_actor": result["observations"][0]["actors"]["marcus"]["raw_sha256"] = "0" * 64
                self.set_i01(result)
                self.seal()
                with self.assertRaises(ValueError): capture.validate_capture(self.root, self.output)

    def test_motion_requires_actual_resources_complete_segments_and_no_errors(self):
        path = self.output / "motion-civil_youth/rendered.json"
        original = json.loads(path.read_text())
        for mutation in ("wrong_source", "missing_lod", "truncated", "errors"):
            with self.subTest(mutation=mutation):
                result = copy.deepcopy(original)
                if mutation == "wrong_source": result["source_fingerprint"] = "d" * 64
                if mutation == "missing_lod": result["observed_resources"] = result["observed_resources"][:-1]
                if mutation == "truncated": result["rendered_segments"][0]["completed"] = False
                if mutation == "errors": result["errors"] = ["fixture native error"]
                self.write(path, result)
                self.seal()
                with self.assertRaises(ValueError): capture.validate_capture(self.root, self.output)

    def test_opening_requires_moving_bones_and_real_childhood_handoff(self):
        path = self.output / "opening/runtime-review.json"
        original = json.loads(path.read_text())
        for mutation in ("frozen", "wrong_handoff", "partial"):
            with self.subTest(mutation=mutation):
                result = copy.deepcopy(original)
                if mutation == "frozen": result["motion"]["bone_change_frames"] = 0
                if mutation == "wrong_handoff": result["handoff"]["screen"] = "playing"
                if mutation == "partial": result["motion"]["excerpt"] = True
                self.write(path, result)
                self.seal()
                with self.assertRaises(ValueError): capture.validate_capture(self.root, self.output)

    def test_receipt_images_cannot_escape_the_hashed_artifact_closure(self):
        external = self.root / "external.png"
        Image.new("RGB", (32, 32)).save(external)
        path = self.output / "opening/runtime-review.json"
        original = json.loads(path.read_text())
        for name in ("../../external.png", str(external), str(self.output / "opening/history-to-childhood-home.png")):
            with self.subTest(name=name):
                result = copy.deepcopy(original)
                result["captures"].append({"file": name, "pixels": [32, 32]})
                self.write(path, result)
                self.seal()
                with self.assertRaisesRegex(ValueError, "relative PNG filename"):
                    capture.validate_capture(self.root, self.output)
        with self.assertRaisesRegex(ValueError, "canonical and relative"):
            capture.image_size(self.output, self.output / "opening/../../external.png")


class CaptureProcessBoundaries(unittest.TestCase):
    def test_missing_display_never_starts_a_process_or_creates_output(self):
        with tempfile.TemporaryDirectory() as work, mock.patch.dict("os.environ", {}, clear=True), mock.patch.object(capture, "run_logged") as process:
            output = Path(work) / "fresh"
            with self.assertRaisesRegex(ValueError, "existing DISPLAY"):
                capture.capture(Path(work), output, "fixture-engine", 10)
            process.assert_not_called()
            self.assertFalse(output.exists())

    def test_existing_output_cannot_be_reused(self):
        with tempfile.TemporaryDirectory() as work, mock.patch.dict("os.environ", {"DISPLAY": ":fixture"}), mock.patch.object(capture, "run_logged") as process:
            with self.assertRaisesRegex(ValueError, "fresh output"):
                capture.capture(Path(work), Path(work), "fixture-engine", 10)
            process.assert_not_called()

    def test_video_probe_rejects_bad_decode_frame_count_rate_and_dimensions(self):
        stream = {"width": 32, "height": 32, "nb_read_frames": "12", "avg_frame_rate": "12/1"}
        for changes, stderr in (({}, "decoder error"), ({"nb_read_frames": "11"}, ""),
                                ({"avg_frame_rate": "30/1"}, ""), ({"width": 64}, "")):
            result = subprocess.CompletedProcess([], 0, json.dumps({"streams": [{**stream, **changes}]}), stderr)
            with self.subTest(changes=changes, stderr=stderr), mock.patch.object(capture.shutil, "which", return_value="fixture-ffprobe"), mock.patch.object(capture.subprocess, "run", return_value=result):
                with self.assertRaises(ValueError): capture.probe_video(Path("fixture.mp4"), 12, 12, (32, 32))

    def test_timeout_keeps_a_failed_process_receipt(self):
        with tempfile.TemporaryDirectory() as work, mock.patch.object(capture.subprocess, "run", side_effect=subprocess.TimeoutExpired(["fixture-engine"], 10)):
            path = Path(work)
            with self.assertRaises(subprocess.TimeoutExpired):
                capture.run_logged(path, ["fixture-engine"], path, "runtime", {}, 10)
            receipt = json.loads((path / "runtime-process.json").read_text())
            self.assertTrue(receipt["timed_out"])
            self.assertIsNone(receipt["exit_code"])
            self.assertTrue((path / "runtime.log").is_file())


    def test_timeout_prints_partial_progress_without_marking_capture_successful(self):
        def stop_after_progress(command, **kwargs):
            kwargs["stdout"].write("outside retained tail\n" + "x" * 5000 + "\nI01_CAPTURE_PROGRESS water_readback\n")
            raise subprocess.TimeoutExpired(command, kwargs["timeout"])

        with tempfile.TemporaryDirectory() as work, mock.patch.object(capture.subprocess, "run", side_effect=stop_after_progress):
            path = Path(work)
            console = io.StringIO()
            with redirect_stderr(console), self.assertRaises(subprocess.TimeoutExpired):
                capture.run_logged(path, ["fixture-engine"], path, "runtime", {}, 10)
            self.assertIn("I01_CAPTURE_PROGRESS water_readback", console.getvalue())
            self.assertNotIn("outside retained tail", console.getvalue())
            self.assertIn("outside retained tail", (path / "runtime.log").read_text())
            self.assertTrue(json.loads((path / "runtime-process.json").read_text())["timed_out"])

    def test_no_capture_success_for_failed_renderer_with_reason(self):
        command = [sys.executable, "-c", "import sys; print('Cast blocked'); sys.exit(1)"]
        with tempfile.TemporaryDirectory() as work:
            path = Path(work)
            console = io.StringIO()
            with redirect_stderr(console), self.assertRaisesRegex(ValueError, "Capture subprocess failed"):
                capture.run_logged(path, command, path, "runtime", {}, 10)
            self.assertIn("Cast blocked", console.getvalue())
            receipt = json.loads((path / "runtime-process.json").read_text())
            self.assertEqual(receipt["exit_code"], 1)
            self.assertFalse(receipt["timed_out"])


if __name__ == "__main__":
    unittest.main()
