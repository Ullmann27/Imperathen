"""Small real-Git and publication controls; these are not engine or APK tests."""
from __future__ import annotations

from contextlib import ExitStack, redirect_stderr, redirect_stdout
import copy
import glob
import importlib.util
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import Mock, patch

import yaml

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("canonical_source_under_test", ROOT / "tools/ci/canonical_source.py")
CS = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CS)


def git(root: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *args],
                                   stderr=subprocess.DEVNULL, text=True).strip()


class FreshCheckoutTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.remote = self.base / "remote.git"
        self.remote.mkdir()
        git(self.remote, "init", "--bare", "--quiet")
        self.producer = self.base / "producer"
        self.producer.mkdir()
        git(self.producer, "init", "--quiet")
        git(self.producer, "config", "user.email", "transport-fixture@example.invalid")
        git(self.producer, "config", "user.name", "Canonical transport fixture")
        (self.producer / "source.txt").write_text("real versioned fixture bytes\n")
        git(self.producer, "add", "source.txt")
        git(self.producer, "commit", "--quiet", "-m", "first source fixture")
        self.sha = git(self.producer, "rev-parse", "HEAD")
        self.push()
        self.environment = CS.execution_environment({"PATH": os.environ["PATH"]})

    def push(self):
        git(self.producer, "push", "--quiet", str(self.remote), "HEAD:" + CS.CANONICAL_REF)

    def test_actual_fresh_checkout_binds_full_commit_and_tree(self):
        root = self.base / "fresh"
        with patch.object(CS, "CANONICAL_URL", str(self.remote)), patch.object(CS, "materialize") as materialize:
            value = CS.checkout_fresh(root, self.environment)
        materialize.assert_called_once_with(root, self.environment)
        self.assertEqual(value["resolved_commit"], self.sha)
        self.assertEqual(value["resolved_tree"], git(self.producer, "rev-parse", "HEAD^{tree}"))
        self.assertEqual(git(root, "rev-parse", "HEAD"), self.sha)
        self.assertEqual((root / "source.txt").read_bytes(), (self.producer / "source.txt").read_bytes())
        self.assertNotEqual(git(root, "rev-parse", "--abbrev-ref", "HEAD"), CS.CANONICAL_REF.removeprefix("refs/heads/"))

    def test_same_tree_new_commit_during_fetch_is_rejected(self):
        original = CS.remote_head
        calls = 0

        def racing(environment):
            nonlocal calls
            value = original(environment)
            calls += 1
            if calls == 1:
                git(self.producer, "commit", "--quiet", "--allow-empty", "-m", "different commit, identical tree")
                self.push()
            return value

        with patch.object(CS, "CANONICAL_URL", str(self.remote)), patch.object(CS, "remote_head", side_effect=racing), \
                patch.object(CS, "materialize"):
            with self.assertRaisesRegex(ValueError, "moved between readback and fetch"):
                CS.checkout_fresh(self.base / "raced", self.environment)
        self.assertNotEqual(git(self.producer, "rev-parse", "HEAD"), self.sha)

    def test_stale_checkout_and_failed_materialization_cannot_be_reused(self):
        old = self.base / "old"
        old.mkdir()
        (old / "prior.log").write_text("earlier evidence")
        with patch.object(CS, "remote_head") as read:
            with self.assertRaisesRegex(ValueError, "already exists"):
                CS.checkout_fresh(old, self.environment)
            read.assert_not_called()
        with patch.object(CS, "CANONICAL_URL", str(self.remote)), \
                patch.object(CS, "materialize", side_effect=ValueError("missing LFS payload")):
            with self.assertRaisesRegex(ValueError, "missing LFS"):
                CS.checkout_fresh(self.base / "incomplete", self.environment)

    def test_ambiguous_short_or_foreign_ref_output_is_rejected(self):
        for value in ("", self.sha[:8] + "\t" + CS.CANONICAL_REF,
                      self.sha + "\trefs/heads/main",
                      self.sha + "\t" + CS.CANONICAL_REF + "\n" + self.sha + "\t" + CS.CANONICAL_REF,
                      "g" * 40 + "\t" + CS.CANONICAL_REF):
            with self.subTest(value=value), self.assertRaises(ValueError):
                CS.parse_ref(value)
        self.assertEqual(CS.parse_ref(self.sha + "\t" + CS.CANONICAL_REF), self.sha)

    def test_real_ci_identity_is_unchanged_and_credentials_are_not_forwarded(self):
        incoming = {"PATH": os.environ["PATH"], "CI_COMMIT_SHA": "c" * 40, "GITLAB_CI": "true",
                    "CI_JOB_ID": "123", "CI_PIPELINE_ID": "456", "CI_JOB_TOKEN": "fixture-not-a-token",
                    "GITHUB_TOKEN": "fixture-not-a-token", "GH_TOKEN": "fixture-not-a-token",
                    "RENDER_API_KEY": "fixture-not-a-token", "IMPERATHEN_CANONICAL_REF": "refs/heads/main"}
        before = dict(incoming)
        result = CS.execution_environment(incoming)
        self.assertEqual(result["CI_COMMIT_SHA"], "c" * 40)
        self.assertEqual(result["CI_JOB_ID"], "123")
        self.assertEqual(result["CI_PIPELINE_ID"], "456")
        self.assertEqual(incoming, before)
        for name in ("CI_JOB_TOKEN", "GITHUB_TOKEN", "GH_TOKEN", "RENDER_API_KEY",
                     "GITHUB_SHA", "GITHUB_ACTIONS", "IMPERATHEN_CANONICAL_REF"):
            self.assertNotIn(name, result)
        self.assertEqual(CS.CANONICAL_REF, "refs/heads/integration/github-gitlab-quality-local-apk-20261130")


class CandidatePublicationTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.root = self.base / "source"
        self.output = self.base / "output"
        self.root.mkdir()
        self.output.mkdir()
        self.receipt = {"repository": CS.CI.REPOSITORY, "provider": "gitlab",
                        "ci_control_commit": "c" * 40, "ci_control_tree": "d" * 40,
                        "project_id": "89577832", "pipeline_id": "456",
                        "pipeline_url": CS.CI.GITLAB_URL + "/-/pipelines/456", "job_id": "123",
                        "job_url": CS.CI.GITLAB_URL + "/-/jobs/123",
                        "product_source_commit": "a" * 40, "product_source_tree": "b" * 40,
                        "source_tree_entries_sha256": "e" * 64}
        self.spec, self.job = CS.CI.recipe(ROOT, "playable-snapshot", "build", execute=True)
        records = []
        for index, step in enumerate(self.job["steps"]):
            record = {"index": index, "name": step.get("name", step.get("uses")),
                      "status": "passed", "exit_code": 0}
            if step.get("uses") == CS.CI.LEGACY.CHECKOUT:
                record["status"] = "canonical_github_source_verified"
            elif step.get("uses") == CS.CI.LEGACY.UPLOAD:
                record.update(status="provider_artifact_collection_required", is_upload_or_release_confirmation=False)
            records.append(record)
        self.result = {**self.receipt, "passed": True, "recipe": "playable-snapshot",
                       "job": self.spec["jobs"]["build"], "workflow": self.spec["path"],
                       "workflow_sha256": self.spec["sha256"],
                       "toolchain_unchanged_after_execution": True, "release_approved": False,
                       "same_commit_dual_platform_acceptance": False, "steps": records}

    def test_failed_stale_foreign_or_release_claimed_execution_is_rejected(self):
        variants = [("passed", False), ("recipe", "release"), ("workflow", "foreign-workflow.yml"),
                    ("workflow_sha256", "0" * 64),
                    ("toolchain_unchanged_after_execution", False), ("release_approved", True),
                    ("same_commit_dual_platform_acceptance", True)]
        variants.extend((key, "different") for key in self.receipt)
        for key, value in variants:
            result = copy.deepcopy(self.result)
            result[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                CS.publication_contract(result, self.receipt, self.job)

    def test_missing_or_failed_required_step_prevents_publication(self):
        for changed in ("missing", "failed", "optional", "wrong_index", "false_exit"):
            result = copy.deepcopy(self.result)
            if changed == "missing":
                result["steps"].pop(23)
            elif changed == "failed":
                result["steps"][23]["status"] = "skipped_after_required_failure"
            elif changed == "optional":
                result["steps"][23]["status"] = "original_optional_input_unavailable"
            elif changed == "wrong_index":
                result["steps"][23]["index"] = 24
            else:
                result["steps"][23]["exit_code"] = False
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                CS.publication_contract(result, self.receipt, self.job)

    def test_partial_failed_job_never_calls_apk_verification(self):
        self.result["passed"] = False
        with patch.object(CS.CI, "recipe", return_value=(self.spec, self.job)), \
                patch.object(CS.CI, "verify_candidate") as verify:
            with self.assertRaises(ValueError):
                CS.publish_candidate(self.root, self.output, self.receipt, self.result)
            verify.assert_not_called()
        self.assertFalse((self.output / "verified-candidate").exists())

    def test_publication_io_reads_actual_bytes_without_claiming_an_apk_test(self):
        # Deliberately non-APK bytes: the verifier is mocked for this transfer-only test.
        # Real APK/package/signature verification remains in the unmocked runtime adapter.
        mobile = self.root / "artifacts/mobile"
        mobile.mkdir(parents=True)
        apk = mobile / "IMPERATHEN-transport-fixture.apk"
        apk.write_bytes(b"not an Android package; transfer unit fixture only\n")
        for path in (apk.with_suffix(".build.json"), apk.with_suffix(".validation.json"),
                     mobile / "DELIVERY_STATUS.json", mobile / "certificate-proof.txt",
                     mobile / "SHA256SUMS.txt"):
            path.write_text("transport-only fixture\n")
        candidate = {"path": apk.relative_to(self.root).as_posix(), "bytes": apk.stat().st_size,
                     "sha256": CS.CI.sha256(apk), "release_approved": False}
        self.result["candidate"] = candidate
        with patch.object(CS.CI, "recipe", return_value=(self.spec, self.job)), \
                patch.object(CS.CI, "verify_candidate", return_value=candidate):
            publication = CS.publish_candidate(self.root, self.output, self.receipt, self.result)
        copied = self.output / "verified-candidate" / apk.name
        self.assertEqual(copied.read_bytes(), apk.read_bytes())
        self.assertEqual(copied.stat().st_ino, apk.stat().st_ino)
        self.assertEqual(publication["download_readback"], "not_yet_performed")
        self.assertFalse(publication["release_approved"])
        self.assertFalse(publication["same_commit_dual_platform_acceptance"])
        self.assertFalse((self.output / ".candidate-staging").exists())

    def run_candidate_controller(self, *, retention_result=None, capture_status="copied_and_verified"):
        # Exercise the controller's real candidate branch. Heavy build/network work
        # is mocked; this is an environment handoff regression, not an APK test.
        control = Path(tempfile.mkdtemp(prefix="controller-", dir=self.base))
        source = control / "canonical-job-source"
        output = control / "artifacts/canonical-source-candidate"
        token = "transport-fixture-secret-value"
        incoming = {"CI_PROJECT_DIR": str(control), "PATH": os.environ["PATH"],
                    "JAVA_HOME": "/unavailable/system/jdk", "CI_JOB_TOKEN": token,
                    "GITHUB_TOKEN": token, "TOKEN_ALIAS": token}
        toolchain = {"toolchain": {
            "java_home": str(control / "canonical-job-tools/jdk-pinned"),
            "android_sdk_root": str(control / "canonical-job-tools/sdk-pinned"),
        }}
        seen_environments = []

        def fresh(root, environment):
            seen_environments.append(dict(environment))
            root.mkdir()
            (root / "tools/ci").mkdir(parents=True)
            (root / "tools/ci/canonical_source.py").write_bytes(Path(CS.__file__).read_bytes())
            (root / "tests").mkdir()
            for name in ("cloud_workflow_test.py", "cloud_candidate_status_test.py",
                         "canonical_source_test.py", "gitlab_candidate_package_test.py",
                         "apk_registry_retention_test.py", "qa_signing_backup_test.py"):
                (root / "tests" / name).write_text("# handoff fixture; not executed\n")
            return {"resolved_commit": self.receipt["product_source_commit"],
                    "resolved_tree": self.receipt["product_source_tree"]}

        def command(arguments, root, environment, log, timeout):
            seen_environments.append(dict(environment))
            log.parent.mkdir(parents=True, exist_ok=True)
            log.write_text("Ran 1 test in 0.001s\n")
            if "--receipt" in arguments:
                Path(arguments[arguments.index("--receipt") + 1]).write_text(
                    json.dumps({"provider": "gitlab", "complete": True}))

        def run_job(root, recipe, kind, receipt, execution, environment, actual_toolchain):
            seen_environments.append(dict(environment))
            self.assertEqual(actual_toolchain, toolchain)
            execution.mkdir(parents=True)
            (execution / "result.json").write_text(json.dumps(self.result))
            return 0

        publisher = Mock()
        version = self.receipt["product_source_commit"] + "-" + self.receipt["job_id"]
        download_url = "https://gitlab.com/api/v4/projects/89577832/packages/generic/imperathen-qa-apk/" + version + "/IMPERATHEN-fixture.apk"
        publisher.publish.return_value = {
            "complete_readback": True, "package_id": 101, "package_version": version,
            "download_url": download_url, "apk": {"download_url": download_url},
            "files": [{"role": "apk", "download_url": download_url}],
        }
        retention = Mock()
        retention.guard.return_value = retention_result if retention_result is not None else {
            "rotation_complete": True, "current_package_id": 101, "current_state": "retained",
            "retained": [{"package_id": 101, "version": version}],
        }
        modules = {"imperathen_registry_publisher": publisher,
                   "imperathen_registry_retention": retention}

        with ExitStack() as stack:
            stack.enter_context(patch.dict(os.environ, {
                "JAVA_HOME": "/wrong/inherited/jdk", "CI_JOB_TOKEN": token, "TOKEN_ALIAS": token}))
            stack.enter_context(patch.object(CS.CI, "provider_identity", return_value=self.receipt))
            stack.enter_context(patch.object(CS, "checkout_fresh", side_effect=fresh))
            stack.enter_context(patch.object(CS.CI, "source_receipt", return_value=self.receipt))
            preflight = stack.enter_context(patch.object(CS, "registry_preflight", return_value={
                "package_metadata_read_verified": True, "write_permission_tested": False}))
            stack.enter_context(patch.object(CS.CI, "recipe", return_value=(self.spec, self.job)))
            stack.enter_context(patch.object(CS, "run_control", side_effect=command))
            stack.enter_context(patch.object(CS.CI, "toolchain_receipt", return_value=toolchain))
            stack.enter_context(patch.object(CS.CI, "run_job", side_effect=run_job))
            stack.enter_context(patch.object(CS, "collect_diagnostics", return_value={
                "evolution_capture": {"status": capture_status}}))
            stack.enter_context(patch.object(CS, "remote_head",
                                            return_value=self.receipt["product_source_commit"]))
            stack.enter_context(patch.object(CS, "publish_candidate", return_value={"fixture": "publication"}))
            stack.enter_context(patch.object(CS.CI, "_module", side_effect=lambda name, path: modules[name]))
            stack.enter_context(redirect_stdout(io.StringIO()))
            stack.enter_context(redirect_stderr(io.StringIO()))
            code = CS.execute("candidate", incoming)

        registry_path = output / "registry-receipt.json"
        preflight.assert_called_once_with(source, self.receipt, token)
        signer = Path(toolchain["toolchain"]["android_sdk_root"]) / "build-tools/35.0.1/apksigner"
        expected = {"JAVA_HOME": toolchain["toolchain"]["java_home"],
                    "PATH": os.defpath, "LANG": "C.UTF-8"}
        if capture_status == "copied_and_verified":
            retention.guard.assert_called_once_with(
                registry_path, signer, output / "registry-retention.json",
                apply=True, token=token, signer_environment=expected)
        else:
            retention.guard.assert_not_called()
        for environment in [expected, *seen_environments]:
            self.assertNotIn(token, environment.values())
            self.assertNotIn("CI_JOB_TOKEN", environment)
            self.assertNotIn("TOKEN_ALIAS", environment)
        self.assertEqual(incoming["JAVA_HOME"], "/unavailable/system/jdk")
        manifest = json.loads((output / "job.json").read_text())
        if capture_status == "copied_and_verified":
            self.assertEqual(manifest["registry_retention"], retention.guard.return_value)
        else:
            self.assertNotIn("registry_retention", manifest)
        return code, manifest, publisher

    def test_candidate_execution_passes_only_pinned_jdk_environment_to_registry_guard(self):
        code, manifest, publisher = self.run_candidate_controller()
        self.assertEqual(code, 0)
        self.assertTrue(manifest["passed"])
        self.assertEqual(manifest["registry"]["download_url"], publisher.publish.return_value["download_url"])

    def test_retired_input_after_successful_rotation_cannot_return_a_current_download(self):
        retired = {"rotation_complete": True, "current_package_id": 101, "current_state": "retired",
                   "retained": [{"package_id": value, "version": "b" * 40 + "-" + str(value)}
                                for value in range(106, 101, -1)]}
        code, manifest, publisher = self.run_candidate_controller(retention_result=retired)
        self.assertEqual(code, 1)
        self.assertFalse(manifest["passed"])
        self.assertEqual(manifest["registry"]["delivery_status"], "retired")
        self.assertFalse(manifest["registry"]["download_available"])
        self.assertNotIn("download_url", json.dumps(manifest["registry"]))
        publisher.publish.assert_called_once()

    def test_missing_ambiguous_or_different_retained_version_cannot_confirm_download(self):
        version = self.receipt["product_source_commit"] + "-" + self.receipt["job_id"]
        cases = [[], [{"package_id": 101, "version": "different"}],
                 [{"package_id": 101, "version": version}] * 2]
        for rows in cases:
            with self.subTest(rows=rows):
                guard = {"rotation_complete": True, "current_package_id": 101,
                         "current_state": "retained", "retained": rows}
                code, manifest, publisher = self.run_candidate_controller(retention_result=guard)
                self.assertEqual(code, 1)
                self.assertFalse(manifest["passed"])
                self.assertFalse(manifest["registry"]["download_available"])
                self.assertNotIn("download_url", json.dumps(manifest["registry"]))
                publisher.publish.assert_called_once()

    def test_diagnostic_collection_excludes_packages_and_rejects_symlink_escape(self):
        directory = self.root / "artifacts/snapshot-core"
        directory.mkdir(parents=True)
        (directory / "actual.json").write_text('{"fixture":"diagnostic bytes"}\n')
        (directory / "private.jks").write_bytes(b"not a real key")
        (directory / "partial.apk").write_bytes(b"not an apk")
        value = CS.collect_diagnostics(self.root, self.output)
        self.assertEqual([row["path"] for row in value["files"]], ["artifacts/snapshot-core/actual.json"])
        self.assertEqual(len(value["omitted_files"]), 2)
        (directory / "escape.json").symlink_to(self.base / "outside.json")
        (self.base / "outside.json").write_text("{}")
        other = self.base / "other"
        other.mkdir()
        with self.assertRaisesRegex(ValueError, "escapes"):
            CS.collect_diagnostics(self.root, other)

    def test_candidate_cannot_publish_without_complete_retained_capture_media(self):
        for status in ("not_available", "incomplete", "rejected"):
            with self.subTest(status=status):
                code, manifest, publisher = self.run_candidate_controller(capture_status=status)
                self.assertEqual(code, 1)
                self.assertFalse(manifest["passed"])
                self.assertIn("Evolution media were not retained", manifest["error"])
                publisher.publish.assert_not_called()


class CaptureDiagnosticTransferTest(unittest.TestCase):
    """Real byte-copy/readback checks; native rendering/decoding is mocked here."""

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.base = Path(temporary.name)
        self.root = self.base / "source"
        self.output = self.base / "output"
        self.output.mkdir()
        self.capture = self.root / CS.EVOLUTION_CAPTURE
        self.capture.mkdir(parents=True)
        self.log = self.root / "artifacts/snapshot-core/failed-build.log"
        self.log.parent.mkdir(parents=True)
        self.log.write_text("actual transfer fixture log; no native build was run\n")
        names = [name + "/capture.mp4" for name in
                 ("i01", "motion-civil_youth", "motion-original_youth", "motion-marcus", "opening")]
        names += ["motion-" + name + "/frames/frame-000000.jpg" for name in
                  ("civil_youth", "original_youth", "marcus")]
        names += ["i01/water/frame-00000.png", "opening/history-to-childhood-home.png",
                  "i01/runtime.log", "opening/runtime-review.json"]
        self.bound = {}
        for relative in names:
            path = self.capture / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(("synthetic transfer bytes, not real media: " + relative + "\n").encode())
            self.bound[relative] = {"sha256": CS.CI.sha256(path), "bytes": path.stat().st_size}
        self.manifest = self.capture / "capture-manifest.json"
        self.manifest.write_text(json.dumps({"capture_completed": True, "status": "captured_unreviewed",
                                              "files": self.bound}) + "\n")
        self.proof = {"status": "captured_unreviewed", "visual_quality_approved": False,
                      "artifact_sha256": self.bound, "manifest_sha256": CS.CI.sha256(self.manifest)}
        self.validator = Mock()
        self.validator.validate_capture.return_value = self.proof
        module = patch.object(CS.CI, "_module", return_value=self.validator)
        module.start()
        self.addCleanup(module.stop)

    def collected(self, relative):
        return self.output / "evidence" / CS.EVOLUTION_CAPTURE / relative

    def check_failed_log_survives(self):
        copied = self.output / "evidence" / self.log.relative_to(self.root)
        self.assertEqual(copied.read_bytes(), self.log.read_bytes())

    def test_final_manifest_transfers_all_five_videos_frames_and_receipts(self):
        result = CS.collect_diagnostics(self.root, self.output)
        self.validator.validate_capture.assert_called_once_with(self.root, self.capture)
        self.assertEqual(result["evolution_capture"]["status"], "copied_and_verified")
        self.assertFalse(result["evolution_capture"]["visual_quality_approved"])
        self.assertEqual(result["evolution_capture"]["manifest_sha256"], self.proof["manifest_sha256"])
        self.assertEqual(result["evolution_capture"]["files"], len(self.bound) + 1)
        for relative, expected in self.bound.items():
            target = self.collected(relative)
            self.assertEqual(target.read_bytes(), (self.capture / relative).read_bytes())
            self.assertEqual(CS.CI.sha256(target), expected["sha256"])
            self.assertEqual(target.stat().st_size, expected["bytes"])
        self.assertEqual(self.collected("capture-manifest.json").read_bytes(), self.manifest.read_bytes())
        self.assertEqual(len(list(self.output.rglob("*.mp4"))), 5)
        self.assertEqual(len(list(self.output.rglob("*.jpg"))), 3)
        self.check_failed_log_survives()

    def test_media_admission_is_not_a_global_suffix_allowlist(self):
        foreign = self.root / "artifacts/visual/foreign.mp4"
        foreign.parent.mkdir()
        foreign.write_bytes(b"not bound to the capture")
        unbound = self.capture / "unbound.jpg"
        unbound.write_bytes(b"a new unbound file after native validation")
        result = CS.collect_diagnostics(self.root, self.output)
        self.assertEqual(result["evolution_capture"]["status"], "copied_and_verified")
        self.assertEqual({row["path"] for row in result["omitted_files"]},
                         {foreign.relative_to(self.root).as_posix(), unbound.relative_to(self.root).as_posix()})
        self.assertFalse(self.collected("unbound.jpg").exists())
        self.assertFalse((self.output / "evidence/artifacts/visual/foreign.mp4").exists())

    def test_missing_manifest_preserves_failure_logs_without_admitting_media(self):
        self.manifest.unlink()
        result = CS.collect_diagnostics(self.root, self.output)
        self.assertEqual(result["evolution_capture"]["status"], "incomplete")
        self.validator.validate_capture.assert_not_called()
        self.assertFalse(list(self.output.rglob("*.mp4")))
        self.assertFalse(list(self.output.rglob("*.jpg")))
        self.check_failed_log_survives()

    def test_incomplete_capture_preserves_failure_logs_without_admitting_media(self):
        self.manifest.write_text('{"capture_completed":false,"errors":["native failure"]}\n')
        result = CS.collect_diagnostics(self.root, self.output)
        self.assertEqual(result["evolution_capture"]["status"], "incomplete")
        self.validator.validate_capture.assert_not_called()
        self.assertFalse(list(self.output.rglob("*.mp4")))
        self.check_failed_log_survives()

    def test_invalid_native_capture_still_retains_failed_job_logs(self):
        self.validator.validate_capture.side_effect = ValueError("bad native frames or source identity")
        result = CS.collect_diagnostics(self.root, self.output)
        self.assertEqual(result["evolution_capture"]["status"], "rejected")
        self.assertIn("bad native frames", result["evolution_capture"]["error"])
        self.assertFalse(list(self.output.rglob("*.mp4")))
        self.check_failed_log_survives()

    def test_missing_bound_video_rejects_transfer_and_preserves_failed_job_logs(self):
        (self.capture / "opening/capture.mp4").unlink()
        result = CS.collect_diagnostics(self.root, self.output)
        self.assertEqual(result["evolution_capture"]["status"], "rejected")
        self.assertFalse(list(self.output.rglob("*.mp4")))
        self.check_failed_log_survives()

    def test_symlink_media_cannot_be_copied(self):
        source = self.capture / "opening/capture.mp4"
        outside = self.base / "outside.mp4"
        source.replace(outside)
        source.symlink_to(outside)
        result = CS.collect_diagnostics(self.root, self.output)
        self.assertEqual(result["evolution_capture"]["status"], "rejected")
        self.assertFalse(self.collected("opening/capture.mp4").exists())
        self.check_failed_log_survives()

    def test_manifest_paths_cannot_escape_or_include_private_file_types(self):
        for relative in ("../outside.mp4", "/absolute.mp4", "opening/../capture.mp4", "./capture.mp4", "private.jks"):
            with self.subTest(relative=relative):
                # Each attempted transfer has its own output directory.
                self.output = self.base / ("output-" + str(len(list(self.base.iterdir()))))
                self.output.mkdir()
                if relative == "private.jks":
                    (self.capture / relative).write_bytes(b"synthetic private fixture")
                self.proof["artifact_sha256"] = {relative: {"sha256": "a" * 64, "bytes": 1}}
                result = CS.collect_diagnostics(self.root, self.output)
                self.assertEqual(result["evolution_capture"]["status"], "rejected")
                self.assertFalse(list(self.output.rglob("*.mp4")))
                self.assertFalse(list(self.output.rglob("*.jks")))
                self.check_failed_log_survives()

    def test_media_tampering_after_validation_cannot_pass_copy_readback(self):
        (self.capture / "opening/capture.mp4").write_bytes(b"changed after the sealed native receipt")
        with self.assertRaisesRegex(ValueError, "Capture copy differs"):
            CS.collect_diagnostics(self.root, self.output)

    def test_corrupted_destination_cannot_pass_copy_readback(self):
        original = shutil.copyfile

        def corrupt(source, target):
            result = original(source, target)
            if Path(source) == self.capture / "opening/capture.mp4":
                Path(target).write_bytes(b"corrupt destination fixture")
            return result

        with patch.object(CS.shutil, "copyfile", side_effect=corrupt), self.assertRaisesRegex(ValueError, "Diagnostic copy differs"):
            CS.collect_diagnostics(self.root, self.output)


class RegistryPreflightTest(unittest.TestCase):
    def publisher(self):
        publisher = Mock()
        publisher.PACKAGE_NAME = "imperathen-qa-apk"
        publisher.API_ROOT = "/api/v4/projects/89577832/packages"
        publisher.actual_job.return_value = {"id": 123, "project_id": 89577832}
        publisher.RegistryClient.return_value.list_all.return_value = [
            {"id": 1, "name": "imperathen-qa-apk", "package_type": "generic", "version": "fixture-1"},
            {"id": 2, "name": "imperathen-qa-apk-not-managed", "package_type": "generic", "version": "fixture-2"},
        ]
        return publisher

    def test_preflight_reads_actual_job_and_complete_fixed_namespace_without_writes(self):
        publisher = self.publisher()
        receipt = {"job_id": "123", "pipeline_id": "456", "ci_control_commit": "c" * 40}
        with patch.object(CS.CI, "_module", return_value=publisher):
            result = CS.registry_preflight(ROOT, receipt, "unit-transport-token")
        client = publisher.RegistryClient.return_value
        publisher.RegistryClient.assert_called_once_with("unit-transport-token")
        publisher.actual_job.assert_called_once_with(client, receipt)
        client.list_all.assert_called_once_with(publisher.API_ROOT, {
            "package_type": "generic", "package_name": publisher.PACKAGE_NAME})
        self.assertEqual(result["existing_packages"], [{"id": 1, "version": "fixture-1"}])
        self.assertTrue(result["package_metadata_read_verified"])
        for key in ("write_permission_tested", "apk_download_verified", "retention_verified", "release_approved"):
            self.assertFalse(result[key])
        self.assertNotIn("unit-transport-token", json.dumps(result))
        self.assertEqual([call[0] for call in client.method_calls], ["list_all"])

    def test_invalid_job_or_package_metadata_cannot_look_like_a_successful_probe(self):
        publisher = self.publisher()
        with patch.object(CS.CI, "_module", return_value=publisher):
            publisher.actual_job.side_effect = PermissionError("Registry HTTP status 403")
            with self.assertRaisesRegex(PermissionError, "403"):
                CS.registry_preflight(ROOT, {}, "unit-transport-token")
            publisher.RegistryClient.return_value.list_all.assert_not_called()
            publisher.actual_job.side_effect = None
            for field, value in (("id", True), ("id", -1), ("version", ""), ("package_type", "maven")):
                row = {"id": 1, "name": "imperathen-qa-apk", "package_type": "generic", "version": "fixture-1"}
                row[field] = value
                publisher.RegistryClient.return_value.list_all.return_value = [row]
                with self.subTest(field=field, value=value), self.assertRaisesRegex(ValueError, "malformed"):
                    CS.registry_preflight(ROOT, {}, "unit-transport-token")

    def test_denied_probe_stops_candidate_before_tool_download_or_build(self):
        with tempfile.TemporaryDirectory() as temporary:
            control = Path(temporary)
            receipt = {"product_source_commit": "a" * 40, "product_source_tree": "b" * 40}
            def fresh(root, environment):
                (root / "tools/ci").mkdir(parents=True)
                (root / "tools/ci/canonical_source.py").write_bytes(Path(CS.__file__).read_bytes())
                return {"resolved_commit": "a" * 40, "resolved_tree": "b" * 40}
            with ExitStack() as stack:
                stack.enter_context(patch.object(CS.CI, "provider_identity", return_value={}))
                stack.enter_context(patch.object(CS, "checkout_fresh", side_effect=fresh))
                stack.enter_context(patch.object(CS.CI, "source_receipt", return_value=receipt))
                stack.enter_context(patch.object(CS, "registry_preflight", side_effect=PermissionError("Registry HTTP status 403")))
                stack.enter_context(patch.object(CS, "collect_diagnostics", return_value={}))
                recipe = stack.enter_context(patch.object(CS.CI, "recipe"))
                run = stack.enter_context(patch.object(CS, "run_control"))
                build = stack.enter_context(patch.object(CS.CI, "run_job"))
                self.assertEqual(CS.execute("candidate", {"CI_PROJECT_DIR": str(control)}), 1)
            recipe.assert_not_called()
            run.assert_not_called()
            build.assert_not_called()
            self.assertFalse((control / "canonical-job-tools").exists())
            report = json.loads((control / "artifacts/canonical-source-candidate/job.json").read_text())
            self.assertFalse(report["passed"])
            self.assertFalse(report["release_approved"])
            self.assertIn("403", report["error"])
            self.assertNotIn("registry_preflight", report)

    def test_denied_probe_also_stops_diagnostic_and_release_modes_before_recipe_or_build(self):
        receipt = {"product_source_commit": "a" * 40, "product_source_tree": "b" * 40}

        def fresh(root, environment):
            (root / "tools/ci").mkdir(parents=True)
            (root / "tools/ci/canonical_source.py").write_bytes(Path(CS.__file__).read_bytes())
            return {"resolved_commit": "a" * 40, "resolved_tree": "b" * 40}

        for mode in ("diagnostic", "release-build", "release-visual"):
            with self.subTest(mode=mode), tempfile.TemporaryDirectory() as temporary:
                control = Path(temporary)
                with ExitStack() as stack:
                    stack.enter_context(patch.object(CS.CI, "provider_identity", return_value={}))
                    stack.enter_context(patch.object(CS, "checkout_fresh", side_effect=fresh))
                    stack.enter_context(patch.object(CS.CI, "source_receipt", return_value=receipt))
                    stack.enter_context(patch.object(CS, "registry_preflight",
                                                     side_effect=PermissionError("Registry HTTP status 403")))
                    stack.enter_context(patch.object(CS, "collect_diagnostics", return_value={}))
                    stack.enter_context(redirect_stderr(io.StringIO()))
                    recipe = stack.enter_context(patch.object(CS.CI, "recipe"))
                    run = stack.enter_context(patch.object(CS, "run_control"))
                    build = stack.enter_context(patch.object(CS.CI, "run_job"))
                    self.assertEqual(CS.execute(mode, {"CI_PROJECT_DIR": str(control)}), 1)
                recipe.assert_not_called()
                run.assert_not_called()
                build.assert_not_called()
                self.assertFalse((control / "canonical-job-tools").exists())
                report = json.loads((control / "artifacts" / ("canonical-source-" + mode) / "job.json").read_text())
                self.assertFalse(report["passed"])
                self.assertFalse(report["release_approved"])
                self.assertIn("403", report["error"])
                self.assertNotIn("registry_preflight", report)


class PipelineBoundaryTest(unittest.TestCase):
    def test_new_jobs_are_explicitly_manual_and_existing_release_dag_is_unchanged(self):
        root = yaml.safe_load((ROOT / ".gitlab-ci.yml").read_text())
        value = yaml.safe_load((ROOT / ".gitlab/ci/canonical-source.yml").read_text())
        template = value[".canonical-source-manual"]
        self.assertEqual(template["needs"], [])
        self.assertEqual(template["rules"][0]["when"], "manual")
        self.assertIs(template["rules"][0]["allow_failure"], True)
        self.assertEqual(template["rules"][-1], {"when": "never"})
        self.assertEqual(template["retry"], 0)
        self.assertFalse(any(name.startswith("CI_") for name in template.get("variables", {})))
        for name in ("canonical-source-diagnostic", "canonical-source-test-candidate"):
            self.assertEqual(value[name]["extends"], ".canonical-source-manual")
            self.assertNotIn("trigger", value[name])
            self.assertNotIn("environment", value[name])
        self.assertEqual(value["canonical-source-test-candidate"]["script"],
                         ["python3 -B tools/ci/canonical_source.py candidate"])
        for name in ("nullstand-source-contract", "nullstand-apk", "nullstand-visual"):
            self.assertIn("dual-platform-source-provenance", [entry["job"] for entry in root[name]["needs"]])
        self.assertEqual(root["nullstand-apk"]["script"], ["python3 -B tools/ci/gitlab_nullstand.py build"])
        self.assertEqual(root["nullstand-visual"]["script"], ["python3 -B tools/ci/gitlab_nullstand.py visual"])
        self.assertEqual(root["include"].count({"local": ".gitlab/ci/canonical-source.yml"}), 1)


def release_fixture(kind):
    """Controller contract fixture only; no native execution or APK approval."""
    receipt = {"repository": CS.CI.REPOSITORY, "provider": "gitlab",
               "ci_control_commit": "c" * 40, "ci_control_tree": "d" * 40,
               "project_id": "89577832", "pipeline_id": "456",
               "pipeline_url": CS.CI.GITLAB_URL + "/-/pipelines/456", "job_id": "123",
               "job_url": CS.CI.GITLAB_URL + "/-/jobs/123",
               "product_source_commit": "a" * 40, "product_source_tree": "b" * 40,
               "source_tree_entries_sha256": "e" * 64, "physical_device_test": "not_run"}
    spec, job = CS.CI.recipe(ROOT, "release", kind, execute=True)
    records = []
    for index, step in enumerate(job["steps"]):
        record = {"index": index, "name": step.get("name", step.get("uses")), "status": "passed", "exit_code": 0}
        if step.get("uses") == CS.CI.LEGACY.CHECKOUT:
            record["status"] = "canonical_github_source_verified"
        elif step.get("uses") == CS.CI.LEGACY.UPLOAD:
            record.update(status="provider_artifact_collection_required", is_upload_or_release_confirmation=False)
        records.append(record)
    result = {**receipt, "passed": True, "recipe": "release", "job": spec["jobs"][kind],
              "workflow_sha256": spec["sha256"], "toolchain_unchanged_after_execution": True,
              "release_approved": False, "same_commit_dual_platform_acceptance": False, "steps": records}
    return receipt, job, result


class ReleaseContractTest(unittest.TestCase):
    def test_both_original_jobs_keep_exact_recipe_and_deadlines(self):
        self.assertEqual(CS.CI.RECIPES["release"]["sha256"],
                         "4656de3c1b65faad3a70bf0ba20cb69d142a24f4f050d5269d37869049c0ef0e")
        for kind, deadline, count in (("build", 120, 29), ("visual", 65, 17)):
            with self.subTest(kind=kind):
                receipt, job, result = release_fixture(kind)
                self.assertEqual(job["timeout-minutes"], deadline)
                self.assertEqual(len(job["steps"]), count)
                CS.release_execution_contract(result, receipt, kind, job)

    def test_foreign_source_snapshot_or_unearned_approval_is_rejected(self):
        for kind in ("build", "visual"):
            receipt, job, original = release_fixture(kind)
            variants = [("passed", False), ("recipe", "playable-snapshot"), ("job", "other-job"),
                        ("workflow_sha256", "0" * 64), ("toolchain_unchanged_after_execution", False),
                        ("release_approved", True), ("same_commit_dual_platform_acceptance", True),
                        ("physical_device_test", "passed")]
            variants.extend((key, "foreign") for key in receipt if key != "physical_device_test")
            for key, value in variants:
                result = copy.deepcopy(original)
                result[key] = value
                with self.subTest(kind=kind, key=key), self.assertRaises(ValueError):
                    CS.release_execution_contract(result, receipt, kind, job)

    def test_missing_failed_or_reclassified_required_release_steps_are_rejected(self):
        receipt, job, original = release_fixture("build")
        for changed in ("missing", "failed", "optional", "false_exit", "wrong_index", "fake_upload", "fake_checkout"):
            result = copy.deepcopy(original)
            if changed == "missing":
                result["steps"].pop(23)
            elif changed == "failed":
                result["steps"][23]["status"] = "skipped_after_required_failure"
            elif changed == "optional":
                result["steps"][23]["status"] = "original_optional_input_unavailable"
            elif changed == "false_exit":
                result["steps"][23]["exit_code"] = False
            elif changed == "wrong_index":
                result["steps"][23]["index"] = 22
            elif changed == "fake_upload":
                result["steps"][27]["is_upload_or_release_confirmation"] = True
            else:
                result["steps"][0]["status"] = "passed"
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                CS.release_execution_contract(result, receipt, "build", job)
        optional = copy.deepcopy(original)
        optional["steps"][18]["status"] = "original_optional_input_unavailable"
        CS.release_execution_contract(optional, receipt, "build", job)

    def test_only_four_complete_original_signing_inputs_reach_release_build_environment(self):
        names = ["IMPERATHEN_UPDATE_" + name for name in CS.CI.LEGACY.SIGNING]
        incoming = {name: "unit-fixture-" + str(i) for i, name in enumerate(names)}
        incoming.update({"PATH": os.environ["PATH"], "CI_JOB_TOKEN": "not-a-token",
                         "GH_TOKEN": "not-a-token", "IMPERATHEN_UPDATE_UNRELATED": "unrelated"})
        before = dict(incoming)
        normal = CS.execution_environment(incoming)
        release = CS.execution_environment(incoming, release_signing=True)
        self.assertEqual(incoming, before)
        self.assertTrue(all(name not in normal for name in names))
        self.assertEqual({name: release[name] for name in names}, {name: incoming[name] for name in names})
        self.assertTrue(all(name not in release for name in ("CI_JOB_TOKEN", "GH_TOKEN", "IMPERATHEN_UPDATE_UNRELATED")))
        for missing in names:
            partial = dict(incoming)
            del partial[missing]
            with self.subTest(missing=missing), self.assertRaisesRegex(ValueError, "All four"):
                CS.execution_environment(partial, release_signing=True)

    def test_absent_production_signing_inputs_do_not_claim_production_identity(self):
        # The original workflow will select its isolated QA signing branch;
        # the controller neither generates a key nor claims a production signer.
        environment = CS.execution_environment({"PATH": os.environ["PATH"]}, release_signing=True)
        receipt, job, _ = release_fixture("build")
        with tempfile.TemporaryDirectory() as temporary:
            mapped = CS.CI.job_environment(ROOT, job, receipt, Path(temporary), environment, "release")
        self.assertEqual({name: mapped["UPDATE_" + name] for name in CS.CI.LEGACY.SIGNING},
                         {name: "" for name in CS.CI.LEGACY.SIGNING})
        self.assertNotIn("SIGNING_MODE", mapped)

    def test_new_manual_jobs_have_separate_evidence_and_unchanged_existing_setup(self):
        value = yaml.safe_load((ROOT / ".gitlab/ci/canonical-source.yml").read_text())
        template = value[".canonical-source-manual"]
        self.assertEqual(template["needs"], [])
        self.assertEqual(template["rules"][0]["when"], "manual")
        self.assertIs(template["rules"][0]["allow_failure"], True)
        self.assertEqual(template["retry"], 0)
        self.assertEqual(value["canonical-source-test-candidate"]["script"],
                         ["python3 -B tools/ci/canonical_source.py candidate"])
        for kind, timeout in (("build", "3 hours"), ("visual", "2 hours")):
            job = value["canonical-source-release-" + kind]
            self.assertEqual(job["extends"], "canonical-source-test-candidate")
            self.assertEqual(job["script"], ["python3 -B tools/ci/canonical_source.py release-" + kind])
            self.assertEqual(job["timeout"], timeout)
            self.assertEqual(job["resource_group"], "imperathen-canonical-source-release")
            self.assertEqual(job["artifacts"]["paths"],
                             ["artifacts/gitlab/", "artifacts/canonical-source-release-" + kind + "/"])
            self.assertFalse(any(key in job for key in ("variables", "trigger", "environment", "allow_failure", "needs")))
        for suffix in ("jks", "keystore", "p12", "env"):
            self.assertIn("artifacts/**/*." + suffix, template["artifacts"]["exclude"])

    def test_large_candidates_are_excluded_but_their_receipts_survive(self):
        # Exercise the actual inherited artifact patterns against both paths.
        # The recovery controller once uploaded a 1.16-GB APK in this ZIP and
        # lost all job diagnostics to GitLab's HTTP 413 response.
        config = yaml.safe_load((ROOT / ".gitlab/ci/canonical-source.yml").read_text())
        inherited = config[".canonical-source-manual"]["artifacts"]
        cases = (("candidate", "verified-candidate"),
                 ("release-build", "verified-release-candidate"))
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for mode, directory in cases:
                path = root / "artifacts" / ("canonical-source-" + mode) / directory
                path.mkdir(parents=True)
                (path / "IMPERATHEN.apk").write_bytes(b"synthetic APK filename fixture")
                (path / "IMPERATHEN.build.json").write_text("{}\n")
                (path / "certificate-proof.txt").write_text("synthetic certificate fixture\n")
            excluded = {str(Path(path).relative_to(root))
                        for pattern in inherited["exclude"]
                        for path in glob.glob(str(root / pattern), recursive=True)}
            for mode, directory in cases:
                parent = "artifacts/canonical-source-" + mode + "/" + directory
                self.assertIn(parent + "/IMPERATHEN.apk", excluded)
                self.assertNotIn(parent + "/IMPERATHEN.build.json", excluded)
                self.assertNotIn(parent + "/certificate-proof.txt", excluded)


class ReleaseEvidenceTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.root, self.output = self.base / "source", self.base / "output"
        self.root.mkdir()
        self.output.mkdir()
        self.receipt, self.job, self.result = release_fixture("build")

    def prepare_transfer_fixture(self):
        # Non-APK bytes and a mocked APK verifier test only evidence transfer.
        mobile = self.root / "artifacts/mobile"
        mobile.mkdir(parents=True)
        apk = mobile / "IMPERATHEN-release-transfer-fixture.apk"
        apk.write_bytes(b"not an APK; isolated transfer control\n")
        for path in (apk.with_suffix(".build.json"), apk.with_suffix(".validation.json"),
                     mobile / "DELIVERY_STATUS.json", mobile / "certificate-proof.txt", mobile / "SHA256SUMS.txt",
                     self.root / "artifacts/release-gates.tsv"):
            path.write_text("unit transfer fixture; no native or APK verification\n")
        candidate = {"path": apk.relative_to(self.root).as_posix(), "bytes": apk.stat().st_size,
                     "sha256": CS.CI.sha256(apk), "package": "at.heinz.imperathen.qa", "release_approved": False}
        self.result["candidate"] = candidate
        return apk, candidate

    def test_failed_release_never_verifies_or_retains_an_apk(self):
        self.result["passed"] = False
        with patch.object(CS.CI, "recipe", return_value=(CS.CI.RECIPES["release"], self.job)), \
                patch.object(CS.CI, "verify_candidate") as verify:
            with self.assertRaises(ValueError):
                CS.preserve_release_candidate(self.root, self.output, self.receipt, self.result)
            verify.assert_not_called()
        self.assertFalse((self.output / "verified-release-candidate").exists())

    def test_actual_transfer_readback_keeps_technical_evidence_without_release_claim(self):
        apk, candidate = self.prepare_transfer_fixture()
        with patch.object(CS.CI, "recipe", return_value=(CS.CI.RECIPES["release"], self.job)), \
                patch.object(CS.CI, "verify_candidate", return_value=candidate) as verify:
            evidence = CS.preserve_release_candidate(self.root, self.output, self.receipt, self.result)
        verify.assert_called_once_with(self.root, self.receipt, "release")
        stored = self.output / "verified-release-candidate"
        self.assertEqual((stored / apk.name).read_bytes(), apk.read_bytes())
        self.assertEqual((stored / apk.name).stat().st_ino, apk.stat().st_ino)
        self.assertTrue((stored / "release-gates.tsv").is_file())
        self.assertFalse(evidence["release_approved"])
        self.assertFalse(evidence["same_commit_dual_platform_acceptance"])
        self.assertEqual(evidence["physical_device_test"], "not_run")
        self.assertEqual(evidence["download_readback"], "not_yet_performed")

    def test_changed_apk_readback_removes_incomplete_evidence(self):
        apk, candidate = self.prepare_transfer_fixture()
        apk.write_bytes(b"changed after the verifier fixture\n")
        with patch.object(CS.CI, "recipe", return_value=(CS.CI.RECIPES["release"], self.job)), \
                patch.object(CS.CI, "verify_candidate", return_value=candidate):
            with self.assertRaisesRegex(ValueError, "bytes differ"):
                CS.preserve_release_candidate(self.root, self.output, self.receipt, self.result)
        self.assertFalse((self.output / "verified-release-candidate").exists())
        self.assertFalse((self.output / ".release-candidate-staging").exists())

    def test_release_gate_and_visual_diagnostics_survive_failure_without_keys_or_raw_apks(self):
        visual = self.root / "artifacts/visual"
        visual.mkdir(parents=True)
        (visual / "real-capture.log").write_text("unit diagnostic fixture, no rendering\n")
        (self.root / "artifacts/release-gates.tsv").write_text("gate\texit_code\nfixture_failure\t1\n")
        (visual / "private.jks").write_bytes(b"unit fake private bytes")
        (visual / "private.env").write_bytes(b"unit fake environment")
        (visual / "failed.apk").write_bytes(b"unit fake failed apk")
        value = CS.collect_diagnostics(self.root, self.output)
        self.assertEqual({x["path"] for x in value["files"]},
                         {"artifacts/release-gates.tsv", "artifacts/visual/real-capture.log"})
        self.assertEqual(len(value["omitted_files"]), 3)
        self.assertFalse(list(self.output.rglob("*.apk")))
        self.assertFalse(list(self.output.rglob("*.jks")))
        self.assertFalse(list(self.output.rglob("*.env")))


class ReleaseDispatchTest(unittest.TestCase):
    """Real controller/file IO with explicit mocked provider, toolchain and native runner."""
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.control = Path(self.temporary.name) / "control"
        self.control.mkdir()
        self.receipt, _, _ = release_fixture("build")
        self.incoming = {"PATH": os.environ["PATH"], "CI_PROJECT_DIR": str(self.control)}
        self.signing = {"IMPERATHEN_UPDATE_" + name: "unit-private-fixture-" + str(i)
                        for i, name in enumerate(CS.CI.LEGACY.SIGNING)}
        self.incoming.update(self.signing)
        self.sanitized_processes = []

    def run_controller(self, mode, *, exit_code=0, branch_moved=False):
        kind = "visual" if mode == "release-visual" else "build"
        receipt, _, result = release_fixture(kind)
        result["passed"] = exit_code == 0

        def checkout(root, environment):
            self.sanitized_processes.append(dict(environment))
            root.mkdir()
            for relative in ("tools/ci/canonical_source.py", ".github/workflows/fold7-city-apk.yml",
                             "tests/cloud_workflow_test.py", "tests/cloud_candidate_status_test.py",
                             "tests/canonical_source_test.py", "tests/gitlab_candidate_package_test.py",
                             "tests/apk_registry_retention_test.py", "tests/qa_signing_backup_test.py"):
                target = root / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / relative, target)
            return {"resolved_commit": receipt["product_source_commit"], "resolved_tree": receipt["product_source_tree"]}

        def control(command, root, environment, log, timeout):
            self.sanitized_processes.append(dict(environment))
            log.parent.mkdir(parents=True, exist_ok=True)
            log.write_text("Ran 1 tests in 0.001s\nOK\nUnit dispatch stub, no native tools executed\n")
            if "--receipt" in command:
                Path(command[command.index("--receipt") + 1]).write_text(json.dumps({"provider": "gitlab", "complete": True}))

        def runner(root, name, actual_kind, actual_receipt, output, environment, toolchain):
            output.mkdir(parents=True)
            (output / "result.json").write_text(json.dumps(result))
            artifact = root / "artifacts"
            artifact.mkdir()
            (artifact / "release-gates.tsv").write_text("gate\texit_code\nunit_stub\t" + str(exit_code) + "\n")
            return exit_code

        stdout, stderr = io.StringIO(), io.StringIO()
        with ExitStack() as stack:
            stack.enter_context(patch.object(CS.CI, "provider_identity", return_value=receipt))
            stack.enter_context(patch.object(CS, "checkout_fresh", side_effect=checkout))
            stack.enter_context(patch.object(CS.CI, "source_receipt", return_value=receipt))
            # The live job/package-read preflight also gates release modes; its
            # HTTP behaviour is covered by RegistryPreflightTest.
            preflight = stack.enter_context(patch.object(CS, "registry_preflight", return_value={
                "package_metadata_read_verified": True, "write_permission_tested": False}))
            stack.enter_context(patch.object(CS, "run_control", side_effect=control))
            stack.enter_context(patch.object(CS.CI, "toolchain_receipt", return_value={"receipt_sha256": "f" * 64}))
            run = stack.enter_context(patch.object(CS.CI, "run_job", side_effect=runner))
            publish = stack.enter_context(patch.object(CS, "publish_candidate"))
            preserve = stack.enter_context(patch.object(CS, "preserve_release_candidate", return_value={"scope": "unit stub"}))
            stack.enter_context(patch.object(CS, "remote_head", return_value="f" * 40 if branch_moved else "a" * 40))
            stack.enter_context(redirect_stdout(stdout))
            stack.enter_context(redirect_stderr(stderr))
            code = CS.execute(mode, self.incoming)
        output = self.control / "artifacts" / ("canonical-source-" + mode)
        manifest = json.loads((output / "job.json").read_text())
        preflight.assert_called_once_with(self.control / "canonical-job-source", receipt, "")
        self.assertEqual(manifest["registry_preflight"], preflight.return_value)
        for environment in self.sanitized_processes:
            self.assertTrue(all(name not in environment for name in self.signing))
        for value in self.signing.values():
            self.assertNotIn(value, stdout.getvalue() + stderr.getvalue())
            for path in output.rglob("*"):
                if path.is_file():
                    self.assertNotIn(value.encode(), path.read_bytes())
        return code, output, manifest, run, publish, preserve

    def test_release_build_dispatches_only_full_build_and_scopes_original_signing_inputs(self):
        code, _, manifest, run, publish, preserve = self.run_controller("release-build")
        self.assertEqual(code, 0)
        run.assert_called_once()
        self.assertEqual(run.call_args.args[1:3], ("release", "build"))
        environment = run.call_args.args[5]
        self.assertEqual({key: environment[key] for key in self.signing}, self.signing)
        publish.assert_not_called()
        preserve.assert_called_once()
        self.assertTrue(manifest["passed"])
        self.assertFalse(manifest["release_approved"])
        self.assertFalse(manifest["same_commit_dual_platform_acceptance"])

    def test_release_visual_dispatches_only_full_visual_without_signing_or_apk_path(self):
        code, _, manifest, run, publish, preserve = self.run_controller("release-visual")
        self.assertEqual(code, 0)
        self.assertEqual(run.call_args.args[1:3], ("release", "visual"))
        self.assertTrue(all(key not in run.call_args.args[5] for key in self.signing))
        publish.assert_not_called()
        preserve.assert_not_called()
        self.assertTrue(manifest["passed"])
        self.assertEqual(manifest["physical_device_test"], "not_run")

    def test_failed_release_keeps_actual_failed_diagnostics_and_never_falls_back(self):
        code, output, manifest, run, publish, preserve = self.run_controller("release-build", exit_code=1)
        self.assertEqual(code, 1)
        run.assert_called_once()
        self.assertEqual(run.call_args.args[1:3], ("release", "build"))
        publish.assert_not_called()
        preserve.assert_not_called()
        self.assertFalse(manifest["passed"])
        self.assertIn("unit_stub\t1", (output / "evidence/artifacts/release-gates.tsv").read_text())
        self.assertFalse(list(output.rglob("*.apk")))

    def test_source_ref_moved_after_build_prevents_candidate_retention(self):
        code, _, manifest, run, publish, preserve = self.run_controller("release-build", branch_moved=True)
        self.assertEqual(code, 1)
        run.assert_called_once()
        publish.assert_not_called()
        preserve.assert_not_called()
        self.assertFalse(manifest["passed"])
        self.assertIn("Canonical branch moved", manifest["error"])

    def test_incomplete_signing_fails_before_checkout_and_unknown_mode_before_provider_access(self):
        partial = dict(self.incoming)
        del partial[next(iter(self.signing))]
        with patch.object(CS.CI, "provider_identity", return_value=self.receipt), \
                patch.object(CS, "checkout_fresh") as checkout, redirect_stderr(io.StringIO()):
            self.assertEqual(CS.execute("release-build", partial), 1)
            checkout.assert_not_called()
        failure = json.loads((self.control / "artifacts/canonical-source-release-build/job.json").read_text())
        self.assertFalse(failure["passed"])
        self.assertIn("All four", failure["error"])
        with patch.object(CS.CI, "provider_identity") as provider:
            with self.assertRaisesRegex(ValueError, "Unknown canonical"):
                CS.execute("auto-fallback", self.incoming)
            provider.assert_not_called()


if __name__ == "__main__":
    unittest.main()

