#!/usr/bin/env python3
"""Prepare project-bound full-release evidence; collection is technically blocked.

The complete original visual-artifact contract is not yet implemented. collect()
therefore fails before source/API/download/proof output for every current plan.
The remaining binding helpers are tested preparation, not release acceptance.
This module is not used by the separate explicitly labelled QA candidate build.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

import verify_dual_platform_provenance as gate
from complete_dual_platform_release import pages, github_artifact, download_github_artifact, extract_archive


def validate_jobs(jobs: list[dict], plan: dict) -> dict[str, list[dict]]:
    selected = {}
    for check in plan["checks"]:
        matches = []
        for name in check["jobs"]:
            candidates = [job for job in jobs if job.get("name") == name]
            gate.require(len(candidates) == 1, "Missing or ambiguous successful QA job: " + name)
            job = candidates[0]
            gate.require(job.get("status") == "completed" and job.get("conclusion") == "success"
                         and job.get("started_at") and job.get("completed_at") and bool(job.get("steps")),
                         "QA job did not execute successfully: " + name)
            for required_step in check.get("fresh_steps", []):
                steps = [step for step in job["steps"] if step.get("name") == required_step]
                gate.require(len(steps) == 1 and steps[0].get("conclusion") == "success"
                             and steps[0].get("status") == "completed",
                             "Fresh native import was not executed in " + name)
            matches.append(job)
        selected[check["id"]] = matches
    return selected



REPOSITORY = "Ullmann27/Imperathen"
# Technical quarantine: the original full visual archive contract is not yet implemented.
# No current plan or environment variable can turn this collector into release proof.
VISUAL_EVIDENCE_COLLECTION_READY = False
PACKAGE = "at.heinz.imperathen"
WORKFLOW = ".github/workflows/fold7-city-apk.yml"
BUILD_JOB = "real-city-arm64-qa-apk"
VISUAL_JOB = "actual-city-visual-review"
APK_ARTIFACT = "imperathen-fold7-qa-apk-{run_number}"
GATE_ARTIFACT = "imperathen-fold7-gate-evidence-{run_number}"
VISUAL_ARTIFACT = "imperathen-city-original-framebuffers-{run_number}"
RELEASE_GATES = {
    "city_routes", "quarter_graph", "quarter_buildings", "voice_coverage",
    "voice_lipsync", "real_assets", "real_walk", "youth_mocap", "i02_props",
    "city_crowd", "city_surface", "portico_walk", "native_core", "engine_full",
    "motion_quality",
}
REQUIRED_STEPS = {
    BUILD_JOB: (
        "Bake original workplace collisions and routes before source fingerprints",
        "Real Godot world and all independent release gates on one source",
        "Verify Android-safe vegetation in a real Compatibility framebuffer",
        "Build validated ARM64 Android APK without replacing installed app",
    ),
    VISUAL_JOB: (
        "Import the same staged asset families and validate the visual capture script",
        "Capture High and Very High actual Godot city at same three viewpoints",
    ),
}


def validate_imperathen_plan(policy: dict, plan: dict) -> None:
    gate.validate_policy(policy)
    gate.require(policy.get("repository") == REPOSITORY and plan.get("repository") == REPOSITORY,
                 "Collector accepts only the committed IMPERATHEN repository")
    gate.require(policy.get("github_workflow_path") == WORKFLOW
                 and policy.get("engine", {}).get("version") == "4.7.2"
                 and policy.get("required_artifact_kinds") == ["apk"],
                 "Collector requires the original full Godot Fold7 APK workflow")
    projects = policy.get("gitlab_projects")
    gate.require(len(projects) == 1 and str(projects[0].get("id")) == "89577832"
                 and projects[0].get("path") == REPOSITORY,
                 "Collector requires the actual independent IMPERATHEN GitLab project")
    gate.require(plan.get("schema") == "game.github-proof-plan/v1"
                 and plan.get("artifact_profile") == "imperathen-fold7-full/v1"
                 and plan.get("expected_package") == PACKAGE,
                 "Missing project-specific full-release proof plan")
    checks = plan.get("checks")
    gate.require(isinstance(checks, list) and all(isinstance(item, dict) for item in checks)
                 and {item.get("id") for item in checks} == {item["id"] for item in policy["required_checks"]}
                 and len(checks) == len(policy["required_checks"]),
                 "Job plan differs from mandatory product checks")
    for check in checks:
        gate.require(isinstance(check.get("jobs"), list) and check["jobs"]
                     and len(check["jobs"]) == len(set(check["jobs"]))
                     and set(check["jobs"]) <= set(REQUIRED_STEPS)
                     and isinstance(check.get("artifacts"), list) and check["artifacts"]
                     and len(check["artifacts"]) == len(set(check["artifacts"])),
                     "Proof check has missing, ambiguous or foreign jobs/artifacts")
    gate.require({name for check in checks for name in check["jobs"]} == set(REQUIRED_STEPS),
                 "Both original full build and actual visual jobs are mandatory")
    gate.require({name for check in checks for name in check["artifacts"]}
                 == {APK_ARTIFACT, GATE_ARTIFACT, VISUAL_ARTIFACT}
                 and plan.get("apk_artifact") == APK_ARTIFACT
                 and plan.get("gate_artifact") == GATE_ARTIFACT
                 and plan.get("visual_artifact") == VISUAL_ARTIFACT,
                 "Plan does not select the three actual Fold7 artifact families")
    gate.require(plan.get("collector_job") == "imperathen-dual-proof-collector",
                 "An explicitly wired separate IMPERATHEN collector job is required")


def validate_full_jobs(jobs: list[dict], plan: dict, run_id: str, commit: str) -> dict:
    selected = validate_jobs(jobs, plan)
    for name, steps in REQUIRED_STEPS.items():
        candidates = [job for job in jobs if job.get("name") == name]
        gate.require(len(candidates) == 1, "Missing or ambiguous full Fold7 job")
        job = candidates[0]
        gate.require(job.get("run_id") == int(run_id) and job.get("head_sha") == commit,
                     "Full Fold7 job belongs to another run or commit")
        for required in steps:
            matches = [step for step in job["steps"] if step.get("name") == required]
            gate.require(len(matches) == 1 and matches[0].get("status") == "completed"
                         and matches[0].get("conclusion") == "success",
                         "Mandatory original Fold7 step did not execute successfully: " + required)
    return selected



def validate_artifact_producer(metadata: dict, name: str, jobs: list[dict]) -> None:
    producer = VISUAL_JOB if name.startswith("imperathen-city-original-framebuffers-") else BUILD_JOB
    candidates = [job for job in jobs if job.get("name") == producer]
    gate.require(len(candidates) == 1, "Original artifact producer is missing or ambiguous")
    job = candidates[0]
    created = gate.timestamp(metadata.get("created_at"), "artifact creation")
    gate.require(gate.timestamp(job.get("started_at"), "producer start") <= created
                 <= gate.timestamp(job.get("completed_at"), "producer completion"),
                 "Original artifact is stale or outside this actual job execution")


def verify_android_identity(apk: Path, expected: str) -> str:
    signer = os.environ.get("APKSIGNER") or shutil.which("apksigner")
    inspector = os.environ.get("AAPT2") or shutil.which("aapt2")
    gate.require(bool(signer) and bool(inspector), "Actual apksigner and aapt2 are mandatory")
    environment = {"PATH": os.defpath, "LANG": "C.UTF-8"}
    if os.environ.get("JAVA_HOME"):
        environment["JAVA_HOME"] = os.environ["JAVA_HOME"]
    signing = subprocess.run([str(signer), "verify", "--verbose", "--print-certs", str(apk)],
                             check=False, text=True, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, env=environment, timeout=120)
    certificates = re.findall(r"Signer #\d+ certificate SHA-256 digest:\s*([0-9a-fA-F]{64})", signing.stdout)
    gate.require(signing.returncode == 0 and len(certificates) == 1
                 and certificates[0].lower() == expected, "Actual APK signing identity differs")
    manifest = subprocess.run([str(inspector), "dump", "badging", str(apk)],
                              check=False, text=True, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, env=environment, timeout=120)
    gate.require(manifest.returncode == 0
                 and re.search(r"^package: name='" + re.escape(PACKAGE) + r"' ", manifest.stdout, re.MULTILINE)
                 and "native-code: 'arm64-v8a'" in manifest.stdout.splitlines(),
                 "Actual APK package or ARM64 identity differs")
    return certificates[0].lower()


def bind_imperathen_apk(apk_root: Path, evidence_root: Path, source: dict, policy: dict,
                       identity_verifier=verify_android_identity) -> tuple[Path, dict]:
    """Bind existing Godot builder/validator/motion receipts to the actual APK."""
    gate.require(source.get("repository") == REPOSITORY
                 and policy.get("repository") == REPOSITORY
                 and gate.HEX40.fullmatch(str(source.get("commit", ""))) is not None,
                 "APK source is not the exact IMPERATHEN repository/commit")
    name = "IMPERATHEN-Fold7-update-" + source["commit"][:8] + ".apk"
    apk = gate.contained_file(apk_root, name)
    gate.require(list(apk_root.rglob("*.apk")) == [apk], "APK archive contains extra or ambiguous packages")
    checksum, size = gate.file_sha256(apk), apk.stat().st_size
    build_path = gate.contained_file(apk_root, apk.with_suffix(".build.json").name)
    validation_path = gate.contained_file(apk_root, apk.with_suffix(".validation.json").name)
    delivery_path = gate.contained_file(apk_root, "DELIVERY_STATUS.json")
    build, validation, delivery = (gate.read_json(path) for path in (build_path, validation_path, delivery_path))
    gate.require(size > 0 and build.get("status") == "verified_debug_apk"
                 and build.get("source_commit") == source["commit"] and build.get("package") == PACKAGE
                 and build.get("apk") == name and build.get("apk_sha256") == checksum
                 and type(build.get("apk_size_bytes")) is int and build["apk_size_bytes"] == size
                 and build.get("test_snapshot_evidence_sha256") is None
                 and build.get("release_approved") == "motion_gate_passed_device_qa_pending",
                 "Actual full-release Godot build receipt is missing, stale or is only a test snapshot")
    certificate = policy.get("expected_signing_certificate_sha256")
    signing = build.get("signing_identity", {})
    gate.require(gate.HEX64.fullmatch(str(certificate)) is not None
                 and signing.get("status") == "verified" and signing.get("apk_sha256") == checksum
                 and signing.get("signer_certificates_sha256") == [certificate],
                 "Builder does not bind the accepted original APK signer")
    required = [row for row in validation.get("checks", []) if isinstance(row, dict) and row.get("required") is True]
    gate.require(validation.get("passed") is True and validation.get("overall_status") == "pass"
                 and validation.get("expected_package") == PACKAGE
                 and validation.get("expected_abi") == "arm64-v8a"
                 and validation.get("manifest", {}).get("package") == PACKAGE
                 and validation.get("apk", {}).get("sha256") == checksum
                 and validation.get("apk", {}).get("size_bytes") == size
                 and required and all(row.get("status") == "pass" for row in required),
                 "Original APK validator evidence does not bind these package bytes")
    gate.require(delivery.get("apk") == name and delivery.get("package") == PACKAGE
                 and delivery.get("signing_mode") == "original_certificate_pin_present",
                 "Delivery evidence is not the original signed IMPERATHEN package")
    gate_path = gate.contained_file(evidence_root, "engine-checks/motion-gate.json")
    engine_path = gate.contained_file(evidence_root, "engine-checks/validation_report.json")
    motion, engine = gate.read_json(gate_path), gate.read_json(engine_path)
    fingerprint = build.get("motion_source_fingerprint")
    gate.require(gate.HEX64.fullmatch(str(fingerprint)) is not None
                 and motion.get("passed") is True and motion.get("source_commit") == source["commit"]
                 and motion.get("source_fingerprint") == fingerprint
                 and motion.get("failures") == []
                 and build.get("motion_gate_sha256") == gate.file_sha256(gate_path)
                 and engine.get("passed") is True and engine.get("source_commit") == source["commit"]
                 and engine.get("motion_source_fingerprint") == fingerprint,
                 "Full current motion/engine acceptance is missing or failed")
    source_file = gate.contained_file(evidence_root, "source-commit.txt")
    gate.require(source_file.read_text().strip() == source["commit"], "Gate evidence has another source")
    rows = gate.contained_file(evidence_root, "release-gates.tsv").read_text().splitlines()
    gate.require(rows and rows[0] == "gate\texit_code", "Original release gate table is missing")
    parsed = [row.split("\t") for row in rows[1:]]
    gate.require(len(parsed) == len(RELEASE_GATES) and all(len(row) == 2 for row in parsed)
                 and {row[0] for row in parsed} == RELEASE_GATES
                 and all(row[1] == "0" for row in parsed), "Original full release gate coverage did not pass")
    gate.require(identity_verifier(apk, certificate) == certificate,
                 "Independent actual APK package/signature verification failed")
    return apk, {
        "schema": "imperathen.materialized-build-inputs/v1",
        "source_commit": source["commit"],
        "fingerprint_scope": "tools/motion_quality_gate.py:source_fingerprint",
        # Both names preserve the same existing producer hash, not two measurements.
        # Its scope includes actual staged prototype bytes, textures and tests.
        "materialized_source_fingerprint": fingerprint,
        "motion_source_fingerprint": fingerprint,
        "build_report_sha256": gate.file_sha256(build_path),
        "validation_report_sha256": gate.file_sha256(validation_path),
        "motion_gate_sha256": gate.file_sha256(gate_path),
        "signing_certificate_sha256": certificate,
        "package": PACKAGE, "physical_device_acceptance": "not_implied",
    }


def collect(root: Path, output: Path) -> dict:
    policy = gate.read_json(root / "ci/dual-platform-policy.json")
    plan = gate.read_json(root / "ci/github-proof-plan.json")
    validate_imperathen_plan(policy, plan)
    gate.require(VISUAL_EVIDENCE_COLLECTION_READY,
                 "TECHNICAL BLOCKER: complete original framebuffer, renderer and visual-check evidence "
                 "is not yet validated; this full-release collector cannot emit proof")
    gate.require(not output.exists(), "Proof output must be a new directory")
    source, inventory = gate.collect_source(root, policy)
    run_id = os.environ.get("GITHUB_RUN_ID", "")
    gate.require(re.fullmatch(r"[1-9][0-9]*", run_id) is not None
                 and os.environ.get("GITHUB_REPOSITORY") == policy["repository"]
                 and os.environ.get("GITHUB_SHA") == source["commit"], "Collector is not running for the exact source")
    run_url = f"https://api.github.com/repos/{policy['repository']}/actions/runs/{run_id}"
    run = gate.api_get(run_url, "github")
    gate.require(run.get("id") == int(run_id) and run.get("head_sha") == source["commit"]
                 and run.get("repository", {}).get("full_name") == REPOSITORY
                 and type(run.get("run_number")) is int and run["run_number"] > 0
                 and str(run["run_number"]) == os.environ.get("GITHUB_RUN_NUMBER")
                 and str(run.get("path", "")).split("@", 1)[0] == WORKFLOW,
                 "Collector run identity differs")
    attempt = run.get("run_attempt")
    gate.require(type(attempt) is int and attempt > 0
                 and str(attempt) == os.environ.get("GITHUB_RUN_ATTEMPT"), "GitHub run attempt is missing or stale")
    jobs = pages(f"{run_url}/attempts/{attempt}/jobs", "github", "jobs")
    selected = validate_full_jobs(jobs, plan, run_id, source["commit"])
    own_jobs = [job for job in jobs if job.get("name") == plan["collector_job"]]
    gate.require(len(own_jobs) == 1 and str(own_jobs[0].get("id", "")).isdigit()
                 and own_jobs[0].get("run_id") == int(run_id)
                 and own_jobs[0].get("head_sha") == source["commit"], "Collector job identity is missing")
    executable = shutil.which(plan["engine_executable"])
    gate.require(bool(executable), "The actual QA engine executable is missing")
    engine = Path(executable).resolve()
    gate.require(gate.file_sha256(engine) == policy["engine"]["binary_sha256"],
                 "Engine bytes differ before execution")
    engine_version = subprocess.check_output([str(engine), "--version"], text=True,
                                            env={"PATH": os.defpath, "LANG": "C.UTF-8"}).strip()
    gate.require(engine_version.startswith(policy["engine"]["version"] + ".")
                 and gate.file_sha256(engine) == policy["engine"]["binary_sha256"],
                 "Actual engine differs from the reviewed version or binary")
    output.mkdir(parents=True)
    (output / "source-files.json").write_text(json.dumps(inventory, indent=2) + "\n", encoding="utf-8")
    (output / "evidence").mkdir()
    validations = []
    original_artifacts = {}
    with tempfile.TemporaryDirectory(prefix="imperathen-original-qa-artifacts-") as temporary:
        temporary = Path(temporary)
        for check in plan["checks"]:
            evidence_path = output / "evidence" / (check["id"] + ".zip")
            with zipfile.ZipFile(evidence_path, "w", zipfile.ZIP_STORED) as evidence:
                evidence.writestr("executed-jobs.json", json.dumps(selected[check["id"]], indent=2))
                for name_template in check["artifacts"]:
                    name = name_template.replace("{run_number}", str(run["run_number"]))
                    if name not in original_artifacts:
                        metadata = github_artifact(policy, run_id, source["commit"], name)
                        validate_artifact_producer(metadata, name, jobs)
                        archive = temporary / (str(metadata["id"]) + ".zip")
                        download_github_artifact(policy, metadata, archive)
                        original_artifacts[name] = (metadata, archive)
                    metadata, archive = original_artifacts[name]
                    evidence.write(archive, name + ".zip")
                    evidence.writestr(name + ".metadata.json", json.dumps(metadata, indent=2))
            validations.append({"id": check["id"], "status": "passed", "executed": True, "return_code": 0,
                                "evidence": evidence_path.relative_to(output).as_posix(),
                                "evidence_sha256": gate.file_sha256(evidence_path)})
        apk_artifact_name = plan["apk_artifact"].replace("{run_number}", str(run["run_number"]))
        gate.require(apk_artifact_name in original_artifacts, "APK artifact is not part of the mandatory checks")
        extracted = temporary / "apk-source"
        extract_archive(original_artifacts[apk_artifact_name][1], extracted)
        gate_name = plan["gate_artifact"].replace("{run_number}", str(run["run_number"]))
        visual_name = plan["visual_artifact"].replace("{run_number}", str(run["run_number"]))
        gate.require(gate_name in original_artifacts and visual_name in original_artifacts,
                     "Mandatory original gate/visual archives are missing")
        gate_root, visual_root = temporary / "gate-source", temporary / "visual-source"
        extract_archive(original_artifacts[gate_name][1], gate_root)
        extract_archive(original_artifacts[visual_name][1], visual_root)
        gate.require(gate.contained_file(visual_root, "source-commit.txt").read_text().strip() == source["commit"],
                     "Actual visual evidence belongs to another source")
        apk_source, build_binding = bind_imperathen_apk(extracted, gate_root, source, policy)
        (output / "artifacts").mkdir()
        apk = output / "artifacts" / apk_source.name
        shutil.copyfile(apk_source, apk)
        gate.require(gate.file_sha256(apk) == gate.file_sha256(apk_source), "APK changed while collecting proof")

    started = min(gate.timestamp(job["started_at"], "QA job start") for jobs in selected.values() for job in jobs)
    record = {
        "schema": gate.PROVENANCE_SCHEMA, "source": source, "source_manifest": "source-files.json",
        "environment": {"provider": "github", "run_id": run_id, "job_id": str(own_jobs[0]["id"]),
                        "url": f"https://github.com/{policy['repository']}/actions/runs/{run_id}",
                        "fresh_checkout": True, "fresh_import": True,
                        "engine_version": policy["engine"]["version"], "engine_binary_sha256": gate.file_sha256(engine),
                        "started_at": started.isoformat(), "finished_at": datetime.now(timezone.utc).isoformat()},
        "validation": {"plan_sha256": gate.object_sha256(policy), "status": "passed", "checks": validations},
        "artifacts": [{"kind": "apk", "path": apk.relative_to(output).as_posix(), "bytes": apk.stat().st_size,
                       "sha256": gate.file_sha256(apk), "source_commit": source["commit"],
                       "signing_certificate_sha256": policy["expected_signing_certificate_sha256"]}],
        "imperathen_build_binding": build_binding,
    }
    gate.validate_record(record, output, policy, "github", signature_verifier=verify_android_identity)
    (output / "provenance.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-directory", type=Path, required=True)
    args = parser.parse_args()
    try:
        record = collect(Path(__file__).resolve().parents[1], args.output_directory)
        print("Original GitHub QA proof assembled for " + record["source"]["commit"]
              + ". Workflow completion and independent GitLab acceptance remain mandatory.")
        return 0
    except (gate.GateError, ValueError, OSError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        print("QA PROOF COLLECTION BLOCKED: " + str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
