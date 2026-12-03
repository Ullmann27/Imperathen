"""Controlled receipts only; they do not represent game or Android acceptance."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import sys
from types import SimpleNamespace
from unittest.mock import patch

from tools.imperathen_delivery_quality import DENIED_CAST_DIGESTS, QualityError, REFERENCE_SHA256, verify

COMMIT = "a" * 40
FINGERPRINT = "b" * 64
ASSET = "c" * 64


def valid():
    ids = {
        "cast": ["julia", "marcus", "silvanus"],
        "motion": ["marcus/walk", "marcus/jog", "marcus/run", "marcus/sprint", "arena/action_reaction"],
        "grasp": ["julia/cup", "silvanus/cup"],
        "solids": ["walls", "closed_doors", "furniture", "well", "terrain"],
        "houses": ["baker_home"],
        "family": ["julia", "silvanus"],
    }
    metrics = {
        "cast": {"asset_sha256": ASSET, "approved_asset_sha256": ASSET, "visual_reference_match": True,
                 "old_or_generic": False, "distinct_identity": True, "actual_lods_reviewed": True},
        "motion": {"native_controller": True, "sample_fps": 60, "planted_slip_m": .01,
                   "solid_penetration_m": 0, "transition_or_action_complete": True},
        "grasp": {"real_meshes": True, "outer_thumb_contact": True, "entire_sweep_certified": True, "sample_fps": 60, "sampled_phases": ["approach", "hold", "release"],
                  "outer_finger_zones": 3, "palm_gap_m": .002, "penetrating_pairs": 0,
                  "vertices_inside_object_or_cup": 0, "hold_frames": 15},
        "solids": {"real_scene_geometry": True, "traversed": False, "unresolved_overlap": False,
                   "walk_run_sprint_tested": True},
        "houses": {"real_door": True, "enter_exit_reenter": True, "interior_walkable": True},
        "family": {"exact_named_actor": True, "dialogue_and_control_return": True, "mission_states_checked": True},
    }
    doc = {
        "schema_version": 1, "source_commit": COMMIT, "source_fingerprint": FINGERPRINT,
        "inventory_extractor": "native_loaded_world_v1", "inventory_closed": True,
        "inventory": ids,
        "cases": {cat: [{"id": i, "status": "pass", **metrics[cat]} for i in rows] for cat, rows in ids.items()},
    }

    for row in doc["cases"]["cast"]:
        row["asset_sha256"] = row["approved_asset_sha256"] = hashlib.sha256(row["id"].encode()).hexdigest()
        row["actual_scene_review_sha256"] = hashlib.sha256((row["id"]+"-review").encode()).hexdigest()
    return doc


class DeliveryQuality(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.p = Path(self.temp.name) / "world-release-quality.json"
        self.approved = Path(self.temp.name) / "approvals.json"
        known = {r["id"]: {"asset_sha256":r["asset_sha256"],
                          "actual_scene_review_sha256": r["actual_scene_review_sha256"]}
                 for r in valid()["cases"]["cast"]}
        self.approved.write_text(json.dumps({"reference_sha256":REFERENCE_SHA256,"accepted_assets":known}))

    def check(self, doc):
        self.p.write_text(json.dumps(doc))
        return verify(self.p, COMMIT, FINGERPRINT, self.approved)

    def test_exact_complete_receipt_is_bound(self):
        self.assertRegex(self.check(valid()), r"^[0-9a-f]{64}$")

    def test_missing_receipt_fails_closed(self):
        with self.assertRaisesRegex(QualityError, "missing"):
            verify(self.p, COMMIT, FINGERPRINT, self.approved)

    def test_stale_stand_is_rejected(self):
        d = valid(); d["source_commit"] = "d" * 40
        with self.assertRaisesRegex(QualityError, "source"):
            self.check(d)

    def test_near_cup_is_not_a_grasp_and_thumb_inside_is_red(self):
        for k, v in [("outer_finger_zones", 1), ("palm_gap_m", .017), ("vertices_inside_object_or_cup", 1),
                     ("penetrating_pairs", 1), ("hold_frames", 3), ("entire_sweep_certified", False), ("outer_thumb_contact", False)]:
            with self.subTest(k=k):
                d = valid(); d["cases"]["grasp"][0][k] = v
                with self.assertRaisesRegex(QualityError, "grasp"):
                    self.check(d)

    def test_old_model_and_unmatched_replacements_are_red(self):
        for k,v in [("old_or_generic", True), ("asset_sha256", "d" * 64), ("actual_lods_reviewed", False)]:
            with self.subTest(k=k):
                d=valid(); d["cases"]["cast"][0][k]=v
                with self.assertRaisesRegex(QualityError, "cast"):
                    self.check(d)

    def test_omitting_any_inventory_case_fails(self):
        for c in ("cast","motion","grasp","solids","houses","family"):
            with self.subTest(category=c):
                d=valid()
                d["inventory"][c].append("extra")
                with self.assertRaisesRegex(QualityError,c):
                    self.check(d)

    def test_skipped_floating_feet_locked_door_and_silence_fail(self):
        for c,k,v in [("motion","planted_slip_m",.08),("motion","status","skipped"),
                      ("solids","traversed",True),("houses","enter_exit_reenter",False),
                      ("family","dialogue_and_control_return",False)]:
            with self.subTest(category=c,key=k):
                d=valid(); d["cases"][c][0][k]=v
                with self.assertRaisesRegex(QualityError,c):
                    self.check(d)

    def test_a_pass_assertion_cannot_approve_an_unknown_cast(self):
        d=valid()
        d["cases"]["cast"][0]["asset_sha256"]=d["cases"]["cast"][0]["approved_asset_sha256"]="f"*64
        with self.assertRaisesRegex(QualityError, "cast"):
            self.check(d)

    def test_old_geometry_is_denied_even_if_renamed_and_reapproved(self):
        d=valid()
        row=d["cases"]["cast"][0]
        row["asset_sha256"]=row["approved_asset_sha256"]=sorted(DENIED_CAST_DIGESTS)[0]
        manifest=json.loads(self.approved.read_text())
        manifest["accepted_assets"][row["id"]]["asset_sha256"]=row["asset_sha256"]
        self.approved.write_text(json.dumps(manifest))
        with self.assertRaisesRegex(QualityError, "forbidden earlier model"):
            self.check(d)

    def test_incomplete_or_duplicate_inventory_is_red(self):
        d=valid(); d["inventory_closed"]=False
        with self.assertRaisesRegex(QualityError,"inventory"):
            self.check(d)
        d=valid(); d["inventory"]["houses"]=["baker_home","baker_home"]
        with self.assertRaisesRegex(QualityError,"houses"):
            self.check(d)


class MandatoryBuilderHook(unittest.TestCase):
    def setUp(self):
        sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
        self.addCleanup(sys.path.pop,0)
        sandbox=tempfile.TemporaryDirectory()
        self.addCleanup(sandbox.cleanup)
        self.root=Path(sandbox.name)
        (self.root/"prototype").mkdir()

    def test_canonical_release_and_test_snapshot_cannot_export_without_receipt(self):
        import build_android_prototype as builder
        framework={"project":self.root/"prototype"}
        for isolated in (False,True):
            with self.subTest(isolated=isolated):
                a=SimpleNamespace(motion_evidence=self.root/"evidence",renderer="compatibility",
                                  test_snapshot=isolated,qa_package=isolated)
                proof={"source_commit":COMMIT,"source_fingerprint":FINGERPRINT}
                with (patch.object(builder,"REPOSITORY",self.root),
                      patch.object(builder,"require_export",return_value=proof),
                      patch.object(builder,"require_test_snapshot",return_value=proof),
                      patch.object(builder,"gate_digest",return_value=ASSET),
                      patch.object(builder,"verify_build_source"),
                      patch.object(builder,"run") as process):
                    with self.assertRaisesRegex(builder.BuildError,"World release evidence is missing"):
                        builder.build(a,framework,{})
                    process.assert_not_called()
        self.assertEqual(list(self.root.rglob("*.apk")),[])

    def test_alternate_unreleased_exporter_cannot_distribute_without_receipt(self):
        import build_unreleased_city_qa as builder
        a=SimpleNamespace(output=self.root/"never.apk",expected_package=builder.QA_PACKAGE,
                          godot="unused",sdk_root=None,java_home=None,template_dir=None,
                          keystore=None,keystore_user="imperathen-qa")
        with (patch.object(builder,"REPOSITORY",self.root),
              patch.object(builder,"preflight",return_value=({"package":builder.PACKAGE},{})),
              patch.object(builder,"source_commit",return_value=COMMIT),
              patch.object(builder,"motion_fingerprint",return_value=FINGERPRINT),
              patch.object(builder,"run") as process):
            with self.assertRaisesRegex(builder.BuildError,"World release evidence is missing"):
                builder.build(a)
            process.assert_not_called()
        self.assertFalse(a.output.exists())


if __name__ == "__main__":
    unittest.main()
