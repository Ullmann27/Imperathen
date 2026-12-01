#!/usr/bin/env python3
"""Bind a separately packaged test candidate to actual functional/motion evidence."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from android_test_snapshot_evidence import FAILURE, require_test_snapshot
from motion_quality_gate import digest, regular_file, source_commit, source_fingerprint


def read_motion(proof: dict, evidence: Path) -> dict:
    evidence = evidence.resolve()
    paths = {name: evidence / name for name in ("validation_report.json", "motion-gate.json")}
    if any(not regular_file(evidence, path) for path in paths.values()):
        raise ValueError("Actual motion producer and gate receipts are required")
    validation, gate = [json.loads(path.read_text(encoding="utf-8")) for path in paths.values()]
    if (not isinstance(validation, dict) or not isinstance(gate, dict)
            or validation.get("passed") is not True
            or validation.get("source_unchanged_during_checks") is not True
            or not str(validation.get("engine", "")).startswith("4.7.2.stable.")
            or validation.get("scope") != "selected check groups"
            or validation.get("selected_checks") not in (["import", "motion_measurement"],
                                                          ["motion_measurement", "import"])):
        raise ValueError("Motion measurement did not run successfully on the required engine")
    if (validation.get("source_commit") != proof["source_commit"]
            or validation.get("motion_source_fingerprint") != proof["source_fingerprint"]
            or gate.get("source_commit") != proof["source_commit"]
            or gate.get("source_fingerprint") != proof["source_fingerprint"]):
        raise ValueError("Motion receipts belong to different or changed source bytes")
    failures = gate.get("failures")
    if (type(gate.get("passed")) is not bool or not isinstance(failures, list)
            or any(not isinstance(item, str) or not item.strip() for item in failures)
            or gate["passed"] != (not failures)):
        raise ValueError("Motion gate status contradicts its recorded failures")
    checks = validation.get("checks")
    expected = {"import": None, "motion_measurement": "MOTION_MEASURED"}
    if (not isinstance(checks, list) or len(checks) != 2
            or any(not isinstance(row, dict) for row in checks)
            or {row.get("check") for row in checks} != set(expected)):
        raise ValueError("Exactly two actual motion producer records are required")
    for row in checks:
        name = row["check"]
        marker = expected[name]
        log = evidence / (name + ".log")
        if (row.get("passed") is not True or type(row.get("exit_code")) is not int
                or row["exit_code"] != 0 or row.get("expected_marker") != marker
                or row.get("log") != log.name or not regular_file(evidence, log)):
            raise ValueError("Failed or missing motion producer log: " + name)
        body = log.read_text(encoding="utf-8")
        if not body.strip() or FAILURE.search(body) or (marker and marker not in body):
            raise ValueError("Invalid motion producer log: " + name)
    return gate


def record(root: Path, functional: Path, motion: Path, output: Path) -> dict:
    root = root.resolve()
    proof = require_test_snapshot(root, functional)
    gate = read_motion(proof, motion)
    if (source_commit(root) != proof["source_commit"]
            or source_fingerprint(root) != proof["source_fingerprint"]):
        raise ValueError("Source changed during candidate verification")
    result = {
        "schema_version": 1,
        "purpose": "explicit owner-requested integrated functional test candidate",
        "source_commit": proof["source_commit"],
        "source_fingerprint": proof["source_fingerprint"],
        "functional_validation_sha256": proof["validation_sha256"],
        "evolution_capture_manifest_sha256": proof["evolution_capture"]["manifest_sha256"],
        "motion_gate_sha256": digest(motion / "motion-gate.json"),
        "motion_quality_gate": "passed" if gate["passed"] else "failed",
        "motion_scope": "actual source-bound measurements; selected producer subset, not full release suite",
        "open_motion_and_coverage_failures": gate["failures"],
        "release_approved": False,
        "same_commit_dual_platform_acceptance": False,
        "physical_fold7_device_test": "not_run",
        "full_authored_voice_coverage": "see artifacts/voice/coverage.json",
        "private_meshy_originals": "only verified staged derivatives; see recovery/asset reports",
        "package": "at.heinz.imperathen.qa",
        "original_app_preserved": True,
        "signature": "isolated QA certificate, not a production update",
    }
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--functional", type=Path, default=ROOT / "artifacts/test-snapshot")
    parser.add_argument("--motion", type=Path, default=ROOT / "artifacts/snapshot-motion")
    parser.add_argument("--output", type=Path, default=ROOT / "artifacts/mobile/DELIVERY_STATUS.json")
    args = parser.parse_args()
    result = record(args.root, args.functional, args.motion, args.output)
    print("TEST_CANDIDATE_STATUS_RECORDED", result["source_commit"],
          "motion=" + result["motion_quality_gate"], "release_approved=false")
