"""Fail-closed archive/source integration tests; fixtures are not audio approval."""
import copy
import importlib.util
import io
import json
from pathlib import Path
import stat
import subprocess
import tempfile
import unittest
from unittest import mock
import zipfile


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "nullstand_build_inputs", ROOT / "tools/integration/stage_nullstand_build_inputs.py")
stage = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(stage)


def encoded(value):
    return json.dumps(value).encode()


def successful_run():
    return {"id": stage.VOICE_RUN, "head_sha": stage.VOICE_SOURCE,
            "head_branch": stage.VOICE_BRANCH, "path": stage.VOICE_WORKFLOW,
            "status": "completed", "conclusion": "success",
            "head_repository": {"full_name": stage.REPOSITORY}}


class BuildInputTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

    def write(self, relative, data):
        target = self.root / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        return target

    def workplace_fixture(self):
        payload = {"proof/first.glb": b"fixture-original-one", "proof/second.glb": b"fixture-original-two"}
        pins = {Path(name).name: (stage.sha(data), len(data)) for name, data in payload.items()}
        patcher = mock.patch.dict(stage.WORKPLACE_FILES, pins, clear=True)
        patcher.start()
        self.addCleanup(patcher.stop)
        return payload

    def test_missing_runtime_builder_is_an_explicit_blocker_and_is_never_created(self):
        subprocess.run(["git", "init", "-q", str(self.root)], check=True)
        for relative in stage.REQUIRED_SOURCES[:-1]:
            self.write(relative, b"fixture source\n")
        subprocess.run(["git", "add", "."], cwd=self.root, check=True)
        with self.assertRaisesRegex(ValueError, "required tracked sources"):
            stage.preflight(self.root)
        self.assertFalse((self.root / stage.REQUIRED_SOURCES[-1]).exists())

    def test_preflight_requires_committed_inventory_and_full_suite_export_connections(self):
        subprocess.run(["git", "init", "-q", str(self.root)], check=True)
        for relative in stage.REQUIRED_SOURCES:
            self.write(relative, b"fixture source\n")
        self.write("tools/check_prototype.py", b'("authored_workplaces", "res://tests/authored_workplaces_test.gd")')
        self.write("prototype/export_presets.cfg", b'include_filter="assets/architecture/workplaces/*.json"')
        with self.assertRaises(ValueError):
            stage.preflight(self.root)
        subprocess.run(["git", "add", "."], cwd=self.root, check=True)
        self.assertEqual(set(stage.preflight(self.root)["required_integration_sources"]), set(stage.REQUIRED_SOURCES))
        self.write("tools/check_prototype.py", b"fixture without the new regression")
        with self.assertRaisesRegex(ValueError, "full regression suite"):
            stage.preflight(self.root)

    def test_original_asset_staging_is_exact_and_idempotent(self):
        payload = self.workplace_fixture()
        first = stage.stage_workplace_files(self.root, payload)
        second = stage.stage_workplace_files(self.root, {})
        self.assertEqual(first, second)
        self.assertFalse(first["release_approved"])
        for relative, data in payload.items():
            self.assertEqual((self.root / "prototype/assets/architecture/workplaces" / Path(relative).name).read_bytes(), data)

    def test_conflicting_existing_asset_blocks_all_new_writes(self):
        payload = self.workplace_fixture()
        first = self.write("prototype/assets/architecture/workplaces/first.glb", b"other authored revision")
        with self.assertRaisesRegex(ValueError, "another authored asset revision"):
            stage.stage_workplace_files(self.root, payload)
        self.assertEqual(first.read_bytes(), b"other authored revision")
        self.assertFalse(first.with_name("second.glb").exists())

    def test_duplicate_original_asset_and_symlink_are_rejected(self):
        payload = self.workplace_fixture()
        payload["another/first.glb"] = payload["proof/first.glb"]
        with self.assertRaisesRegex(ValueError, "Ambiguous"):
            stage.stage_workplace_files(self.root, payload)
        payload.pop("another/first.glb")
        original = self.write("outside.glb", payload["proof/first.glb"])
        target = self.root / "prototype/assets/architecture/workplaces/first.glb"
        target.parent.mkdir(parents=True)
        target.symlink_to(original)
        with self.assertRaises(ValueError):
            stage.stage_workplace_files(self.root, payload)

    def test_failed_or_changed_bake_cannot_reuse_an_old_receipt(self):
        payload = self.workplace_fixture()
        stage.stage_workplace_files(self.root, payload)
        directory = "prototype/assets/architecture/workplaces/"
        sites = []
        for filename, (checksum, _) in stage.WORKPLACE_FILES.items():
            name = Path(filename).stem
            scene = self.write(directory + name + ".tscn", b"fixture scene")
            collision = self.write(directory + name + "_collision.tres", b"fixture collision")
            sites.append({"id": name, "source_sha256": checksum, "triangles": 3, "collision_triangles": 3,
                          "collision_mode": "all_transformed_source_triangles", "static_bodies": 1,
                          "scene_sha256": stage.sha(scene.read_bytes()), "collision_sha256": stage.sha(collision.read_bytes())})
        manifest = {"passed": True, "errors": [], "scope": "offline_exact_authored_geometry_bake", "sites": sites}
        self.write(directory + "build_manifest.json", encoded(manifest))
        self.assertEqual(len(stage.validate_workplace_bake(self.root)["sites"]), 2)
        self.write(directory + "first_collision.tres", b"changed after bake")
        with self.assertRaisesRegex(ValueError, "actual bake receipt"):
            stage.validate_workplace_bake(self.root)

    def test_zip_member_paths_duplicates_and_links_are_rejected_before_extraction(self):
        for mode in ("parent", "absolute", "backslash", "alias_duplicate", "symlink"):
            archive = io.BytesIO()
            with zipfile.ZipFile(archive, "w") as zipped:
                if mode == "parent":
                    zipped.writestr("../outside", b"bad")
                elif mode == "absolute":
                    zipped.writestr("/outside", b"bad")
                elif mode == "backslash":
                    zipped.writestr("folder\\outside", b"bad")
                elif mode == "alias_duplicate":
                    zipped.writestr("one/./same", b"first")
                    zipped.writestr("one/same", b"second")
                else:
                    info = zipfile.ZipInfo("link")
                    info.external_attr = (stat.S_IFLNK | 0o777) << 16
                    zipped.writestr(info, b"outside")
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                stage.archive_files(archive.getvalue(), max_files=10, max_bytes=1000)

    def test_run_identity_must_remain_successful_and_exactly_pinned(self):
        stage.validate_voice_run(successful_run(), stage.VOICE_RUN)
        for key, value in (("status", "in_progress"), ("conclusion", "failure"),
                           ("head_sha", "f" * 40), ("head_branch", "another-branch"),
                           ("path", ".github/workflows/nullstand-voice-recovery.yml"),
                           ("head_repository", {"full_name": "other/repository"})):
            changed = {**successful_run(), key: value}
            with self.subTest(key=key), self.assertRaises(ValueError):
                stage.validate_voice_run(changed, stage.VOICE_RUN)
        with self.assertRaises(ValueError):
            stage.validate_voice_run({**successful_run(), "id": stage.VOICE_RUN + 1}, stage.VOICE_RUN + 1)

    def test_artifact_metadata_and_actual_zip_both_require_the_pin(self):
        archive = io.BytesIO()
        with zipfile.ZipFile(archive, "w") as zipped:
            zipped.writestr("fixture.txt", b"verified")
        data = archive.getvalue()
        pin = {"id": 123, "bytes": len(data), "sha256": stage.sha(data)}
        name = f"nullstand-reviewed-voice-proof-{stage.VOICE_RUN}"
        metadata = {"id": pin["id"], "name": name, "digest": "sha256:" + pin["sha256"],
                    "size_in_bytes": pin["bytes"], "expired": False,
                    "workflow_run": {"id": stage.VOICE_RUN, "head_sha": stage.VOICE_SOURCE}}
        api = mock.Mock()
        api.fetch.return_value = data
        with mock.patch.dict(stage.VOICE_ARCHIVES, {"proof": pin}, clear=True):
            self.assertEqual(stage.fetch_voice_artifact(api, metadata, successful_run(), name), {"fixture.txt": b"verified"})
            for key, value in (("id", 999), ("expired", True), ("digest", "sha256:" + "0" * 64),
                               ("workflow_run", {"id": 999, "head_sha": stage.VOICE_SOURCE})):
                with self.subTest(key=key), self.assertRaises(ValueError):
                    stage.fetch_voice_artifact(api, {**metadata, key: value}, successful_run(), name)
            api.fetch.return_value = data[:-1] + b"x"
            with self.assertRaisesRegex(ValueError, "immutable digest"):
                stage.fetch_voice_artifact(api, metadata, successful_run(), name)

    def voice_fixture(self):
        for relative in stage.VOICE_SCRIPTS:
            self.write("prototype/" + relative, b"extends SceneTree\n")
        line_id = "fixture-line"
        words = "Heute lernen wir gemeinsam."
        text_key = stage.sha(words.encode())[:16]
        targets = {line_id: ("fixture-speaker", text_key)}
        patcher = mock.patch.object(stage, "recovery_targets", return_value=targets)
        patcher.start()
        self.addCleanup(patcher.stop)
        # These bytes exercise integrity only; the unchanged downstream stager
        # performs the actual Ogg decode and recording/viseme contract checks.
        audio, visemes = b"OggS-fixture", b'{"fixture":"corrected onsets"}'
        line = {"line_id": line_id, "speaker_id": "fixture-speaker", "text": words, "text_key": text_key,
                "file": "lines/fixture.ogg", "visemes": "visemes/fixture.json",
                "sha256": stage.sha(audio), "visemes_sha256": stage.sha(visemes)}
        onset, log = b'{"derived":true}', b"DIALOGUE_LIPSYNC_PASS\n"
        receipt = {"technical_runtime_verified": True, "source_commit": stage.VOICE_SOURCE,
                   "run_id": stage.VOICE_RUN, "listening_approved": False, "physical_device_approved": False,
                   "onset_derivation_sha256": stage.sha(onset), "lipsync_log_sha256": stage.sha(log),
                   "lines": [{"line_id": line_id, "sha256": line["sha256"], "visemes_sha256": line["visemes_sha256"]}]}
        proof = {"source-commit.txt": stage.VOICE_SOURCE.encode(), "runtime-receipt.json": encoded(receipt),
                 "production-script-hashes.json": encoded(stage.production_script_hashes(self.root)),
                 "coverage-four.json": encoded({"accepted": 1, "missing_or_invalid": 0}),
                 "staged.json": encoded({"staged": 1, "remaining_unrecorded": 0,
                                         "rows": [{"visemes_sha256": "before-onset-derivation"}]}),
                 "onset-derivation.json": onset, "lipsync.log": log}
        candidates = {"runtime-receipt.json": encoded(receipt),
                      line_id + "/manifest.fragment.json": encoded({"language": "de", "lines": [line]}),
                      line_id + "/report.json": encoded({"accepted": [line_id], "speaker": line["speaker_id"]}),
                      line_id + "/" + line["file"]: audio, line_id + "/" + line["visemes"]: visemes}
        return proof, candidates

    def test_corrected_final_visemes_use_runtime_receipt_and_preserve_nonapprovals(self):
        proof, candidates = self.voice_fixture()
        result = stage.validate_voice_outputs(self.root, successful_run(), proof, candidates)
        self.assertTrue(result["technical_runtime_verified"])
        self.assertFalse(result["listening_approved"])
        self.assertFalse(result["physical_device_approved"])

    def test_changed_voice_bytes_proof_or_unrelated_fragment_are_rejected(self):
        proof, candidates = self.voice_fixture()
        for mode in ("audio", "visemes", "receipt", "unrelated", "lipsync", "source"):
            p, c = copy.deepcopy(proof), copy.deepcopy(candidates)
            if mode == "audio":
                c["fixture-line/lines/fixture.ogg"] += b"changed"
            elif mode == "visemes":
                c["fixture-line/visemes/fixture.json"] += b" "
            elif mode == "receipt":
                c["runtime-receipt.json"] = encoded({"technical_runtime_verified": True})
            elif mode == "unrelated":
                c["other/manifest.fragment.json"] = b"{}"
            elif mode == "lipsync":
                p["lipsync.log"] += b"ERROR: fixture\n"
            else:
                p["source-commit.txt"] = b"f" * 40
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                stage.validate_voice_outputs(self.root, successful_run(), p, c)

    def test_source_script_change_requires_a_fresh_review(self):
        proof, candidates = self.voice_fixture()
        self.write("prototype/" + stage.VOICE_SCRIPTS[0], b"extends SceneTree\n# changed runtime\n")
        with self.assertRaisesRegex(ValueError, "current checkout"):
            stage.validate_voice_outputs(self.root, successful_run(), proof, candidates)

    def test_changed_checkout_requires_new_runtime_proof_before_candidate_promotion(self):
        proof, candidates = self.voice_fixture()
        self.write("prototype/" + stage.VOICE_SCRIPTS[0], b"extends SceneTree\n# changed runtime\n")
        api = mock.Mock()
        artifacts = [{"name": f"nullstand-reviewed-voice-{kind}-{stage.VOICE_RUN}",
                      "id": index, "digest": "sha256:" + "a" * 64, "size_in_bytes": 1}
                     for index, kind in enumerate(("proof", "candidates"), 1)]
        api.json.side_effect = lambda path: {"artifacts": artifacts} if "/artifacts?" in path else successful_run()
        output = self.root / "candidate"
        evidence = self.root / "current-proof"
        with mock.patch.object(stage, "fetch_voice_artifact", side_effect=lambda *args: (
                proof if "-proof-" in args[-1] else candidates)):
            with self.assertRaisesRegex(ValueError, "fresh native Godot proof"):
                stage.stage_voices(self.root, api, stage.VOICE_RUN, output)
            self.assertFalse(output.exists())
            self.write("tools/integration/reprove_nullstand_voices.py",
                       b"def verify(*args): raise ValueError('native test failed')\n")
            with self.assertRaisesRegex(ValueError, "native test failed"):
                stage.stage_voices(self.root, api, stage.VOICE_RUN, output, godot="godot", evidence=evidence)
            self.assertFalse(output.exists())
            self.write("tools/integration/reprove_nullstand_voices.py", b"def verify(*args):\n"
                       b"    return {'technical_runtime_verified': True, 'production_script_hashes': {}}\n")
            with self.assertRaisesRegex(ValueError, "current script closure"):
                stage.stage_voices(self.root, api, stage.VOICE_RUN, output, godot="godot", evidence=evidence)
            self.assertFalse(output.exists())

    def test_receipt_merge_keeps_every_line_and_rejects_double_identity(self):
        base = self.write("base.json", encoded({"staged": 1, "rows": [{"line_id": "existing"}],
            "remaining_unrecorded": 1, "technical_only": True, "skipped": []}))
        extra = self.write("extra.json", encoded({"staged": 1, "rows": [{"line_id": "recovered"}],
            "remaining_unrecorded": 0, "technical_only": True, "skipped": []}))
        merged = stage.merge_receipts(base, extra)
        self.assertEqual([row["line_id"] for row in merged["rows"]], ["existing", "recovered"])
        self.assertEqual(merged["remaining_unrecorded"], 0)
        self.write("extra.json", encoded({"staged": 1, "rows": [{"line_id": "existing"}],
            "remaining_unrecorded": 0, "technical_only": True, "skipped": []}))
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            stage.merge_receipts(base, extra)


class WorkflowConnectionTests(unittest.TestCase):
    def test_build_and_visual_share_original_workplace_bake_and_runtime_gate(self):
        workflow = (ROOT / ".github/workflows/fold7-city-apk.yml").read_text()
        apk, visual = workflow.split("  actual-city-visual-review:", 1)
        for job in (apk, visual):
            self.assertIn("stage_nullstand_build_inputs.py preflight", job)
            self.assertIn("stage_nullstand_build_inputs.py workplaces", job)
            self.assertIn("tools/world/build_authored_workplaces.gd", job)
            self.assertIn("stage_nullstand_build_inputs.py verify-workplace-bake", job)
            self.assertIn("tools/world/bake_valdora_route_grid.gd", job)
            self.assertIn("IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1", job)
            self.assertIn("res://tests/authored_workplaces_test.gd", job)
            self.assertLess(job.index("tools/world/build_authored_workplaces.gd"), job.index("tools/rebake_melee_kicks.py"))
        self.assertIn("'integration/nullstand-four-chats-20261129'", apk)
        self.assertIn("'fix/nullstand-apk-build-20261129'", apk)
        self.assertIn(f"--run-id {stage.VOICE_RUN}", apk)
        self.assertLess(apk.index('stage_nullstand_build_inputs.py voices'), apk.index('stage_nullstand_build_inputs.py merge-receipts'))
        self.assertLess(apk.index('stage_nullstand_build_inputs.py merge-receipts'), apk.index('--measure-staged-onsets='))
        self.assertIn("--authored-dialogue artifacts/voice/authored.json", apk)
        self.assertIn("native_core engine_full motion_quality", apk)
        self.assertNotIn("--test-snapshot", apk)


if __name__ == "__main__":
    unittest.main()
