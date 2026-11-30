"""Small real-Git and publication controls; these are not engine or APK tests."""
from __future__ import annotations

import copy
from contextlib import ExitStack
import importlib.util
import json
import os
from pathlib import Path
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
        self.assertEqual(CS.CANONICAL_REF, "refs/heads/integration/github-gitlab-quality-20261130")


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
        variants = [("passed", False), ("recipe", "release"), ("workflow_sha256", "0" * 64),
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
                result["steps"].pop(22)
            elif changed == "failed":
                result["steps"][22]["status"] = "skipped_after_required_failure"
            elif changed == "optional":
                result["steps"][22]["status"] = "original_optional_input_unavailable"
            elif changed == "wrong_index":
                result["steps"][22]["index"] = 23
            else:
                result["steps"][22]["exit_code"] = False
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


    def test_candidate_execution_passes_only_pinned_jdk_environment_to_registry_guard(self):
        # Exercise the controller's real candidate branch. Heavy build/network work
        # is mocked; this is an environment handoff regression, not an APK test.
        control = self.base / "controller"
        control.mkdir()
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
                         "apk_registry_retention_test.py"):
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
        publisher.publish.return_value = {"complete_readback": True}
        retention = Mock()
        retention.guard.return_value = {"rotation_complete": True}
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
            stack.enter_context(patch.object(CS, "collect_diagnostics", return_value={}))
            stack.enter_context(patch.object(CS, "remote_head",
                                            return_value=self.receipt["product_source_commit"]))
            stack.enter_context(patch.object(CS, "publish_candidate", return_value={"fixture": "publication"}))
            stack.enter_context(patch.object(CS.CI, "_module", side_effect=lambda name, path: modules[name]))
            self.assertEqual(CS.execute("candidate", incoming), 0)

        registry_path = output / "registry-receipt.json"
        preflight.assert_called_once_with(source, self.receipt, token)
        signer = Path(toolchain["toolchain"]["android_sdk_root"]) / "build-tools/35.0.1/apksigner"
        expected = {"JAVA_HOME": toolchain["toolchain"]["java_home"],
                    "PATH": os.defpath, "LANG": "C.UTF-8"}
        retention.guard.assert_called_once_with(
            registry_path, signer, output / "registry-retention.json",
            apply=True, token=token, signer_environment=expected)
        for environment in [expected, *seen_environments]:
            self.assertNotIn(token, environment.values())
            self.assertNotIn("CI_JOB_TOKEN", environment)
            self.assertNotIn("TOKEN_ALIAS", environment)
        self.assertEqual(incoming["JAVA_HOME"], "/unavailable/system/jdk")
        self.assertEqual(json.loads((output / "job.json").read_text())["registry_retention"],
                         {"rotation_complete": True})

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


if __name__ == "__main__":
    unittest.main()

