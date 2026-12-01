"""Synthetic inputs only: proves adapter behavior, not articy/Rokoko export quality."""
import copy
import json
import math
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools" / "integration"))
from authoring_review import inventory, sha
from authoring_candidates import dialogue_candidate, gait_candidate


def encoded(data):
    return json.dumps(data, ensure_ascii=False).encode()


class DialogueCandidateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.band = Path(self.temp.name)
        self.doc = {"schema_version": 1, "mission": "I-01", "steps": [
            {"id": "hello", "npc": "julia", "text": "Alt", "carried": {"add": ["coin"]},
             "options": [{"id": "yes", "label": "Ja"}, {"id": "no", "label": "Nein"}]},
            {"id": "move", "point": "gate", "text": ""}],
            "bridges": [{"id": "bridge", "npc": "julia", "text": "Brücke"}],
            "slice": {"steps": {"aside": {"npc": "julia", "text": "Nebenweg"}}}}
        (self.band / "index.json").write_bytes(encoded({"schema_version": 1, "order": ["I-01"]}))
        (self.band / "I-01.json").write_bytes(encoded(self.doc))
        self.source = {"Objects": [{"Id": "0x01", "Speaker": "0x02", "Text": "Neuer deutscher Dialog."}]}
        self.binding = {"object_pointer": "/Objects/0", "id_pointer": "/Id", "speaker_pointer": "/Speaker",
                        "text_pointer": "/Text", "source_id": "0x01", "source_speaker_id": "0x02",
                        "target": "I-01/step/hello", "target_npc": "julia", "old_text_sha256": sha(b"Alt")}
        inv = inventory(self.band)
        self.mapping = {"source_sha256": sha(encoded(self.source)), "save_order_sha256": inv["save_order_sha256"],
                        "target_files_sha256": inv["files_sha256"], "bindings": [self.binding]}

    def run_candidate(self):
        return dialogue_candidate(self.band, encoded(self.source), self.mapping)

    def update_source(self, key, value):
        self.source["Objects"][0][key] = value
        self.mapping["source_sha256"] = sha(encoded(self.source))

    def test_candidate_exact_only_text_changed(self):
        result = self.run_candidate()
        expected = copy.deepcopy(self.doc)
        expected["steps"][0]["text"] = self.source["Objects"][0]["Text"]
        self.assertEqual(result["candidate_mission_files"], {"I-01.json": expected})
        self.assertFalse(result["runtime_approved"])
        self.assertTrue(result["audio_review_required"])
        self.assertEqual(json.loads((self.band / "I-01.json").read_bytes()), self.doc)

    def test_bridge_supported(self):
        self.binding.update(target="I-01/bridge/bridge", old_text_sha256=sha("Brücke".encode()))
        self.assertEqual(self.run_candidate()["candidate_mission_files"]["I-01.json"]["bridges"][0]["text"], "Neuer deutscher Dialog.")

    def test_slice_supported(self):
        self.binding.update(target="I-01/slice/aside", old_text_sha256=sha(b"Nebenweg"))
        self.assertEqual(self.run_candidate()["candidate_mission_files"]["I-01.json"]["slice"]["steps"]["aside"]["text"], "Neuer deutscher Dialog.")

    def test_source_hash(self):
        self.mapping["source_sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "Wrong articy"):
            self.run_candidate()

    def test_save_order_hash(self):
        self.mapping["save_order_sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "Save order changed"):
            self.run_candidate()

    def test_target_changed(self):
        self.doc["steps"][0]["carried"] = {}
        (self.band / "I-01.json").write_bytes(encoded(self.doc))
        with self.assertRaisesRegex(ValueError, "Target bytes changed"):
            self.run_candidate()

    def test_source_identity(self):
        self.update_source("Id", "0x03")
        with self.assertRaisesRegex(ValueError, "Source ID mismatch"):
            self.run_candidate()

    def test_source_speaker(self):
        self.update_source("Speaker", "0x03")
        with self.assertRaisesRegex(ValueError, "Source speaker mismatch"):
            self.run_candidate()

    def test_target_speaker(self):
        self.binding["target_npc"] = "marcus"
        with self.assertRaisesRegex(ValueError, "Target NPC mismatch"):
            self.run_candidate()

    def test_old_text_hash(self):
        self.binding["old_text_sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "Old dialogue changed"):
            self.run_candidate()

    def test_non_dialogue(self):
        self.binding["target"] = "I-01/step/move"
        with self.assertRaisesRegex(ValueError, "Not an existing NPC"):
            self.run_candidate()

    def test_unknown_target(self):
        self.binding["target"] = "I-01/step/missing"
        with self.assertRaisesRegex(ValueError, "Unknown target"):
            self.run_candidate()

    def test_duplicate(self):
        self.mapping["bindings"].append(copy.deepcopy(self.binding))
        with self.assertRaisesRegex(ValueError, "Duplicate binding"):
            self.run_candidate()

    def test_markup_and_placeholder(self):
        for value in ("[b]Hallo[/b]", "<b>Hallo</b>", "Hallo %s", "Hallo {name}", "Hallo\x00"):
            with self.subTest(value=value):
                self.update_source("Text", value)
                with self.assertRaisesRegex(ValueError, "Markup/control"):
                    self.run_candidate()

    def test_conflicting_speaker_mapping(self):
        self.source["Objects"].append({"Id": "0x03", "Speaker": "0x04", "Text": "Andere Stimme"})
        self.mapping["source_sha256"] = sha(encoded(self.source))
        new = dict(self.binding, object_pointer="/Objects/1", source_id="0x03", source_speaker_id="0x04",
                   target="I-01/bridge/bridge", old_text_sha256=sha("Brücke".encode()))
        self.mapping["bindings"].append(new)
        with self.assertRaisesRegex(ValueError, "Conflicting speaker mapping"):
            self.run_candidate()

    def test_noop(self):
        self.update_source("Text", "Alt")
        with self.assertRaisesRegex(ValueError, "No dialogue change"):
            self.run_candidate()


# A deterministic artificial skeleton with 60 Hz travel and reciprocal limb swing.
# It is not a recorded or generated Rokoko clip, or a proposed shipping animation.
ROLES = ["hips", "neck"] + [s+"_"+j for s in ("L", "R") for j in ("hip", "knee", "ankle", "shoulder", "elbow", "hand")]


def bvh_fixture(mode="valid"):
    rows = []
    roles = []
    def joint(name, offset, children, root=False):
        roles.append(name)
        out = [f"{'ROOT' if root else 'JOINT'} {name}", "{", "OFFSET " + " ".join(map(str, offset)),
               "CHANNELS 6 Xposition Yposition Zposition Xrotation Yrotation Zrotation" if root else "CHANNELS 3 Xrotation Yrotation Zrotation"]
        for child in children:
            out.extend(joint(*child))
        return out + ["}"]
    children = [("neck", (0, 45, 0), [])]
    for side, sign in (("L", 1), ("R", -1)):
        children.append((side+"_hip", (12*sign, 0, 0), [(side+"_knee", (0,-45,0), [(side+"_ankle", (0,-45,0), [])])]))
        children.append((side+"_shoulder", (20*sign, 38, 0), [(side+"_elbow", (0,-26,0), [(side+"_hand", (0,-24,0), [])])]))
    hierarchy = joint("hips", (0,0,0), children, True)
    for i in range(61):
        wave = math.cos(2*math.pi*i/60)
        if mode == "reverse_phase": wave = -wave
        if mode == "bad_leg_loop" and i == 60: wave = 0
        x = 35*math.sin(math.pi*i/60) if mode == "curved" else 0
        z = 0 if mode == "stationary" else 120*i/60
        values = [x, 95, z, 0, 180 if mode == "mirrored" else 0, 0]
        for role in roles[1:]:
            angle = 0
            if role.endswith("_hip"): angle = (20 if role.startswith("L") else -20)*wave
            if role.endswith("_shoulder"): angle = (-12 if role.startswith("L") else 12)*wave
            if mode == "bad_arm_loop" and i == 60 and role == "L_shoulder": angle += 35
            values += [angle, 0, 0]
        rows.append(" ".join(map(str, values)))
    return ("\n".join(["HIERARCHY", *hierarchy, "MOTION", "Frames: 61", "Frame Time: 0.0166666666666667", *rows])+"\n").encode()


class GaitCandidateTests(unittest.TestCase):
    def setUp(self):
        self.raw = bvh_fixture()
        sample = {"pelvis": [0,0,0,1], "spine": [0,0,0,1], **{k: [0,-1,0] for k in ("upper_L", "lower_L", "upper_R", "lower_R")}}
        self.baseline = encoded({"schema": 1, "source_credit": "synthetic baseline", "source_url": "synthetic", "source_archive_sha256": "synthetic", "clips": {
            "march": {"stance_fraction": 0.53, "stride_per_leg": 1.8, "samples": [sample]*3},
            "run": {"stance_fraction": 0.32, "stride_per_leg": 3.2, "samples": [sample]*3}}})
        self.config = {"source_sha256": sha(self.raw), "baseline_sha256": sha(self.baseline), "up_axis": "Y",
                       "meters_per_unit": 0.01, "start_frame": 0, "end_frame": 60,
                       "clip": "march", "bones": {r:r for r in ROLES}}

    def build(self):
        return gait_candidate(self.raw, self.baseline, self.config)

    def fixture(self, mode):
        self.raw = bvh_fixture(mode)
        self.config["source_sha256"] = sha(self.raw)

    def test_output_schema_and_provenance(self):
        result = self.build()
        self.assertEqual(result["candidate_profile"]["schema"], 1)
        clip = result["candidate_profile"]["clips"]["march"]
        self.assertEqual(clip["source_frames"], [0,60])
        self.assertEqual(len(clip["samples"]), 61)
        self.assertAlmostEqual(clip["seconds"], 1)
        self.assertAlmostEqual(clip["stride_per_leg"], 1.2/0.9)
        self.assertFalse(result["runtime_approved"])
        self.assertFalse(result["foot_contacts_verified"])
        self.assertFalse(result["provider_provenance_verified"])

    def test_untouched_other_gait(self):
        self.assertEqual(self.build()["candidate_profile"]["clips"]["run"], json.loads(self.baseline)["clips"]["run"])

    def test_closed_normalized_samples(self):
        samples = self.build()["candidate_profile"]["clips"]["march"]["samples"]
        self.assertEqual(samples[0], samples[-1])
        self.assertEqual(set(samples[0]), {"pelvis", "spine", "upper_L", "lower_L", "upper_R", "lower_R"})
        for sample in samples:
            for k, v in sample.items():
                self.assertEqual(len(v), 4 if k in ("pelvis", "spine") else 3)
                self.assertAlmostEqual(sum(x*x for x in v), 1, places=6)
        self.assertNotEqual(samples[0]["upper_L"], samples[30]["upper_L"])

    def test_no_root_motion(self):
        self.assertNotIn("root_translation", self.build()["candidate_profile"]["clips"]["march"])

    def test_bvh_hash(self):
        self.config["source_sha256"] = "0"*64
        with self.assertRaisesRegex(ValueError, "Wrong BVH"):
            self.build()

    def test_baseline_hash(self):
        self.config["baseline_sha256"] = "0"*64
        with self.assertRaisesRegex(ValueError, "Wrong baseline"):
            self.build()

    def test_bad_baseline_vector(self):
        baseline = json.loads(self.baseline)
        baseline["clips"]["run"]["samples"][0]["pelvis"] = [0,0,0,0]
        self.baseline = encoded(baseline)
        self.config["baseline_sha256"] = sha(self.baseline)
        with self.assertRaisesRegex(ValueError, "Non-unit"):
            self.build()

    def test_bad_baseline_loop(self):
        baseline = json.loads(self.baseline)
        baseline["clips"]["run"]["samples"][-1]["upper_L"] = [0,0,1]
        self.baseline = encoded(baseline)
        self.config["baseline_sha256"] = sha(self.baseline)
        with self.assertRaisesRegex(ValueError, "loop is not closed"):
            self.build()

    def test_mixed_provenance(self):
        result = self.build()
        self.assertNotIn("source_archive_sha256", result["candidate_profile"])
        self.assertNotIn("source_url", result["candidate_profile"])
        self.assertEqual(result["baseline_provenance"]["source_archive_sha256"], "synthetic")

    def test_unknown_axis(self):
        self.config["up_axis"] = "Z"
        with self.assertRaisesRegex(ValueError, "Y-up"):
            self.build()

    def test_wrong_units(self):
        self.config["meters_per_unit"] = 1
        with self.assertRaisesRegex(ValueError, "unit scale"):
            self.build()

    def test_bad_frame(self):
        self.config["end_frame"] = 61
        with self.assertRaisesRegex(ValueError, "frame bounds"):
            self.build()

    def test_missing_bone(self):
        self.config["bones"]["neck"] = "missing"
        with self.assertRaisesRegex(ValueError, "bone absent"):
            self.build()

    def test_duplicate_bone(self):
        self.config["bones"]["neck"] = "hips"
        with self.assertRaisesRegex(ValueError, "duplicate bone"):
            self.build()

    def test_wrong_hierarchy(self):
        self.config["bones"]["L_elbow"], self.config["bones"]["R_elbow"] = "R_elbow", "L_elbow"
        with self.assertRaisesRegex(ValueError, "limb hierarchy"):
            self.build()

    def test_reverse_phase(self):
        self.fixture("reverse_phase")
        with self.assertRaisesRegex(ValueError, "right-foot-forward"):
            self.build()

    def test_incomplete_leg_cycle(self):
        self.fixture("bad_leg_loop")
        with self.assertRaisesRegex(ValueError, "phase"):
            self.build()

    def test_incomplete_arm_cycle(self):
        self.fixture("bad_arm_loop")
        with self.assertRaisesRegex(ValueError, "closure"):
            self.build()

    def test_curved_travel(self):
        self.fixture("curved")
        with self.assertRaisesRegex(ValueError, "Non-straight"):
            self.build()

    def test_mirrored(self):
        self.fixture("mirrored")
        with self.assertRaisesRegex(ValueError, "Mirrored"):
            self.build()

    def test_stationary(self):
        self.fixture("stationary")
        with self.assertRaisesRegex(ValueError, "travel/leg"):
            self.build()


if __name__ == "__main__":
    unittest.main()
