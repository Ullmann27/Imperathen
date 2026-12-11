#!/usr/bin/env python3
"""Supplemental, explicitly manual GitLab execution of fresh canonical GitHub source.

The fixed GitHub ref is resolved through real Git. The actual GitLab controller
commit remains CI_COMMIT_SHA. Neither job repairs commit parity or grants release
approval; a candidate is published only after the exact recipe completes.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import traceback

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location("canonical_cloud_workflow", HERE / "cloud_workflow.py")
CI = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CI)

CANONICAL_URL = "https://github.com/Ullmann27/Imperathen.git"
CANONICAL_REF = "refs/heads/integration/github-gitlab-quality-local-apk-20261130"
RELEASE_MODES = {"release-build": "build", "release-visual": "visual"}
DIAGNOSTIC_DIRECTORIES = (
    "test-snapshot", "snapshot-core", "snapshot-motion", "city", "voice", "marcus",
    "kick-rebake", "engine-checks", "mobile", "visual", "signing-recovery",
)
DIAGNOSTIC_SUFFIXES = {".json", ".txt", ".log", ".tsv", ".png", ".webp", ".sha256"}
EVOLUTION_CAPTURE = "artifacts/test-snapshot/evolution-capture"
CAPTURE_MEDIA_SUFFIXES = {".mp4", ".jpg"}


def execution_environment(incoming: dict[str, str], *, release_signing: bool = False) -> dict[str, str]:
    """Keep real provider facts; omit repository tokens and unrelated credentials."""
    result = {key: incoming[key] for key in CI.SAFE_ENV if key in incoming}
    result.update({"PYTHONDONTWRITEBYTECODE": "1", "PYTHONUNBUFFERED": "1",
                   "GIT_TERMINAL_PROMPT": "0", "GIT_CONFIG_NOSYSTEM": "1",
                   "GIT_CONFIG_GLOBAL": os.devnull, "GIT_LFS_SKIP_SMUDGE": "1"})
    if release_signing:
        names = tuple("IMPERATHEN_UPDATE_" + name for name in CI.LEGACY.SIGNING)
        supplied = [bool(incoming.get(name)) for name in names]
        CI.require(not any(supplied) or all(supplied),
                   "All four original signing inputs or none are required")
        if all(supplied):
            CI.require(all(isinstance(incoming[name], str) for name in names),
                       "Original signing inputs must be environment strings")
            result.update({name: incoming[name] for name in names})
    return result


def git(*arguments: str, cwd: Path | None = None, environment: dict | None = None) -> str:
    command = ["git", "-c", "credential.helper=", "-c", "core.askPass=", *arguments]
    result = subprocess.run(command, cwd=cwd, env=environment, text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=900, check=False)
    if result.returncode:
        raise ValueError("Git operation failed: " + arguments[0] + ": " + result.stderr[-6000:])
    CI.require(len(result.stdout) <= 2_000_000, "Unexpectedly large Git response")
    return result.stdout.strip()


def parse_ref(value: str) -> str:
    rows = value.splitlines()
    CI.require(len(rows) == 1, "Canonical branch must resolve to exactly one ref")
    fields = rows[0].split()
    CI.require(len(fields) == 2 and CI.SHA1.fullmatch(fields[0]) is not None
               and fields[1] == CANONICAL_REF, "Invalid canonical branch identity")
    return fields[0]


def remote_head(environment: dict) -> str:
    return parse_ref(git("ls-remote", "--exit-code", "--heads", CANONICAL_URL,
                         CANONICAL_REF, environment=environment))


def materialize(root: Path, environment: dict) -> None:
    git("lfs", "install", "--local", cwd=root, environment=environment)
    git("lfs", "pull", cwd=root, environment=environment)
    git("-c", "protocol.file.allow=never", "-c", "protocol.ext.allow=never",
        "submodule", "update", "--init", "--recursive", "--depth", "1",
        cwd=root, environment=environment)
    git("submodule", "foreach", "--recursive",
        "git -c credential.helper= -c core.askPass= lfs pull", cwd=root, environment=environment)


def checkout_fresh(root: Path, environment: dict) -> dict:
    CI.require(not root.exists() and not root.is_symlink(), "Fresh product checkout already exists")
    before = remote_head(environment)
    root.mkdir(parents=False)
    git("init", "--quiet", cwd=root, environment=environment)
    git("remote", "add", "origin", CANONICAL_URL, cwd=root, environment=environment)
    git("fetch", "--depth", "1", "--no-tags", "origin", CANONICAL_REF,
        cwd=root, environment=environment)
    fetched = git("rev-parse", "FETCH_HEAD", cwd=root, environment=environment)
    CI.require(fetched == before, "Canonical branch moved between readback and fetch")
    git("checkout", "--quiet", "--detach", fetched, cwd=root, environment=environment)
    materialize(root, environment)
    CI.require(git("rev-parse", "HEAD", cwd=root, environment=environment) == before,
               "Fresh checkout differs from the resolved GitHub commit")
    CI.require(remote_head(environment) == before, "Canonical branch moved while materializing source")
    return {"repository": CI.REPOSITORY, "remote": CANONICAL_URL, "ref": CANONICAL_REF,
            "resolved_commit": before,
            "resolved_tree": git("rev-parse", "HEAD^{tree}", cwd=root, environment=environment),
            "observed_at_utc": datetime.now(timezone.utc).isoformat(),
            "method": "fresh ls-remote, fetch, detached checkout and second ls-remote"}


def run_control(command: list[str], root: Path, environment: dict, log: Path, timeout: int) -> None:
    log.parent.mkdir(parents=True, exist_ok=True)
    with log.open("x", encoding="utf-8") as output:
        result = subprocess.run(command, cwd=root, env=environment, stdout=output,
                                stderr=subprocess.STDOUT, timeout=timeout, check=False)
    CI.require(result.returncode == 0, "Required command failed; see " + log.name)


def capture_transfer_contract(root: Path) -> tuple[dict, dict]:
    """Admit media only from the complete existing native capture validator."""
    directory = root / EVOLUTION_CAPTURE
    manifest = directory / "capture-manifest.json"
    if not directory.exists() and not directory.is_symlink():
        return {"status": "not_available"}, {}
    cursor = root
    for part in Path(EVOLUTION_CAPTURE).parts:
        cursor /= part
        CI.require(not cursor.is_symlink(), "Capture directory symlink is forbidden")
    if not manifest.exists() and not manifest.is_symlink():
        return {"status": "incomplete"}, {}
    manifest = CI.LEGACY.regular(root, manifest.relative_to(root).as_posix())
    receipt = CI.LEGACY.read_json(manifest.read_bytes())
    if receipt.get("capture_completed") is not True:
        return {"status": "incomplete"}, {}
    helper = CI._module("canonical_evolution_capture", root / "tools/cinematic/capture_evolution_snapshot.py")
    proof = helper.validate_capture(root, directory)
    bound = proof["artifact_sha256"]
    CI.require(proof.get("status") == "captured_unreviewed" and proof.get("visual_quality_approved") is False
               and isinstance(bound, dict) and bound, "Capture transfer has no complete unreviewed evidence")
    for relative, metadata in bound.items():
        CI.require(isinstance(relative, str) and Path(relative).as_posix() == relative,
                   "Capture path is not canonical")
        path = CI.LEGACY.regular(directory, relative)
        cursor = directory
        for part in Path(relative).parts:
            cursor /= part
            CI.require(not cursor.is_symlink(), "Capture file traverses a symlink")
        CI.require(path.suffix.lower() in DIAGNOSTIC_SUFFIXES | CAPTURE_MEDIA_SUFFIXES,
                   "Capture manifest contains an unsupported file type")
        CI.require(isinstance(metadata, dict) and type(metadata.get("bytes")) is int
                   and metadata["bytes"] >= 0 and isinstance(metadata.get("sha256"), str)
                   and CI.SHA256.fullmatch(metadata["sha256"]), "Invalid capture file byte identity")
    expected = {**bound, "capture-manifest.json": {
        "sha256": proof["manifest_sha256"], "bytes": manifest.stat().st_size}}
    return {"status": "validated_for_copy", "manifest_sha256": proof["manifest_sha256"],
            "visual_quality_approved": False}, expected


def collect_diagnostics(root: Path, output: Path) -> dict:
    """Retain diagnostics and the narrowly verified encrypted QA recovery bundle."""
    collected, omitted = [], []
    try:
        capture, capture_files = capture_transfer_contract(root)
    except Exception as error:
        # A failed/incomplete capture must not hide the rest of the failed job's
        # logs. Its media stay excluded, and a successful candidate is blocked.
        capture, capture_files = {"status": "rejected", "error": f"{type(error).__name__}: {error}"}, {}
    capture_directory = root / EVOLUTION_CAPTURE
    recovery = None
    encrypted_backup = None
    if (root / "artifacts/signing-recovery").exists():
        helper = CI._module("canonical_qa_recovery", root / "tools/ci/qa_signing_backup.py")
        recovery = helper.validate(root)
        encrypted_backup = root / "artifacts/signing-recovery/qa-keystore.cms"
    candidates = [root / "artifacts/source-commit.txt", root / "artifacts/release-gates.tsv"]
    for directory in DIAGNOSTIC_DIRECTORIES:
        parent = root / "artifacts" / directory
        if parent.exists():
            CI.require(parent.is_dir() and not parent.is_symlink(), "Diagnostic directory is not regular")
            candidates.extend(sorted(parent.rglob("*")))
    for source in candidates:
        in_capture = source.is_relative_to(capture_directory)
        if in_capture and source.is_symlink():
            capture = {"status": "rejected", "error": "Capture symlink is forbidden"}
            capture_files = {}
            omitted.append({"path": source.relative_to(root).as_posix(), "reason": "unsafe capture symlink"})
            continue
        if source.is_dir():
            CI.require(not source.is_symlink(), "Diagnostic directory symlink is forbidden")
            continue
        if not source.exists() and not source.is_symlink():
            continue
        relative = source.relative_to(root).as_posix()
        CI.require(source.is_file() and not source.is_symlink() and source.resolve().is_relative_to(root.resolve()),
                   "Diagnostic path escapes the actual product evidence")
        capture_relative = source.relative_to(capture_directory).as_posix() if in_capture else None
        identity = capture_files.get(capture_relative)
        if source.suffix.lower() not in DIAGNOSTIC_SUFFIXES and source != encrypted_backup and identity is None:
            omitted.append({"path": relative, "reason": "not a diagnostic file type",
                            "bytes": source.stat().st_size})
            continue
        target = output / "evidence" / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        CI.require(not target.exists(), "Diagnostic output already exists")
        shutil.copyfile(source, target)
        digest = CI.sha256(source)
        CI.require(CI.sha256(target) == digest, "Diagnostic copy differs")
        if identity is not None:
            CI.require(digest == identity["sha256"] and source.stat().st_size == identity["bytes"]
                       and target.stat().st_size == identity["bytes"], "Capture copy differs from its final manifest")
        collected.append({"path": relative, "bytes": source.stat().st_size, "sha256": digest})
    if capture.get("status") == "validated_for_copy":
        transferred = {row["path"][len(EVOLUTION_CAPTURE) + 1:]: {"sha256": row["sha256"], "bytes": row["bytes"]}
                       for row in collected if row["path"].startswith(EVOLUTION_CAPTURE + "/")}
        CI.require(transferred == capture_files, "Capture transfer is incomplete or contains unbound files")
        capture.update(status="copied_and_verified", files=len(transferred),
                       bytes=sum(row["bytes"] for row in transferred.values()))
    value = {"files": collected, "omitted_files": omitted,
             "scope": "diagnostics, manifest-bound unreviewed captures and verified encrypted QA recovery; no plaintext keys or raw APKs",
             "encrypted_qa_recovery": recovery, "evolution_capture": capture}
    CI.LEGACY.write_json(output / "diagnostic-files.json", value)
    return value


def publication_contract(result: dict, receipt: dict, job: dict) -> None:
    for key in ("repository", "provider", "ci_control_commit", "ci_control_tree", "project_id",
                "pipeline_id", "pipeline_url", "job_id", "job_url",
                "product_source_commit", "product_source_tree", "source_tree_entries_sha256"):
        CI.require(result.get(key) == receipt.get(key) and receipt.get(key) is not None,
                   "Candidate execution identity differs: " + key)
    CI.require(result.get("passed") is True and result.get("provider") == "gitlab"
               and result.get("recipe") == "playable-snapshot"
               and result.get("job") == CI.RECIPES["playable-snapshot"]["jobs"]["build"]
               and result.get("workflow") == CI.RECIPES["playable-snapshot"]["path"]
               and result.get("workflow_sha256") == CI.RECIPES["playable-snapshot"]["sha256"]
               and result.get("toolchain_unchanged_after_execution") is True,
               "Exact canonical snapshot execution did not pass")
    CI.require(result.get("release_approved") is False
               and result.get("same_commit_dual_platform_acceptance") is False,
               "Supplemental execution cannot claim release or dual-platform acceptance")
    steps = result.get("steps")
    CI.require(isinstance(steps, list) and len(steps) == len(job["steps"]),
               "Candidate execution step coverage is incomplete")
    for index, (record, original) in enumerate(zip(steps, job["steps"])):
        CI.require(isinstance(record, dict) and type(record.get("index")) is int
                   and record["index"] == index
                   and record.get("name") == original.get("name", original.get("uses")),
                   "Candidate step identity differs from the exact recipe")
        action = original.get("uses")
        if action == CI.LEGACY.CHECKOUT:
            CI.require(record.get("status") == "canonical_github_source_verified", "Source step did not pass")
        elif action == CI.LEGACY.UPLOAD:
            CI.require(record.get("status") == "provider_artifact_collection_required"
                       and record.get("is_upload_or_release_confirmation") is False,
                       "Original upload step has an untrue provider claim")
        elif record.get("status") == "original_optional_input_unavailable":
            CI.require(original.get("continue-on-error") is True, "Required step was treated as optional")
        else:
            CI.require(record.get("status") == "passed" and type(record.get("exit_code")) is int
                       and record["exit_code"] == 0, "Required original step did not pass")


def registry_preflight(root: Path, receipt: dict, token: str) -> dict:
    """Verify live job and package-read access before allocating build resources."""
    publisher = CI._module("imperathen_registry_publisher",
                           CI.LEGACY.regular(root, "tools/ci/gitlab_candidate_package.py"))
    client = publisher.RegistryClient(token)
    job = publisher.actual_job(client, receipt)
    rows = client.list_all(publisher.API_ROOT, {
        "package_type": "generic", "package_name": publisher.PACKAGE_NAME,
    })
    managed = []
    for row in rows:
        if row.get("name") != publisher.PACKAGE_NAME:
            continue
        CI.require(type(row.get("id")) is int and row["id"] > 0
                   and row.get("package_type") == "generic"
                   and isinstance(row.get("version"), str) and row["version"],
                   "Registry preflight returned malformed package metadata")
        managed.append({"id": row["id"], "version": row["version"]})
    return {"schema": "imperathen.registry-read-preflight/v1", "actual_job": job,
            "package_name": publisher.PACKAGE_NAME, "existing_packages": managed,
            "package_metadata_read_verified": True, "write_permission_tested": False,
            "apk_download_verified": False, "retention_verified": False,
            "release_approved": False}


def publish_candidate(root: Path, output: Path, receipt: dict, result: dict) -> dict:
    _, job = CI.recipe(root, "playable-snapshot", "build", execute=True)
    publication_contract(result, receipt, job)
    candidate = CI.verify_candidate(root, receipt, "playable-snapshot")
    CI.require(candidate == result.get("candidate"), "Candidate changed after the actual workflow")
    source = CI.LEGACY.regular(root, candidate["path"])
    destination = output / "verified-candidate"
    staging = output / ".candidate-staging"
    CI.require(not destination.exists() and not staging.exists(), "Candidate publication already exists")
    staging.mkdir()
    try:
        target = staging / source.name
        # Both paths are inside this one fresh GitLab workspace. Avoid a second 1-GB copy.
        os.link(source, target, follow_symlinks=False)
        CI.require(target.stat().st_size == candidate["bytes"] and CI.sha256(target) == candidate["sha256"],
                   "Published APK bytes differ from the verified candidate")
        paths = [source.with_suffix(".build.json"), source.with_suffix(".validation.json"),
                 root / "artifacts/mobile/DELIVERY_STATUS.json",
                 root / "artifacts/mobile/certificate-proof.txt", root / "artifacts/mobile/SHA256SUMS.txt"]
        records = []
        for path in paths:
            actual = CI.LEGACY.regular(root, path.relative_to(root).as_posix())
            shutil.copyfile(actual, staging / actual.name)
            records.append({"file": actual.name, "bytes": actual.stat().st_size, "sha256": CI.sha256(actual)})
        publication = {**receipt, "recipe": "playable-snapshot", "workflow": result["workflow"],
                       "workflow_sha256": result["workflow_sha256"], "candidate": candidate,
                       "receipts": records, "download_readback": "not_yet_performed",
                       "release_approved": False, "same_commit_dual_platform_acceptance": False,
                       "physical_device_test": "not_run"}
        CI.LEGACY.write_json(staging / "PUBLICATION.json", publication)
        os.replace(staging, destination)
        return publication
    except BaseException:
        shutil.rmtree(staging)
        raise


def release_execution_contract(result: dict, receipt: dict, kind: str, job: dict) -> None:
    """Accept only the complete pinned release job as supplemental technical evidence."""
    CI.require(kind in ("build", "visual"), "Unknown release job kind")
    for key in ("repository", "provider", "ci_control_commit", "ci_control_tree", "project_id",
                "pipeline_id", "pipeline_url", "job_id", "job_url",
                "product_source_commit", "product_source_tree", "source_tree_entries_sha256"):
        CI.require(result.get(key) == receipt.get(key) and receipt.get(key) is not None,
                   "Release execution identity differs: " + key)
    CI.require(result.get("passed") is True and result.get("provider") == "gitlab"
               and result.get("recipe") == "release"
               and result.get("job") == CI.RECIPES["release"]["jobs"][kind]
               and result.get("workflow_sha256") == CI.RECIPES["release"]["sha256"]
               and result.get("toolchain_unchanged_after_execution") is True,
               "Exact canonical release execution did not pass")
    CI.require(result.get("release_approved") is False
               and result.get("same_commit_dual_platform_acceptance") is False
               and result.get("physical_device_test") == "not_run",
               "Supplemental release execution cannot claim product, parity or device approval")
    steps = result.get("steps")
    CI.require(isinstance(steps, list) and len(steps) == len(job["steps"]),
               "Release execution step coverage is incomplete")
    for index, (record, original) in enumerate(zip(steps, job["steps"])):
        CI.require(isinstance(record, dict) and type(record.get("index")) is int
                   and record["index"] == index
                   and record.get("name") == original.get("name", original.get("uses")),
                   "Release step identity differs from the exact recipe")
        action = original.get("uses")
        if action == CI.LEGACY.CHECKOUT:
            CI.require(record.get("status") == "canonical_github_source_verified", "Source step did not pass")
        elif action == CI.LEGACY.UPLOAD:
            CI.require(record.get("status") == "provider_artifact_collection_required"
                       and record.get("is_upload_or_release_confirmation") is False,
                       "Original upload step has an untrue provider claim")
        elif record.get("status") == "original_optional_input_unavailable":
            CI.require(original.get("continue-on-error") is True, "Required release step was treated as optional")
        else:
            CI.require(record.get("status") == "passed" and type(record.get("exit_code")) is int
                       and record["exit_code"] == 0, "Required original release step did not pass")


def preserve_release_candidate(root: Path, output: Path, receipt: dict, result: dict) -> dict:
    """Retain a fully checked release-recipe APK, with no public release claim."""
    _, job = CI.recipe(root, "release", "build", execute=True)
    release_execution_contract(result, receipt, "build", job)
    candidate = CI.verify_candidate(root, receipt, "release")
    CI.require(candidate == result.get("candidate"), "Release candidate changed after the actual workflow")
    source = CI.LEGACY.regular(root, candidate["path"])
    destination = output / "verified-release-candidate"
    staging = output / ".release-candidate-staging"
    CI.require(not destination.exists() and not staging.exists(), "Release candidate evidence already exists")
    staging.mkdir()
    try:
        target = staging / source.name
        os.link(source, target, follow_symlinks=False)
        CI.require(target.stat().st_size == candidate["bytes"] and CI.sha256(target) == candidate["sha256"],
                   "Retained release APK bytes differ from the verified candidate")
        paths = [source.with_suffix(".build.json"), source.with_suffix(".validation.json"),
                 root / "artifacts/mobile/DELIVERY_STATUS.json",
                 root / "artifacts/mobile/certificate-proof.txt", root / "artifacts/mobile/SHA256SUMS.txt",
                 root / "artifacts/release-gates.tsv"]
        records = []
        for path in paths:
            actual = CI.LEGACY.regular(root, path.relative_to(root).as_posix())
            shutil.copyfile(actual, staging / actual.name)
            records.append({"file": actual.name, "bytes": actual.stat().st_size, "sha256": CI.sha256(actual)})
        evidence = {**receipt, "recipe": "release", "candidate": candidate, "receipts": records,
                    "scope": "internal fully checked release-recipe APK; no public release approval",
                    "download_readback": "not_yet_performed", "independent_visual_job_required": True,
                    "release_approved": False, "same_commit_dual_platform_acceptance": False,
                    "physical_device_test": "not_run"}
        CI.LEGACY.write_json(staging / "CANDIDATE_STATUS.json", evidence)
        os.replace(staging, destination)
        return evidence
    except BaseException:
        shutil.rmtree(staging)
        raise


def registry_without_download(registry: dict, status: str) -> dict:
    """Keep historical upload evidence without exposing an unconfirmed APK URL."""
    def redact(value):
        if isinstance(value, dict):
            return {key: redact(item) for key, item in value.items() if key != "download_url"}
        if isinstance(value, list):
            return [redact(item) for item in value]
        return value

    return {**redact(registry), "download_available": False, "delivery_status": status}


def execute(mode: str, incoming: dict[str, str]) -> int:
    CI.require(mode in ("diagnostic", "candidate", *RELEASE_MODES), "Unknown canonical execution mode")
    # Validate the existing CI context before reading arbitrary CI_PROJECT_DIR paths.
    context = CI.provider_identity("gitlab", Path("."), incoming)
    control = Path(incoming["CI_PROJECT_DIR"]).resolve()
    environment = execution_environment(incoming)
    output = control / "artifacts" / ("canonical-source-" + mode)
    CI.require(not output.exists() and not output.is_symlink(), "Job evidence already exists")
    output.mkdir(parents=True)
    root = control / "canonical-job-source"
    manifest = {**context, "schema": "imperathen.canonical-source-job/v1", "mode": mode,
                "canonical_ref": CANONICAL_REF, "passed": False,
                "release_approved": False, "same_commit_dual_platform_acceptance": False,
                "physical_device_test": "not_run"}
    diagnostics = False
    try:
        # Original signing inputs reach only the release build. Git, controls,
        # bootstrap and the visual job never receive them. Invalid partial
        # inputs fail before checkout while retaining this job's failure record.
        workflow_environment = execution_environment(incoming, release_signing=mode == "release-build")
        resolved = checkout_fresh(root, environment)
        manifest["git_resolution"] = resolved
        canonical_tool = CI.LEGACY.regular(root, "tools/ci/canonical_source.py")
        CI.require(CI.sha256(canonical_tool) == CI.sha256(Path(__file__)),
                   "Controller canonical-source tooling differs from GitHub source")
        receipt = CI.source_receipt(root, resolved["resolved_commit"], context)
        CI.require(receipt["product_source_tree"] == resolved["resolved_tree"],
                   "GitHub API tree differs from the actual fresh Git tree")
        CI.LEGACY.write_json(output / "source.json", receipt)
        manifest["registry_preflight"] = registry_preflight(
            root, receipt, incoming.get("CI_JOB_TOKEN", ""))
        CI.LEGACY.write_json(output / "registry-preflight.json", manifest["registry_preflight"])
        recipe_name = "playable-snapshot" if mode == "candidate" else "release"
        kind = RELEASE_MODES.get(mode, "build")
        spec, job = CI.recipe(root, recipe_name, kind, execute=mode != "diagnostic")
        manifest["workflow"] = spec["path"]
        manifest["workflow_sha256"] = spec["sha256"]
        for pattern in ("cloud_workflow_test.py", "cloud_candidate_status_test.py", "canonical_source_test.py",
                        "gitlab_candidate_package_test.py", "apk_registry_retention_test.py", "qa_signing_backup_test.py"):
            CI.LEGACY.regular(root, "tests/" + pattern)
            log = output / "controls" / (pattern + ".log")
            run_control([sys.executable, "-B", "-m", "unittest", "discover", "-s", "tests",
                         "-p", pattern, "-v"], root, environment, log, 300)
            CI.require(re.search(r"^Ran [1-9][0-9]* tests? in ", log.read_text(), re.MULTILINE) is not None,
                       "Required control suite produced no actual tests")
        if mode == "diagnostic":
            CI.LEGACY.write_json(output / "contract.json", {
                **receipt, "workflow": spec["path"], "workflow_sha256": spec["sha256"],
                "scope": "source and recipe contract only", "build_executed": False,
                "game_tests_accepted": False, "apk_accepted": False,
            })
        else:
            tools = control / "canonical-job-tools"
            cache = control / "canonical-job-downloads"
            tool_receipt = output / "toolchain-installation.json"
            CI.require(not tools.exists() and not cache.exists(), "Toolchain must be freshly materialized")
            run_control([sys.executable, "-B", str(root / "tools/ci/bootstrap_local_android.py"),
                         "--provider", "gitlab", "--tool-root", str(tools),
                         "--download-cache", str(cache), "--receipt", str(tool_receipt),
                         "--components", "engine", "jdk", "sdk", "templates"],
                        root, environment, output / "toolchain-installation.log", 1800)
            toolchain = CI.toolchain_receipt(tool_receipt, root)
            installation = CI.LEGACY.read_json(tool_receipt.read_bytes())
            CI.require(installation.get("provider") == "gitlab" and installation.get("complete") is True,
                       "Fresh installation is incomplete or mislabeled")
            code = CI.run_job(root, recipe_name, kind, receipt, output / "execution",
                              workflow_environment, toolchain)
            diagnostic_record = collect_diagnostics(root, output)
            diagnostics = True
            CI.require(code == 0, "Required " + recipe_name + "/" + kind
                       + " execution failed; no APK will be retained")
            if mode == "candidate":
                CI.require(diagnostic_record.get("evolution_capture", {}).get("status") == "copied_and_verified",
                           "Complete manifest-bound Evolution media were not retained; no candidate publication")
            result = CI.LEGACY.read_json((output / "execution/result.json").read_bytes())
            CI.require(remote_head(environment) == resolved["resolved_commit"],
                       "Canonical branch moved during execution; preserve evidence and rebuild the new source")
            if mode == "candidate":
                publication = publish_candidate(root, output, receipt, result)
                manifest["publication"] = publication
                publisher = CI._module("imperathen_registry_publisher", root / "tools/ci/gitlab_candidate_package.py")
                registry_path = output / "registry-receipt.json"
                registry = publisher.publish(output / "verified-candidate", publication,
                                             incoming.get("CI_JOB_TOKEN", ""), registry_path)
                # Full upload readback is historical evidence until retention has
                # confirmed that this exact version is still one of the survivors.
                manifest["registry"] = registry_without_download(registry, "awaiting_retention")
                retention = CI._module("imperathen_registry_retention", root / "tools/ci/apk_registry_retention.py")
                signer = Path(toolchain["toolchain"]["android_sdk_root"]) / "build-tools/35.0.1/apksigner"
                retained = retention.guard(registry_path, signer, output / "registry-retention.json",
                                           apply=True, token=incoming.get("CI_JOB_TOKEN", ""),
                                           signer_environment={
                                               "JAVA_HOME": toolchain["toolchain"]["java_home"],
                                               "PATH": os.defpath, "LANG": "C.UTF-8",
                                           })
                manifest["registry_retention"] = retained
                manifest["registry"]["delivery_status"] = (
                    "retired" if retained.get("current_state") == "retired" else "retention_unconfirmed")
                CI.require(retained.get("rotation_complete") is True,
                           "Registry retention is not confirmed; preserve the verified upload and explicit blocker")
                identifier = registry.get("package_id")
                survivors = retained.get("retained")
                CI.require(type(identifier) is int and identifier > 0
                           and isinstance(survivors, list) and all(isinstance(row, dict) for row in survivors),
                           "Registry retention did not identify the actual surviving packages")
                matching = [row for row in survivors if row.get("package_id") == identifier]
                CI.require(retained.get("current_package_id") == identifier
                           and retained.get("current_state") == "retained"
                           and len(matching) == 1
                           and matching[0].get("version") == registry.get("package_version"),
                           "Current registry candidate is retired or is not uniquely retained; no current download")
                manifest["registry"] = {**registry, "download_available": True, "delivery_status": "retained"}
            elif kind == "build":
                manifest["retained_candidate"] = preserve_release_candidate(root, output, receipt, result)
            else:
                release_execution_contract(result, receipt, kind, job)
                manifest["artifact_scope"] = "actual release visual evidence; no APK or release approval"
        manifest["passed"] = True
        return 0
    except Exception as error:
        manifest["error"] = f"{type(error).__name__}: {error}"
        print("IMPERATHEN_CANONICAL_SOURCE_BLOCKED " + manifest["error"], file=sys.stderr, flush=True)
        traceback.print_exc()
        return 1
    finally:
        if not diagnostics and root.is_dir():
            try:
                collect_diagnostics(root, output)
            except Exception as error:
                manifest["diagnostic_collection_error"] = f"{type(error).__name__}: {error}"
        manifest["completed_at_utc"] = datetime.now(timezone.utc).isoformat()
        CI.LEGACY.write_json(output / "job.json", manifest)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("diagnostic", "candidate", *RELEASE_MODES))
    args = parser.parse_args()
    try:
        return execute(args.mode, dict(os.environ))
    except Exception as error:
        print(f"IMPERATHEN_CANONICAL_SOURCE_BLOCKED {type(error).__name__}: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

