#!/usr/bin/env python3
"""Run the complete, pinned Nullstand workflow on GitLab without GitHub secrets.

This is an adapter for the reviewed workflow, not a second set of quality gates.
Every original shell block runs unchanged, except two input-transport steps.
Archived GitHub metadata remains historical evidence, never a current test PASS.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import fnmatch
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import signal
import subprocess
import sys
import tempfile
import time
import urllib.parse
import urllib.request

import yaml


SOURCE_SHA = "d9cad7507ecd55beb8718e42c954c8b30d295785"
REPOSITORY = "Ullmann27/Imperathen"
PROJECT_ID = "89577832"
WORKFLOW = ".github/workflows/fold7-city-apk.yml"
WORKFLOW_SHA256 = "4656de3c1b65faad3a70bf0ba20cb69d142a24f4f050d5269d37869049c0ef0e"
WORKPLACE_SOURCE = "0a03eabc017ae9efad03f25adec10de4c4d9f0b0"
LOCK = "tools/ci/gitlab_inputs.lock.json"
JOBS = {"build": "real-city-arm64-qa-apk", "visual": "actual-city-visual-review"}
CHECKOUT = "actions/checkout@11d5960a326750d5838078e36cf38b85af677262"
DOWNLOAD = "actions/download-artifact@v4"
UPLOAD = "actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02"
WORKPLACE_STEP = "Stage only the exact reviewed Taberna and Fabrica originals"
REVIEWED_VOICE_STEP = "Fetch four source-bound voices only after their pinned runtime proof passes"
RUNS = {46131134266, 46147196180, 46156428119, 46195488078, 46300809848}
SHA256 = re.compile(r"[0-9a-f]{64}")
SHA1 = re.compile(r"[0-9a-f]{40}")
ENDPOINT = re.compile(r"/actions/(?:runs/[0-9]+(?:/artifacts\?per_page=100)?|artifacts/[0-9]+/zip)")
ENV_KEYS = {
    "GODOT_BIN", "TEMPLATE_DIR", "IMPERATHEN_REQUIRE_SEXTUS", "IMPERATHEN_REQUIRE_VIBIUS",
    "IMPERATHEN_REQUIRE_MARCUS", "KEYSTORE_PATH", "KEYSTORE_ALIAS", "IMPERATHEN_EXPECTED_SIGNER_SHA256",
    "GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD", "SIGNING_MODE", "APK_PACKAGE", "QA_PACKAGE_FLAG",
}
SIGNING = ("KEYSTORE_B64", "SIGNER_SHA256", "KEY_ALIAS", "KEY_PASSWORD")
RELEASE_GATES = {
    "city_routes", "quarter_graph", "quarter_buildings", "voice_coverage", "voice_lipsync",
    "real_assets", "real_walk", "youth_mocap", "i02_props", "city_crowd", "city_surface",
    "portico_walk", "native_core", "engine_full", "motion_quality",
}


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def file_digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_json(data: bytes) -> dict:
    def pairs(items):
        result = {}
        for key, value in items:
            if key in result:
                raise ValueError("Duplicate JSON key: " + key)
            result[key] = value
        return result

    def invalid(value):
        raise ValueError("Nonfinite JSON value: " + value)

    result = json.loads(data, object_pairs_hook=pairs, parse_constant=invalid)
    if not isinstance(result, dict):
        raise ValueError("Expected a JSON object")
    return result


def write_json(path: Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = json.dumps(value, indent=2, ensure_ascii=False, allow_nan=False) + "\n"
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent, delete=False) as stream:
        temporary = Path(stream.name)
        stream.write(data)
    try:
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def regular(root: Path, relative: str) -> Path:
    name = PurePosixPath(relative)
    if not name.parts or name.is_absolute() or ".." in name.parts or "\\" in relative or ":" in relative:
        raise ValueError("Unsafe relative path")
    target = root.joinpath(*name.parts)
    if target.is_symlink() or not target.is_file() or not target.resolve().is_relative_to(root.resolve()):
        raise ValueError("Missing or unsafe input: " + relative)
    return target


def source_module(root: Path):
    path = regular(root, "tools/integration/stage_nullstand_build_inputs.py")
    spec = importlib.util.spec_from_file_location("gitlab_existing_nullstand_inputs", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def workflow(root: Path) -> dict:
    data = regular(root, WORKFLOW).read_bytes()
    if digest(data) != WORKFLOW_SHA256:
        raise ValueError("The complete source workflow changed; review it and deliberately update the pin")
    value = yaml.safe_load(data)
    if set(value.get("jobs", {})) != set(JOBS.values()):
        raise ValueError("Unexpected workflow jobs")
    for job in value["jobs"].values():
        for step in job["steps"]:
            action = step.get("uses")
            if action and action not in (CHECKOUT, DOWNLOAD, UPLOAD):
                raise ValueError("Unimplemented workflow action: " + action)
            if not action and (not isinstance(step.get("run"), str) or step.get("shell", "bash") != "bash"):
                raise ValueError("Unimplemented workflow shell step")
            if "${{" in step.get("run", ""):
                raise ValueError("Shell expressions need explicit reviewed translation")
            if step.get("if") not in (None, "success()", "always()"):
                raise ValueError("Unimplemented workflow condition")
    return value


def source_receipt(root: Path, *, require_ci: bool = True) -> dict:
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip()
    if not SHA1.fullmatch(revision):
        raise ValueError("Cannot establish checkout revision")
    if require_ci:
        if (os.environ.get("GITLAB_CI") != "true" or os.environ.get("CI_PROJECT_ID") != PROJECT_ID
                or os.environ.get("CI_COMMIT_SHA") != revision
                or os.environ.get("CI_API_V4_URL") != "https://gitlab.com/api/v4"):
            raise ValueError("This build must use the actual matching IMPERATHEN GitLab checkout")
    subprocess.run(["git", "diff", "--quiet", "HEAD", "--", "."], cwd=root, check=True)
    workflow(root)
    lock_path = root / LOCK
    return {"source_commit": revision, "historical_input_source_commit": SOURCE_SHA,
            "workflow": WORKFLOW, "workflow_sha256": WORKFLOW_SHA256,
            "input_lock_sha256": file_digest(regular(root, LOCK)) if lock_path.exists() else None,
            "pipeline_id": os.environ.get("CI_PIPELINE_ID"), "job_id": os.environ.get("CI_JOB_ID"),
            "release_approved": False}


class SecureRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, newurl):
        parsed = urllib.parse.urlsplit(newurl)
        if parsed.scheme != "https" or parsed.username or parsed.password:
            raise ValueError("Insecure input redirect")
        redirected = super().redirect_request(request, fp, code, message, headers, newurl)
        if redirected is not None:
            redirected.remove_header("Authorization")
            redirected.remove_header("Job-token")
            redirected.remove_header("Private-token")
        return redirected


def fetch_exact(url: str, size: int, checksum: str) -> bytes:
    if type(size) is not int or not 0 < size <= 200_000_000 or not SHA256.fullmatch(checksum):
        raise ValueError("Invalid bounded input pin")
    opener = urllib.request.build_opener(SecureRedirect())
    last = None
    for attempt in range(3):
        try:
            with opener.open(urllib.request.Request(url, headers={"User-Agent": "IMPERATHEN-GitLab-inputs/1"}), timeout=60) as response:
                data = response.read(size + 1)
            if len(data) != size or digest(data) != checksum:
                raise ValueError("Input differs from its pinned byte count or SHA256")
            return data
        except (OSError, TimeoutError) as error:
            last = error
            if attempt < 2:
                time.sleep(attempt + 1)
    raise ValueError("Pinned input download failed") from last


def validate_registry_url(url: str) -> None:
    parsed = urllib.parse.urlsplit(url)
    prefix = "/api/v4/projects/" + PROJECT_ID + "/packages/generic/"
    if (parsed.scheme != "https" or parsed.netloc != "gitlab.com" or parsed.query or parsed.fragment
            or not parsed.path.startswith(prefix) or "%" in parsed.path or "\\" in parsed.path
            or ".." in PurePosixPath(parsed.path).parts
            or not re.fullmatch(r"[A-Za-z0-9_./+-]+", parsed.path)):
        raise ValueError("Input URL must identify a pinned package in the actual GitLab project")
    parts = parsed.path[len(prefix):].split("/")
    if len(parts) != 3 or any(part in ("", ".", "..", "latest") for part in parts):
        raise ValueError("Input URL must have package, immutable version and filename")


class SnapshotAPI:
    """Read exact archived responses; never fabricate live GitHub metadata."""

    def __init__(self, lock: Path, cache: Path):
        self.lock_sha256 = file_digest(lock)
        self.manifest = read_json(lock.read_bytes())
        if (self.manifest.get("schema_version") != 1 or self.manifest.get("repository") != REPOSITORY
                or self.manifest.get("source_sha") != SOURCE_SHA):
            raise ValueError("GitLab input lock does not describe the reviewed Nullstand source")
        captured = datetime.fromisoformat(str(self.manifest.get("captured_at", "")).replace("Z", "+00:00"))
        if captured.tzinfo is None or captured > datetime.now(timezone.utc):
            raise ValueError("Metadata capture time must be an actual past UTC observation")
        responses = self.manifest.get("responses")
        if not isinstance(responses, dict) or not responses:
            raise ValueError("No verified package inputs are pinned")
        for endpoint, pin in responses.items():
            if not ENDPOINT.fullmatch(endpoint) or not isinstance(pin, dict):
                raise ValueError("Unrecognized archived API response")
            if "/runs/" in endpoint and int(endpoint.split("/")[3]) not in RUNS:
                raise ValueError("Unreviewed source run")
            validate_registry_url(pin.get("url", ""))
            size, checksum = pin.get("bytes"), pin.get("sha256", "")
            if type(size) is not int or not 0 < size <= 200_000_000 or not SHA256.fullmatch(checksum):
                raise ValueError("Each package requires exact byte count and SHA256")
        self.responses = responses
        self.cache = cache
        self.cache.mkdir(parents=True, exist_ok=True)
        self.used = {}

    def fetch(self, suffix: str, limit: int) -> bytes:
        if suffix not in self.responses:
            raise ValueError("Missing pinned historical input: " + suffix)
        pin = self.responses[suffix]
        if pin["bytes"] > limit:
            raise ValueError("Archived input exceeds the original validator's byte limit")
        local = self.cache / pin["sha256"]
        if local.exists():
            data = local.read_bytes()
            if len(data) != pin["bytes"] or digest(data) != pin["sha256"]:
                raise ValueError("Cached input does not match its pin")
        else:
            data = fetch_exact(pin["url"], pin["bytes"], pin["sha256"])
            with local.open("xb") as stream:
                stream.write(data)
        self.used[suffix] = dict(pin)
        return data

    def json(self, suffix: str) -> dict:
        return read_json(self.fetch(suffix, 5_000_000))

    def receipt(self) -> dict:
        return {"verification_mode": "sha256_pinned_historical_github_metadata",
                "metadata_captured_at": self.manifest["captured_at"],
                "input_lock_sha256": self.lock_sha256, "responses": self.used,
                "is_current_runtime_approval": False, "release_approved": False}


def stage_workplaces(root: Path, module) -> dict:
    payload = module.fabrica_payload(root)
    for name, (checksum, size) in module.WORKPLACE_FILES.items():
        relative = "prototype/assets/architecture/workplaces/" + name
        if not (root / relative).exists() and relative not in payload:
            url = "https://raw.githubusercontent.com/" + REPOSITORY + "/" + WORKPLACE_SOURCE + "/" + relative
            payload[name] = fetch_exact(url, size, checksum)
    result = module.stage_workplace_files(root, payload)
    return {"taberna_public_payload_source_commit": WORKPLACE_SOURCE,
            "fabrica_origin": "committed_r4_production_parts",
            "origin": "exact_public_payload_or_verified_checkout", **result}


def download_artifacts(root: Path, module, api: SnapshotAPI, arguments: dict) -> dict:
    run_id = int(arguments["run-id"])
    if run_id not in RUNS:
        raise ValueError("Unreviewed artifact run")
    run = api.json(f"/actions/runs/{run_id}")
    if (run.get("id") != run_id or run.get("status") != "completed"
            or run.get("head_repository", {}).get("full_name") != REPOSITORY
            or not SHA1.fullmatch(str(run.get("head_sha", "")))
            or not run.get("head_branch") or not str(run.get("path", "")).startswith(".github/workflows/")):
        raise ValueError("Historical run identity is incomplete or mismatched")
    listing = api.json(f"/actions/runs/{run_id}/artifacts?per_page=100")
    items = listing.get("artifacts")
    if not isinstance(items, list) or listing.get("total_count") != len(items) or len(items) > 100:
        raise ValueError("A complete original artifact listing is required")
    pattern = arguments["pattern"]
    selected = [item for item in items if fnmatch.fnmatchcase(str(item.get("name", "")), pattern)]
    if not selected or len({item.get("name") for item in selected}) != len(selected):
        raise ValueError("Required historical artifacts are missing or ambiguous")
    destination = PurePosixPath(arguments["path"])
    if destination.is_absolute() or ".." in destination.parts or destination.parts[0] != "artifacts":
        raise ValueError("Unsafe artifact destination")
    records = []
    for item in selected:
        name = item["name"]
        identity = item.get("workflow_run", {})
        checksum = str(item.get("digest", ""))
        size, artifact_id = item.get("size_in_bytes"), item.get("id")
        if (not re.fullmatch(r"[A-Za-z0-9_.-]+", name) or type(artifact_id) is not int or artifact_id <= 0
                or item.get("expired") is not False or type(size) is not int or not 0 < size <= 100_000_000
                or not checksum.startswith("sha256:") or not SHA256.fullmatch(checksum[7:])
                or identity.get("id") != run_id or identity.get("head_sha") != run["head_sha"]
                or identity.get("head_branch") != run["head_branch"]):
            raise ValueError("Historical artifact identity or digest differs")
        data = api.fetch(f"/actions/artifacts/{artifact_id}/zip", size)
        if len(data) != size or digest(data) != checksum[7:]:
            raise ValueError("Archive bytes differ from the original GitHub artifact digest")
        files = module.archive_files(data, max_files=4096, max_bytes=300_000_000)
        target = root / destination / name
        if target.exists() or target.is_symlink():
            raise ValueError("Refuse to merge into an existing artifact directory")
        target.parent.mkdir(parents=True, exist_ok=True)
        if not target.parent.resolve().is_relative_to(root.resolve()):
            raise ValueError("Artifact destination escaped the checkout")
        with tempfile.TemporaryDirectory(prefix=".gitlab-artifact-", dir=target.parent) as temporary:
            stage = Path(temporary) / "contents"
            stage.mkdir()
            for relative, content in files.items():
                output = stage / relative
                output.parent.mkdir(parents=True, exist_ok=True)
                output.write_bytes(content)
            stage.rename(target)
        records.append({"id": artifact_id, "name": name, "bytes": size, "sha256": checksum[7:]})
    return {"run_id": run_id, "head_sha": run["head_sha"], "historical_run_conclusion": run.get("conclusion"),
            "artifacts": records, "release_approved": False}


def import_environment(path: Path, environment: dict) -> None:
    if not path.exists():
        return
    for line in path.read_text().splitlines():
        if not line:
            continue
        key, separator, value = line.partition("=")
        if not separator or key not in ENV_KEYS or "\x00" in value:
            raise ValueError("Unexpected workflow environment export")
        environment[key] = value
    path.write_text("")


def execute_shell(script: str, root: Path, environment: dict, log: Path, deadline: float) -> int:
    """Run an unmodified block; the parent never receives a shell-expanded secret."""
    log.parent.mkdir(parents=True, exist_ok=True)
    process = subprocess.Popen(["bash", "--noprofile", "--norc", "-eo", "pipefail", "-c", script],
                               cwd=root, env=environment, stdout=subprocess.PIPE,
                               stderr=subprocess.STDOUT, start_new_session=True)
    try:
        # File output avoids an unread pipe deadlock on verbose engine runs.
        # The polling thread below drains output continuously, including on timeout.
        import threading
        secrets = [environment.get("UPDATE_" + key, "") for key in ("KEYSTORE_B64", "KEY_PASSWORD")]
        secrets = [value.encode() for value in secrets if value]

        def drain():
            with log.open("wb") as output:
                for line in iter(process.stdout.readline, b""):
                    for secret in secrets:
                        line = line.replace(secret, b"[MASKED]")
                    output.write(line)
                    output.flush()
                    sys.stdout.buffer.write(line)
                    sys.stdout.buffer.flush()

        thread = threading.Thread(target=drain, daemon=True)
        thread.start()
        remaining = max(0.01, deadline - time.monotonic())
        try:
            result = process.wait(timeout=remaining)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGTERM)
            try:
                process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait()
            result = 124
        thread.join(timeout=15)
        if thread.is_alive():
            raise ValueError("Workflow log drain failed to finish")
        return result
    finally:
        process.stdout.close()


def check_release_gate_receipt(root: Path) -> None:
    rows = regular(root, "artifacts/release-gates.tsv").read_text().splitlines()
    if not rows or rows[0] != "gate\texit_code":
        raise ValueError("Missing original release gate table")
    results = [row.split("\t") for row in rows[1:]]
    if (any(len(row) != 2 or row[1] != "0" for row in results)
            or len(results) != len(RELEASE_GATES) or {row[0] for row in results} != RELEASE_GATES):
        raise ValueError("Every original independent gate must have completed successfully")


def preserve_candidate(root: Path, receipt: dict) -> dict:
    check_release_gate_receipt(root)
    apks = list((root / "artifacts/mobile").glob("IMPERATHEN-*.apk"))
    if len(apks) != 1 or apks[0].is_symlink() or not apks[0].is_file():
        raise ValueError("Expected exactly one validated current APK")
    status = read_json(regular(root, "artifacts/mobile/DELIVERY_STATUS.json").read_bytes())
    if status.get("apk") != apks[0].name:
        raise ValueError("APK delivery status does not describe the candidate")
    if status.get("package") == "at.heinz.imperathen.qa":
        if status.get("signing_mode") != "isolated_ephemeral_QA_not_update_compatible":
            raise ValueError("Unexpected QA signing declaration")
    elif (status.get("package") != "at.heinz.imperathen"
          or status.get("signing_mode") != "original_certificate_pin_present"):
        raise ValueError("Unexpected package or signer mode")
    target = root / "artifacts/gitlab/candidate"
    if target.exists() or target.is_symlink():
        raise ValueError("Refuse to reuse an earlier candidate directory")
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".candidate-", dir=target.parent) as temporary:
        stage = Path(temporary) / "complete"
        stage.mkdir()
        destination = stage / apks[0].name
        # Same filesystem: preserve one complete APK without a second large copy.
        os.link(apks[0], destination)
        result = {**receipt, "apk": destination.name, "apk_bytes": destination.stat().st_size,
                  "apk_sha256": file_digest(destination), "package": status["package"],
                  "signing_mode": status["signing_mode"], "technical_build_gates_passed": True,
                  "independent_visual_job_required": True, "android_device_execution": "not_run",
                  "physical_fold7_20min_qa": "not_run", "release_approved": False}
        write_json(stage / "CANDIDATE_STATUS.json", result)
        stage.rename(target)
    return result


def run_job(root: Path, kind: str) -> int:
    job = workflow(root)["jobs"][JOBS[kind]]
    report_path = root / "artifacts/gitlab" / (kind + "-result.json")
    receipt = source_receipt(root)
    result = {**receipt, "job": JOBS[kind], "passed": False, "steps": []}
    module = source_module(root)
    cache = None
    api = None
    with tempfile.TemporaryDirectory(prefix="imperathen-gitlab-") as temporary:
        temporary = Path(temporary)
        if temporary.resolve().is_relative_to(root):
            raise ValueError("Private signing and tool cache must stay outside the repository")
        cache = temporary / "inputs"
        env_file = temporary / "workflow.env"
        env_file.touch(mode=0o600)
        environment = dict(os.environ)
        environment.update({"GITHUB_WORKSPACE": str(root), "GITHUB_SHA": receipt["source_commit"],
                            "RUNNER_TEMP": str(temporary), "GITHUB_ENV": str(env_file),
                            "PYTHONDONTWRITEBYTECODE": "1"})
        # GitHub expressions only map to the matching optional GitLab variables.
        for key, value in job.get("env", {}).items():
            if key.startswith("UPDATE_"):
                environment[key] = os.environ.get("IMPERATHEN_" + key, "")
            elif "${{" not in str(value):
                environment[key] = str(value)
            else:
                raise ValueError("Unimplemented job environment expression")
        partial = [bool(environment.get("UPDATE_" + key)) for key in SIGNING]
        if any(partial) and not all(partial):
            raise ValueError("All four original signing inputs or none are required")
        # No inherited GitHub or alternate signer value can silently change semantics.
        environment.pop("GH_TOKEN", None)
        for key in ENV_KEYS:
            environment.pop(key, None)
        deadline = time.monotonic() + int(job["timeout-minutes"]) * 60
        failed = False
        try:
            for index, step in enumerate(job["steps"]):
                name = step.get("name", step.get("uses"))
                entry = {"index": index, "name": name, "status": "skipped"}
                result["steps"].append(entry)
                action = step.get("uses")
                if action == UPLOAD:
                    entry["status"] = "delegated_to_gitlab_artifacts"
                    continue
                if failed:
                    continue
                print(f"GITLAB_NULLSTAND_STEP {kind} {index}: {name}", flush=True)
                started = time.monotonic()
                try:
                    if time.monotonic() >= deadline:
                        raise ValueError("Original workflow job timeout reached")
                    if action == CHECKOUT:
                        entry["status"] = "actual_gitlab_checkout_verified"
                        continue
                    if step.get("env") and name not in (WORKPLACE_STEP, REVIEWED_VOICE_STEP):
                        raise ValueError("Unimplemented step environment")
                    if name == WORKPLACE_STEP:
                        report = "artifacts/" + ("city" if kind == "build" else "visual") + "/workplaces/input-receipt.json"
                        write_json(root / report, stage_workplaces(root, module))
                        returncode = 0
                    elif name == REVIEWED_VOICE_STEP:
                        if api is None:
                            api = SnapshotAPI(regular(root, LOCK), cache)
                        voices = module.stage_voices(root, api, module.VOICE_RUN, temporary / "nullstand-reviewed-voices",
                                                     godot=environment.get("GODOT_BIN"),
                                                     evidence=root / "artifacts/voice/recovered-current")
                        voices["metadata_provenance"] = api.receipt()
                        write_json(root / "artifacts/voice/recovered-runtime-proof.json", voices)
                        returncode = 0
                    elif action == DOWNLOAD:
                        if api is None:
                            api = SnapshotAPI(regular(root, LOCK), cache)
                        record = download_artifacts(root, module, api, step["with"])
                        write_json(root / "artifacts/gitlab/inputs" / (str(step["with"]["run-id"]) + ".json"), record)
                        returncode = 0
                    elif action:
                        raise ValueError("Unimplemented action")
                    else:
                        returncode = execute_shell(step["run"], root, environment,
                                                   root / "artifacts/gitlab/logs" / f"{kind}-{index:02d}.log", deadline)
                        import_environment(env_file, environment)
                    entry["exit_code"] = returncode
                    if returncode:
                        raise ValueError("Original workflow step exited " + str(returncode))
                    entry["status"] = "passed"
                except Exception as error:
                    entry["status"] = "optional_input_unavailable" if step.get("continue-on-error") is True else "failed"
                    entry["error"] = str(error)
                    print(f"GITLAB_NULLSTAND_STEP_FAILURE {kind} {index}: {type(error).__name__}: {error}", flush=True)
                    if step.get("continue-on-error") is not True:
                        failed = True
                finally:
                    entry["elapsed_seconds"] = round(time.monotonic() - started, 3)
                    if api is not None:
                        write_json(root / "artifacts/gitlab/inputs/provenance.json", api.receipt())
                    write_json(report_path, result)
            if not failed and kind == "build":
                result["candidate"] = preserve_candidate(root, receipt)
            result["passed"] = not failed
        except Exception as error:
            result["error"] = f"{type(error).__name__}: {error}"
            failed = True
        finally:
            result["passed"] = not failed
            result["release_approved"] = False
            write_json(report_path, result)
    print("GITLAB_NULLSTAND_" + ("TECHNICAL_JOB_PASS" if not failed else "BLOCKED") + " " + kind)
    return 1 if failed else 0


def summarize(root: Path) -> int:
    revision = os.environ.get("CI_COMMIT_SHA", "")
    outcomes = {}
    for kind in JOBS:
        path = root / "artifacts/gitlab" / (kind + "-result.json")
        if path.is_file():
            value = read_json(path.read_bytes())
            outcomes[kind] = value
        else:
            outcomes[kind] = {"passed": False, "error": "No completed job receipt (failure, timeout or skipped job)"}
    passed = bool(SHA1.fullmatch(revision)) and all(
        result.get("passed") is True and result.get("source_commit") == revision
        and result.get("workflow_sha256") == WORKFLOW_SHA256 for result in outcomes.values())
    candidate = outcomes["build"].get("candidate", {})
    if passed:
        try:
            apk = regular(root, "artifacts/gitlab/candidate/" + str(candidate.get("apk", "")))
            if (apk.stat().st_size != candidate.get("apk_bytes") or file_digest(apk) != candidate.get("apk_sha256")
                    or candidate.get("source_commit") != revision
                    or candidate.get("technical_build_gates_passed") is not True):
                raise ValueError("Candidate bytes or source differ from the completed build receipt")
        except (ValueError, OSError) as error:
            passed = False
            outcomes["candidate_verification"] = {"passed": False, "error": str(error)}
    result = {"source_commit": revision, "technical_jobs_passed": passed,
              "jobs": outcomes, "release_approved": False,
              "pending_acceptance": ["actual Android installation/execution", "physical Fold7 20-minute acceptance"],
              "historical_voice_inputs_are_not_current_test_results": True}
    write_json(root / "artifacts/gitlab/PIPELINE_STATUS.json", result)
    print(json.dumps({key: value for key, value in result.items() if key != "jobs"}, indent=2))
    return 0 if passed else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("command", choices=("contract", "build", "visual", "report"))
    args = parser.parse_args()
    root = args.root.resolve()
    if args.command == "report":
        return summarize(root)
    if args.command == "contract":
        receipt = source_receipt(root)
        receipt["integration"] = source_module(root).preflight(root)
        SnapshotAPI(regular(root, LOCK), Path(tempfile.gettempdir()) / "imperathen-gitlab-contract-cache")
        reviews = read_json(regular(root, "quality/motion_reviews.json").read_bytes())
        receipt["motion_review_count"] = len(reviews.get("reviews", []))
        receipt["motion_release_approval"] = "not_evaluated; original current-source gate runs in build job"
        write_json(root / "artifacts/gitlab/source-contract.json", receipt)
        print("GITLAB_SOURCE_CONTRACT_PASS (not a runtime or release approval)")
        return 0
    return run_job(root, args.command)


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        print(f"GITLAB_NULLSTAND_BLOCKED {type(error).__name__}: {error}", file=sys.stderr)
        raise SystemExit(1)
