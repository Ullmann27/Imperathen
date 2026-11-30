#!/usr/bin/env python3
"""Publish pinned original voice inputs with complete package readback."""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import urllib.error
import urllib.parse
import urllib.request

PROJECT_ID = "89577832"
API_ROOT = "https://gitlab.com/api/v4"
ROOT = Path(__file__).resolve().parent
MANIFEST = ROOT / "voice_inputs/input-files.json"


class BoundRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if urllib.parse.urlsplit(newurl).scheme != "https":
            raise ValueError("Insecure registry redirect")
        redirected = super().redirect_request(req, fp, code, msg, headers, newurl)
        if redirected is not None and urllib.parse.urlsplit(req.full_url).netloc != urllib.parse.urlsplit(newurl).netloc:
            redirected.remove_header("Job-token")
        return redirected


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def checked_inputs(manifest: dict) -> list[tuple[dict, bytes]]:
    if manifest.get("schema_version") != 1 or manifest.get("repository") != "Ullmann27/Imperathen":
        raise ValueError("Unexpected source manifest")
    if not re.fullmatch(r"[0-9a-f]{40}", manifest.get("source_sha", "")):
        raise ValueError("Missing immutable source revision")
    entries = manifest.get("files", [])
    if len(entries) != 42:
        raise ValueError("Incomplete original input inventory")
    seen_requests: set[str] = set()
    seen_names: set[str] = set()
    result = []
    for item in entries:
        relative = PurePosixPath(item["file"])
        if relative.is_absolute() or ".." in relative.parts or "\\" in str(relative) or relative.parts[0] != "voice_inputs":
            raise ValueError("Unsafe input path")
        path = ROOT.joinpath(*relative.parts)
        if path.is_symlink() or not path.is_file() or not path.resolve().is_relative_to(ROOT):
            raise ValueError("Input must be a regular source file")
        request = item["request"]
        if not re.fullmatch(r"/actions/(?:artifacts/[0-9]+/zip|runs/[0-9]+(?:/artifacts\?per_page=100)?)", request):
            raise ValueError("Unexpected GitHub provenance request")
        if request in seen_requests or relative.name in seen_names:
            raise ValueError("Ambiguous provenance inventory")
        seen_requests.add(request)
        seen_names.add(relative.name)
        data = path.read_bytes()
        if len(data) != item["bytes"] or digest(data) != item["sha256"]:
            raise ValueError("Original input differs from its pin: " + str(relative))
        result.append((item, data))
    return result


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    manifest = json.loads(MANIFEST.read_text())
    inputs = checked_inputs(manifest)
    if args.verify_only:
        print("VOICE_INPUT_SOURCE_PASS", len(inputs), sum(len(data) for _, data in inputs))
        return
    if os.environ.get("CI_PROJECT_ID") != PROJECT_ID or os.environ.get("CI_API_V4_URL") != API_ROOT:
        raise SystemExit("Publication is restricted to the authorized project")
    token = os.environ.get("CI_JOB_TOKEN", "")
    if not token:
        raise SystemExit("Missing project job credential")
    opener = urllib.request.build_opener(BoundRedirect())
    base = f"{API_ROOT}/projects/{PROJECT_ID}/packages/generic/{manifest['package']}/{manifest['version']}/"
    lock = {"schema_version": 1, "repository": manifest["repository"],
            "source_sha": manifest["source_sha"], "captured_at": manifest["captured_at"],
            "provenance_mode": "pinned_original_github_api_snapshot", "responses": {}}
    results = []
    for item, data in inputs:
        name = PurePosixPath(item["file"]).name
        url = base + urllib.parse.quote(name, safe="")
        headers = {"JOB-TOKEN": token}
        try:
            with opener.open(urllib.request.Request(url, headers=headers), timeout=90) as response:
                existing = response.read(len(data) + 1)
        except urllib.error.HTTPError as exc:
            if exc.code != 404:
                raise RuntimeError(f"Registry read rejected with status {exc.code}") from None
            existing = None
        if existing is not None:
            if existing != data:
                raise ValueError("Refusing to overwrite a different existing package file: " + name)
        else:
            request = urllib.request.Request(url, data=data, method="PUT", headers={**headers, "Content-Type": "application/octet-stream"})
            with opener.open(request, timeout=90) as response:
                if response.status != 201:
                    raise ValueError("Unexpected registry upload status")
        with opener.open(urllib.request.Request(url, headers=headers), timeout=90) as response:
            restored = response.read(len(data) + 1)
        if len(restored) != item["bytes"] or digest(restored) != item["sha256"]:
            raise ValueError("Full registry readback differs: " + name)
        lock["responses"][item["request"]] = {"url": url, "bytes": len(restored), "sha256": digest(restored)}
        results.append({"file": name, "bytes": len(restored), "sha256": digest(restored), "readback": "PASS"})
        print("VOICE_INPUT_READBACK_PASS", name, len(restored), flush=True)
    output = ROOT / "artifacts/voice-input-publication"
    output.mkdir(parents=True, exist_ok=True)
    (output / "gitlab_inputs.lock.json").write_text(json.dumps(lock, indent=2) + "\n")
    report = {"status": "PASS", "project_id": int(PROJECT_ID), "source_commit": os.environ.get("CI_COMMIT_SHA"),
              "pipeline_id": os.environ.get("CI_PIPELINE_ID"), "job_id": os.environ.get("CI_JOB_ID"),
              "completed_at": dt.datetime.now(dt.timezone.utc).isoformat(), "files": results,
              "scope": "archive and original metadata transport; no new audio or APK acceptance"}
    (output / "readback-report.json").write_text(json.dumps(report, indent=2) + "\n")
    print("VOICE_INPUT_PUBLICATION_PASS", len(results), sum(row["bytes"] for row in results))


if __name__ == "__main__":
    main()
