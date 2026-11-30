"""Project-specific collector boundary tests; synthetic bytes are never APK acceptance."""
from __future__ import annotations

import copy
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import collect_github_dual_platform_proof as collector
import complete_dual_platform_release as completion
import verify_dual_platform_provenance as gate


class ImperathenCollectorTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.source = {"repository": collector.REPOSITORY, "commit": "a" * 40, "tree": "b" * 40}
        self.policy = {
            "schema": gate.POLICY_SCHEMA, "repository": collector.REPOSITORY,
            "primary_provider": "github", "independent_provider": "gitlab",
            "gitlab_projects": [{"id": 89577832, "path": collector.REPOSITORY}],
            "github_workflow_path": collector.WORKFLOW,
            "engine": {"version": "4.7.2", "binary_sha256": "e" * 64},
            "required_checks": [{"id": "full-fold7", "scope": "All original build and visual gates"}],
            "required_artifact_kinds": ["apk"], "require_fresh_import": True,
            "expected_signing_certificate_sha256": "c" * 64,
            "resources_prefixes": ["prototype/assets/"], "dependency_globs": ["quality/*.json"],
        }
        self.plan = {
            "schema": "game.github-proof-plan/v1", "repository": collector.REPOSITORY,
            "artifact_profile": "imperathen-fold7-full/v1", "expected_package": collector.PACKAGE,
            "collector_job": "imperathen-dual-proof-collector", "engine_executable": "godot",
            "apk_artifact": collector.APK_ARTIFACT, "gate_artifact": collector.GATE_ARTIFACT,
            "visual_artifact": collector.VISUAL_ARTIFACT,
            "checks": [{"id": "full-fold7", "jobs": [collector.BUILD_JOB, collector.VISUAL_JOB],
                        "artifacts": [collector.APK_ARTIFACT, collector.GATE_ARTIFACT, collector.VISUAL_ARTIFACT]}],
        }
        self.apk_root, self.evidence = self.root / "apk", self.root / "gates"
        self.apk_root.mkdir()
        (self.evidence / "engine-checks").mkdir(parents=True)
        self.apk = self.apk_root / ("IMPERATHEN-Fold7-update-" + self.source["commit"][:8] + ".apk")
        self.apk.write_bytes(b"transport-only synthetic bytes; not a real APK")
        sha, size = gate.file_sha256(self.apk), self.apk.stat().st_size
        self.motion = {"passed": True, "source_commit": self.source["commit"],
                       "source_fingerprint": "f" * 64, "failures": []}
        self.engine = {"passed": True, "source_commit": self.source["commit"],
                       "motion_source_fingerprint": "f" * 64}
        self.build = {
            "status": "verified_debug_apk", "source_commit": self.source["commit"],
            "package": collector.PACKAGE, "apk": self.apk.name, "apk_sha256": sha,
            "apk_size_bytes": size, "test_snapshot_evidence_sha256": None,
            "release_approved": "motion_gate_passed_device_qa_pending",
            "motion_source_fingerprint": "f" * 64,
            "signing_identity": {"status": "verified", "apk_sha256": sha,
                                 "signer_certificates_sha256": ["c" * 64]},
        }
        self.validation = {
            "passed": True, "overall_status": "pass", "expected_package": collector.PACKAGE,
            "expected_abi": "arm64-v8a", "manifest": {"package": collector.PACKAGE},
            "apk": {"sha256": sha, "size_bytes": size},
            "checks": [{"id": "synthetic-required-check", "required": True, "status": "pass"}],
        }
        self.delivery = {"apk": self.apk.name, "package": collector.PACKAGE,
                         "signing_mode": "original_certificate_pin_present"}
        self.write_inputs()

    def write_inputs(self):
        for name, data in (("motion-gate.json", self.motion), ("validation_report.json", self.engine)):
            (self.evidence / "engine-checks" / name).write_text(json.dumps(data))
        self.build["motion_gate_sha256"] = gate.file_sha256(self.evidence / "engine-checks/motion-gate.json")
        self.apk.with_suffix(".build.json").write_text(json.dumps(self.build))
        self.apk.with_suffix(".validation.json").write_text(json.dumps(self.validation))
        (self.apk_root / "DELIVERY_STATUS.json").write_text(json.dumps(self.delivery))
        (self.evidence / "source-commit.txt").write_text(self.source["commit"] + "\n")
        (self.evidence / "release-gates.tsv").write_text(
            "gate\texit_code\n" + "".join(name + "\t0\n" for name in sorted(collector.RELEASE_GATES)))

    def bind(self):
        verifier = mock.Mock(return_value="c" * 64)
        result = collector.bind_imperathen_apk(self.apk_root, self.evidence, self.source, self.policy,
                                             identity_verifier=verifier)
        verifier.assert_called_once_with(self.apk, "c" * 64)
        return result

    def test_only_exact_imperathen_full_plan_is_accepted(self):
        collector.validate_imperathen_plan(self.policy, self.plan)
        for key, value in (("repository", "foreign/project"), ("github_workflow_path", ".github/workflows/fold7-playable-snapshot.yml"),
                           ("gitlab_projects", [{"id": 1, "path": collector.REPOSITORY}]),
                           ("required_artifact_kinds", ["apk-unsigned"])):
            altered = copy.deepcopy(self.policy)
            altered[key] = value
            with self.subTest(policy=key), self.assertRaises(gate.GateError):
                collector.validate_imperathen_plan(altered, self.plan)
        for key, value in (("repository", "foreign/project"), ("expected_package", "at.heinz.imperathen.qa"),
                           ("artifact_profile", "snapshot"), ("collector_job", collector.BUILD_JOB),
                           ("apk_artifact", "foreign-apk-{run_number}")):
            altered = copy.deepcopy(self.plan)
            altered[key] = value
            with self.subTest(plan=key), self.assertRaises(gate.GateError):
                collector.validate_imperathen_plan(self.policy, altered)



    def test_collector_is_technically_blocked_before_api_or_proof_creation(self):
        (self.root / "ci").mkdir()
        (self.root / "ci/dual-platform-policy.json").write_text(json.dumps(self.policy))
        (self.root / "ci/github-proof-plan.json").write_text(json.dumps(self.plan))
        # Even a project-correct plan cannot bypass the unimplemented full visual
        # artifact binding. The independent source-only-archive counterexample
        # must never reach an acceptance result or an expensive download.
        with mock.patch.object(collector.gate, "api_get") as api, \
                mock.patch.object(collector.gate, "collect_source") as source, \
                mock.patch.object(collector, "download_github_artifact") as download:
            with self.assertRaisesRegex(gate.GateError, "TECHNICAL BLOCKER"):
                collector.collect(self.root, self.root / "proof")
            api.assert_not_called()
            source.assert_not_called()
            download.assert_not_called()
        self.assertFalse((self.root / "proof").exists())

    def test_actual_producer_fingerprint_is_preserved_and_must_match_between_providers(self):
        _, first_binding = self.bind()
        self.assertEqual(first_binding["motion_source_fingerprint"], self.motion["source_fingerprint"])
        self.assertEqual(first_binding["materialized_source_fingerprint"], self.motion["source_fingerprint"])
        first = {
            "source": self.source, "imperathen_build_binding": first_binding,
            "validation": {"plan_sha256": gate.object_sha256(self.policy)}, "artifacts": [],
            "environment": {"finished_at": "2026-11-30T02:00:00Z", "url": "synthetic-github"},
        }
        second = copy.deepcopy(first)
        second["environment"] = {"started_at": "2026-11-30T03:00:00Z", "url": "synthetic-gitlab"}
        accepted = gate.validate_pair(first, second, self.policy)
        self.assertEqual(accepted["imperathen_materialized_inputs"]["materialized_source_fingerprint"], "f" * 64)
        self.assertEqual(accepted["imperathen_provider_build_bindings"]["github"], first_binding)
        # Reproduce two genuine binder calls over different, internally
        # consistent build/motion/engine fixture receipts. No real APK is claimed.
        self.build["motion_source_fingerprint"] = "e" * 64
        self.motion["source_fingerprint"] = "e" * 64
        self.engine["motion_source_fingerprint"] = "e" * 64
        self.write_inputs()
        _, second_binding = self.bind()
        second["imperathen_build_binding"] = second_binding
        with self.assertRaisesRegex(gate.GateError, "different materialized"):
            gate.validate_pair(first, second, self.policy)
        for key, value in (("motion_source_fingerprint", ""), ("materialized_source_fingerprint", "0" * 64),
                           ("source_commit", "0" * 40), ("package", "foreign.package"),
                           ("fingerprint_scope", "tracked-files-only"), ("build_report_sha256", ""),
                           ("schema", "unrecognized"), ("signing_certificate_sha256", "0" * 64)):
            second["imperathen_build_binding"] = copy.deepcopy(first_binding)
            second["imperathen_build_binding"][key] = value
            with self.subTest(key=key), self.assertRaises(gate.GateError):
                gate.validate_pair(first, second, self.policy)
        second.pop("imperathen_build_binding")
        with self.assertRaisesRegex(gate.GateError, "binding is missing"):
            gate.validate_pair(first, second, self.policy)

    def test_completion_cli_rejects_foreign_project_before_source_or_provider_access(self):
        arguments = ["--source-commit", "a" * 40, "--github-run-id", "123",
                     "--gitlab-project-id", "89577832", "--gitlab-pipeline-id", "456",
                     "--output-directory", str(self.root / "completion")]
        for policy, extra in (({"repository": "foreign/project"}, []),
                              ({"repository": collector.REPOSITORY}, ["--publish-lumo"]),
                              ({"repository": collector.REPOSITORY}, ["--gitlab-project-id", "1"])):
            with mock.patch.object(completion.gate, "read_json", return_value=policy), \
                    mock.patch.object(completion, "current_source") as source, \
                    mock.patch.object(completion, "prepare_inputs") as provider:
                self.assertEqual(completion.main(arguments + extra), 1)
                source.assert_not_called()
                provider.assert_not_called()

    def test_missing_plan_or_foreign_repository_never_calls_provider_api(self):
        (self.root / "ci").mkdir()
        (self.root / "ci/dual-platform-policy.json").write_text(json.dumps(self.policy))
        with mock.patch.object(collector.gate, "api_get") as api:
            with self.assertRaises(FileNotFoundError):
                collector.collect(self.root, self.root / "output")
            self.plan["repository"] = "foreign/project"
            (self.root / "ci/github-proof-plan.json").write_text(json.dumps(self.plan))
            with self.assertRaises(gate.GateError):
                collector.collect(self.root, self.root / "output")
            api.assert_not_called()

    def test_real_controller_receipt_shape_binds_every_actual_fixture_byte(self):
        apk, binding = self.bind()
        self.assertEqual(apk, self.apk)
        self.assertEqual(binding["build_report_sha256"], gate.file_sha256(self.apk.with_suffix(".build.json")))
        self.assertEqual(binding["package"], collector.PACKAGE)
        self.assertEqual(binding["physical_device_acceptance"], "not_implied")

    def test_test_candidate_stale_source_foreign_package_and_changed_bytes_are_blocked(self):
        initial = copy.deepcopy(self.build)
        variants = [
            ("status", "verified_test_snapshot_apk"), ("source_commit", "d" * 40),
            ("package", "at.heinz.imperathen.qa"), ("apk", "other.apk"),
            ("apk_sha256", "d" * 64), ("apk_size_bytes", True),
            ("test_snapshot_evidence_sha256", "d" * 64), ("release_approved", False),
            ("signing_identity", {"status": "verified", "apk_sha256": self.build["apk_sha256"],
                                  "signer_certificates_sha256": ["d" * 64]}),
        ]
        for key, value in variants:
            self.build = copy.deepcopy(initial)
            self.build[key] = value
            self.write_inputs()
            with self.subTest(key=key), self.assertRaises(gate.GateError):
                self.bind()
        self.build = initial
        self.write_inputs()
        self.apk.write_bytes(self.apk.read_bytes() + b"changed")
        with self.assertRaises(gate.GateError):
            self.bind()

    def test_missing_failed_or_foreign_validator_evidence_is_blocked(self):
        initial = copy.deepcopy(self.validation)
        variants = [("passed", False), ("overall_status", "incomplete"), ("checks", []),
                    ("checks", [{"required": True, "status": "fail"}]),
                    ("expected_package", "foreign.package"), ("expected_abi", "x86_64"),
                    ("manifest", {"package": "foreign.package"}), ("apk", {"sha256": "0" * 64, "size_bytes": 1})]
        for key, value in variants:
            self.validation = copy.deepcopy(initial)
            self.validation[key] = value
            self.write_inputs()
            with self.subTest(key=key), self.assertRaises(gate.GateError):
                self.bind()

    def test_red_motion_stale_engine_or_incomplete_gate_table_is_blocked(self):
        first_motion, first_engine = copy.deepcopy(self.motion), copy.deepcopy(self.engine)
        for owner, key, value in (("motion", "passed", False), ("motion", "failures", ["actual slip"]),
                                   ("motion", "source_commit", "0" * 40),
                                   ("motion", "source_fingerprint", "0" * 64),
                                   ("engine", "passed", False), ("engine", "source_commit", "0" * 40)):
            self.motion, self.engine = copy.deepcopy(first_motion), copy.deepcopy(first_engine)
            getattr(self, owner)[key] = value
            self.write_inputs()
            with self.subTest(owner=owner, key=key), self.assertRaises(gate.GateError):
                self.bind()
        self.motion, self.engine = first_motion, first_engine
        self.write_inputs()
        table = self.evidence / "release-gates.tsv"
        original = table.read_text()
        for altered in ("\n".join(original.splitlines()[:-1]) + "\n",
                        original.replace("motion_quality\t0", "motion_quality\t1"),
                        original.replace("motion_quality\t0", "real_assets\t0")):
            table.write_text(altered)
            with self.assertRaises(gate.GateError):
                self.bind()
        table.write_text(original)
        (self.evidence / "source-commit.txt").write_text("d" * 40)
        with self.assertRaises(gate.GateError):
            self.bind()

    def test_extra_package_and_symlink_receipt_cannot_change_the_selected_input(self):
        other = self.apk_root / "other.apk"
        other.write_bytes(b"extra")
        with self.assertRaises(gate.GateError):
            self.bind()
        other.unlink()
        original = self.apk.with_suffix(".build.json")
        data = original.read_bytes()
        original.unlink()
        outside = self.root / "outside.json"
        outside.write_bytes(data)
        original.symlink_to(outside)
        with self.assertRaises(gate.GateError):
            self.bind()

    def test_full_jobs_bind_run_source_and_unskipped_required_steps(self):
        jobs = [{"name": name, "id": index, "run_id": 123, "head_sha": self.source["commit"],
                 "status": "completed", "conclusion": "success",
                 "started_at": "2026-11-30T01:00:00Z", "completed_at": "2026-11-30T02:00:00Z",
                 "steps": [{"name": step, "status": "completed", "conclusion": "success"} for step in steps]}
                for index, (name, steps) in enumerate(collector.REQUIRED_STEPS.items(), 1)]
        collector.validate_full_jobs(jobs, self.plan, "123", self.source["commit"])
        for key, value in (("run_id", 456), ("head_sha", "d" * 40), ("conclusion", "failure")):
            altered = copy.deepcopy(jobs)
            altered[0][key] = value
            with self.subTest(key=key), self.assertRaises(gate.GateError):
                collector.validate_full_jobs(altered, self.plan, "123", self.source["commit"])
        jobs[0]["steps"][1]["conclusion"] = "skipped"
        with self.assertRaises(gate.GateError):
            collector.validate_full_jobs(jobs, self.plan, "123", self.source["commit"])

    def test_artifact_from_earlier_attempt_cannot_be_reused(self):
        job = {"name": collector.BUILD_JOB, "started_at": "2026-11-30T01:00:00Z",
               "completed_at": "2026-11-30T02:00:00Z"}
        collector.validate_artifact_producer({"created_at": "2026-11-30T01:45:00Z"},
                                            "imperathen-fold7-qa-apk-42", [job])
        for created in ("2026-11-29T01:45:00Z", "2026-11-30T02:00:01Z", ""):
            with self.subTest(created=created), self.assertRaises(gate.GateError):
                collector.validate_artifact_producer({"created_at": created},
                                                    "imperathen-fold7-qa-apk-42", [job])

    def test_native_verification_receives_no_provider_token_or_alias(self):
        token = "synthetic-private-token-value"
        signing = subprocess.CompletedProcess([], 0, "Signer #1 certificate SHA-256 digest: " + "c" * 64)
        manifest = subprocess.CompletedProcess([], 0, "package: name='at.heinz.imperathen' versionCode='1'\nnative-code: 'arm64-v8a'\n")
        with mock.patch.dict(os.environ, {"CI_JOB_TOKEN": token, "GITHUB_TOKEN": token, "TOKEN_ALIAS": token,
                                          "APKSIGNER": "/pinned/apksigner", "AAPT2": "/pinned/aapt2",
                                          "JAVA_HOME": "/pinned/jdk"}), \
                mock.patch.object(collector.subprocess, "run", side_effect=[signing, manifest]) as run:
            self.assertEqual(collector.verify_android_identity(self.apk, "c" * 64), "c" * 64)
        self.assertEqual(run.call_count, 2)
        for call in run.call_args_list:
            self.assertEqual(call.kwargs["env"], {"PATH": os.defpath, "LANG": "C.UTF-8", "JAVA_HOME": "/pinned/jdk"})
            self.assertNotIn(token, call.kwargs["env"].values())
        for altered in (subprocess.CompletedProcess([], 1, ""), subprocess.CompletedProcess([], 0, "Signer #1 certificate SHA-256 digest: " + "d" * 64)):
            with mock.patch.dict(os.environ, {"APKSIGNER": "/pinned/apksigner", "AAPT2": "/pinned/aapt2"}), \
                    mock.patch.object(collector.subprocess, "run", return_value=altered), self.assertRaises(gate.GateError):
                collector.verify_android_identity(self.apk, "c" * 64)

    def test_compiled_foreign_package_or_abi_is_rejected_even_with_recorded_success(self):
        signing = subprocess.CompletedProcess([], 0, "Signer #1 certificate SHA-256 digest: " + "c" * 64)
        for package in ("package: name='foreign.package' versionCode='1'\nnative-code: 'arm64-v8a'\n",
                        "package: name='at.heinz.imperathen' versionCode='1'\nnative-code: 'x86_64'\n"):
            with mock.patch.dict(os.environ, {"APKSIGNER": "/pinned/apksigner", "AAPT2": "/pinned/aapt2"}), \
                    mock.patch.object(collector.subprocess, "run", side_effect=[signing, subprocess.CompletedProcess([], 0, package)]), \
                    self.assertRaises(gate.GateError):
                collector.verify_android_identity(self.apk, "c" * 64)


if __name__ == "__main__":
    unittest.main(verbosity=2)
