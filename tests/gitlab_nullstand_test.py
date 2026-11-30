"""Transport/approval regression tests; these do not claim an engine or APK pass."""
from __future__ import annotations

import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile


ROOT = Path(__file__).resolve().parents[1]
SOURCE = Path(os.environ.get("IMPERATHEN_GITLAB_SOURCE_ROOT", str(ROOT)))
SPEC = importlib.util.spec_from_file_location("gitlab_nullstand_under_test", ROOT / "tools/ci/gitlab_nullstand.py")
CI = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CI)


class InputsTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.endpoint = "/actions/runs/46300809848"
        self.data = b'{"id":46300809848,"conclusion":"success"}\n'
        self.pin = {"url": "https://gitlab.com/api/v4/projects/89577832/packages/generic/test/20261130-source/run.json",
                    "bytes": len(self.data), "sha256": hashlib.sha256(self.data).hexdigest()}
        self.manifest = {"schema_version": 1, "repository": CI.REPOSITORY, "source_sha": CI.SOURCE_SHA,
                         "captured_at": "2026-11-29T00:00:00Z", "responses": {self.endpoint: self.pin}}
        self.lock = self.root / "inputs.json"
        self.cache = self.root / "cache"

    def api(self):
        self.lock.write_text(json.dumps(self.manifest))
        return CI.SnapshotAPI(self.lock, self.cache)

    def test_historical_metadata_is_byte_exact_and_never_current_approval(self):
        api = self.api()
        with patch.object(CI, "fetch_exact", return_value=self.data):
            self.assertEqual(api.json(self.endpoint), json.loads(self.data))
        self.assertEqual((self.cache / self.pin["sha256"]).read_bytes(), self.data)
        receipt = api.receipt()
        self.assertFalse(receipt["is_current_runtime_approval"])
        self.assertFalse(receipt["release_approved"])
        self.assertEqual(receipt["responses"][self.endpoint], self.pin)

    def test_cache_corruption_is_not_a_successful_recovery(self):
        api = self.api()
        (self.cache / self.pin["sha256"]).write_bytes(b"altered")
        with self.assertRaisesRegex(ValueError, "Cached input"):
            api.json(self.endpoint)

    def test_missing_endpoint_never_falls_back_to_live_or_unpinned_source(self):
        api = self.api()
        with patch.object(CI, "fetch_exact") as fetch:
            with self.assertRaisesRegex(ValueError, "Missing pinned"):
                api.json("/actions/runs/46195488078")
            fetch.assert_not_called()

    def test_original_validator_size_limit_remains_binding(self):
        api = self.api()
        with self.assertRaisesRegex(ValueError, "original validator"):
            api.fetch(self.endpoint, len(self.data) - 1)

    def test_unknown_source_revision_is_rejected(self):
        self.manifest["source_sha"] = "f" * 40
        with self.assertRaisesRegex(ValueError, "source"):
            self.api()

    def test_metadata_timestamp_cannot_claim_a_future_observation(self):
        self.manifest["captured_at"] = "2099-01-01T00:00:00Z"
        with self.assertRaisesRegex(ValueError, "past UTC"):
            self.api()

    def test_duplicate_metadata_fields_are_rejected(self):
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            CI.read_json(b'{"conclusion":"failure","conclusion":"success"}')

    def test_registry_is_bound_to_project_version_and_https(self):
        for url in (
            "http://gitlab.com/api/v4/projects/89577832/packages/generic/a/b/c",
            "https://gitlab.com.evil.test/api/v4/projects/89577832/packages/generic/a/b/c",
            "https://gitlab.com/api/v4/projects/1/packages/generic/a/b/c",
            "https://gitlab.com/api/v4/projects/89577832/packages/generic/a/latest/c",
            "https://gitlab.com/api/v4/projects/89577832/packages/generic/a/b/%2e%2e",
            "https://user:secret@gitlab.com/api/v4/projects/89577832/packages/generic/a/b/c",
            "https://gitlab.com/api/v4/projects/89577832/packages/generic/a/b/c?token=secret",
        ):
            with self.subTest(url=url), self.assertRaises(ValueError):
                CI.validate_registry_url(url)

    def test_archive_must_match_run_and_immutable_github_digest(self):
        run_id = 46131134266
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, "w") as archive:
            archive.writestr("manifest.fragment.json", "{}")
        payload = stream.getvalue()
        run = {"id": run_id, "status": "completed", "conclusion": "failure", "head_sha": "a" * 40,
               "head_branch": "test-source", "path": ".github/workflows/test.yml",
               "head_repository": {"full_name": CI.REPOSITORY}}
        item = {"id": 1, "name": "german-dialogue-test-46131134266", "size_in_bytes": len(payload),
                "digest": "sha256:" + hashlib.sha256(payload).hexdigest(), "expired": False,
                "workflow_run": {"id": run_id, "head_sha": "b" * 40, "head_branch": "test-source"}}

        class FakeAPI:
            def json(self, suffix):
                return {"total_count": 1, "artifacts": [item]} if "artifacts?" in suffix else run

            def fetch(self, suffix, limit):
                return payload

        arguments = {"run-id": run_id, "pattern": "german-dialogue-*-46131134266", "path": "artifacts/voice-candidates"}
        with self.assertRaisesRegex(ValueError, "identity"):
            CI.download_artifacts(self.root, CI.source_module(SOURCE), FakeAPI(), arguments)
        self.assertFalse((self.root / "artifacts/voice-candidates").exists())
        item["workflow_run"]["head_sha"] = run["head_sha"]
        item["digest"] = "sha256:" + "f" * 64
        with self.assertRaisesRegex(ValueError, "digest"):
            CI.download_artifacts(self.root, CI.source_module(SOURCE), FakeAPI(), arguments)

    def test_path_traversal_is_rejected_by_existing_archive_validator(self):
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, "w") as archive:
            archive.writestr("../outside.ogg", b"unsafe")
        with self.assertRaisesRegex(ValueError, "Unsafe"):
            CI.source_module(SOURCE).archive_files(stream.getvalue(), max_files=10, max_bytes=1000)


class GatesTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        (self.root / "artifacts").mkdir()

    def gate_table(self, gates):
        path = self.root / "artifacts/release-gates.tsv"
        path.write_text("gate\texit_code\n" + "".join(name + "\t" + str(code) + "\n" for name, code in gates))

    def test_missing_motion_gate_blocks_candidate_promotion(self):
        self.gate_table((name, 0) for name in CI.RELEASE_GATES if name != "motion_quality")
        with self.assertRaisesRegex(ValueError, "Every original"):
            CI.preserve_candidate(self.root, {})
        self.assertFalse((self.root / "artifacts/gitlab/candidate").exists())

    def test_failed_full_engine_gate_blocks_candidate_promotion(self):
        self.gate_table((name, 1 if name == "engine_full" else 0) for name in CI.RELEASE_GATES)
        with self.assertRaisesRegex(ValueError, "Every original"):
            CI.preserve_candidate(self.root, {})

    def test_duplicate_gate_cannot_replace_missing_gate(self):
        names = sorted(CI.RELEASE_GATES)
        names[-1] = names[0]
        self.gate_table((name, 0) for name in names)
        with self.assertRaisesRegex(ValueError, "Every original"):
            CI.check_release_gate_receipt(self.root)

    def test_passing_unit_fixture_is_still_not_delivery_approval(self):
        revision = "c" * 40
        candidate = self.root / "artifacts/gitlab/candidate/test-only.apk"
        candidate.parent.mkdir(parents=True)
        candidate.write_bytes(b"unit-test fixture, not an APK")
        for kind in CI.JOBS:
            CI.write_json(self.root / "artifacts/gitlab" / (kind + "-result.json"),
                          {"passed": True, "source_commit": revision, "workflow_sha256": CI.WORKFLOW_SHA256,
                           "candidate": {"apk": candidate.name, "apk_bytes": candidate.stat().st_size,
                                         "apk_sha256": CI.file_digest(candidate), "source_commit": revision,
                                         "technical_build_gates_passed": True}})
        with patch.dict(os.environ, {"CI_COMMIT_SHA": revision}):
            self.assertEqual(CI.summarize(self.root), 0)
        value = json.loads((self.root / "artifacts/gitlab/PIPELINE_STATUS.json").read_text())
        self.assertTrue(value["technical_jobs_passed"])
        self.assertFalse(value["release_approved"])
        self.assertIn("actual Android installation/execution", value["pending_acceptance"])

    def test_missing_candidate_bytes_fail_even_when_job_receipts_say_pass(self):
        revision = "c" * 40
        for kind in CI.JOBS:
            CI.write_json(self.root / "artifacts/gitlab" / (kind + "-result.json"),
                          {"passed": True, "source_commit": revision, "workflow_sha256": CI.WORKFLOW_SHA256})
        with patch.dict(os.environ, {"CI_COMMIT_SHA": revision}):
            self.assertEqual(CI.summarize(self.root), 1)

    def test_receipts_from_different_revision_fail_summary(self):
        for kind, revision in (("build", "a" * 40), ("visual", "b" * 40)):
            CI.write_json(self.root / "artifacts/gitlab" / (kind + "-result.json"),
                          {"passed": True, "source_commit": revision, "workflow_sha256": CI.WORKFLOW_SHA256})
        with patch.dict(os.environ, {"CI_COMMIT_SHA": "a" * 40}):
            self.assertEqual(CI.summarize(self.root), 1)

    def test_environment_file_cannot_replace_checkout_or_inject_commands(self):
        path = self.root / "workflow.env"
        path.write_text("GITHUB_SHA=forged\n")
        with self.assertRaisesRegex(ValueError, "environment"):
            CI.import_environment(path, {})
        path.write_text("KEYSTORE_ALIAS=$(touch /tmp/should-not-run)\n")
        environment = {}
        CI.import_environment(path, environment)
        self.assertEqual(environment["KEYSTORE_ALIAS"], "$(touch /tmp/should-not-run)")

    def test_workflow_pin_detects_removed_gate_even_with_valid_yaml(self):
        path = self.root / CI.WORKFLOW
        path.parent.mkdir(parents=True)
        data = (SOURCE / CI.WORKFLOW).read_bytes()
        path.write_bytes(data.replace(b"engine_full motion_quality", b"engine_full"))
        with self.assertRaisesRegex(ValueError, "workflow changed"):
            CI.workflow(self.root)

    def test_actual_complete_reference_workflow_is_accepted(self):
        value = CI.workflow(SOURCE)
        self.assertEqual(set(value["jobs"]), set(CI.JOBS.values()))

    def test_workflow_failure_exit_is_not_lost_by_log_collection(self):
        import time
        result = CI.execute_shell("printf 'expected-test-failure\\n'; exit 23", self.root,
                                  dict(os.environ), self.root / "failure.log", time.monotonic() + 10)
        self.assertEqual(result, 23)
        self.assertEqual((self.root / "failure.log").read_text(), "expected-test-failure\n")

    def test_source_receipt_rejects_forged_ci_revision(self):
        subprocess.run(["git", "init", "-q", str(self.root)], check=True)
        subprocess.run(["git", "-c", "user.name=CI test", "-c", "user.email=ci-test@example.invalid",
                        "commit", "--allow-empty", "-qm", "fixture"], cwd=self.root, check=True)
        with patch.dict(os.environ, {"GITLAB_CI": "true", "CI_PROJECT_ID": CI.PROJECT_ID,
                                    "CI_COMMIT_SHA": "a" * 40, "CI_API_V4_URL": "https://gitlab.com/api/v4"}):
            with self.assertRaisesRegex(ValueError, "actual matching"):
                CI.source_receipt(self.root)


if __name__ == "__main__":
    unittest.main()
