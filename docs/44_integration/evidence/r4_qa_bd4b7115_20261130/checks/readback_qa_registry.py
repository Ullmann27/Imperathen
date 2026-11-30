#!/usr/bin/env python3
"""Read the completed, fixed R4 QA publication anonymously and verify every byte.

The APK is streamed through SHA256 and is never written to the nearly full
workspace. Small published receipts are retained for the final audit only.
This does not perform a native Android installation or independently decode
the APK signature; it binds the public bytes to the actual build receipts.
"""
from __future__ import annotations

import hashlib
import json
import re
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

SOURCE = "bd4b711560ca798d6163f2f30682d41ebef2606a"
TREE = "640953bca90846de5c4d1bcfa2d97030c7097c26"
CONTROLLER = "e9418cdba5cea41711785749e27629e9254bceb7"
JOB = "18490444491"
PIPELINE = "3132810692"
ROOT = ("https://gitlab.com/api/v4/projects/89577832/packages/generic/"
        "imperathen-qa-apk/" + SOURCE + "-" + JOB + "/")
OUT = Path(__file__).resolve().parent / ("public-qa-readback-" + JOB)
SMALL_LIMIT = 16 * 1024 * 1024
APK_LIMIT = 2 * 1024 * 1024 * 1024


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


class NoAutomaticRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, response, code, message, headers, new_url):
        return None


def checked_destination(url: str) -> None:
    parsed = urllib.parse.urlsplit(url)
    host = parsed.hostname or ""
    allowed = (host == "gitlab.com" or host.endswith(".gitlab.com")
               or host == "storage.googleapis.com" or host.endswith(".storage.googleapis.com")
               or host.endswith(".amazonaws.com"))
    require(parsed.scheme == "https" and parsed.port in (None, 443) and allowed
            and not parsed.username and not parsed.password and not parsed.fragment,
            "Package redirect left the reviewed HTTPS storage hosts")


def anonymous_open(url: str):
    opener = urllib.request.build_opener(NoAutomaticRedirect())
    current = url
    for _ in range(6):
        checked_destination(current)
        request = urllib.request.Request(current, headers={
            "User-Agent": "IMPERATHEN-Public-Byte-Readback/1", "Accept-Encoding": "identity"})
        try:
            return opener.open(request, timeout=60)
        except urllib.error.HTTPError as error:
            if error.code not in (301, 302, 303, 307, 308):
                raise
            try:
                location = error.headers.get("Location")
                require(isinstance(location, str) and bool(location), "Redirect lacks a destination")
                current = urllib.parse.urljoin(current, location)
                checked_destination(current)
            finally:
                error.close()
    raise ValueError("Package download exceeded the bounded redirect count")


def read_file(name: str, expected: dict | None = None, *, collect: bool = True) -> tuple[bytes, dict]:
    require(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,219}", name) is not None, "Unsafe registry filename")
    limit = SMALL_LIMIT if collect else APK_LIMIT
    if expected is not None:
        require(type(expected.get("bytes")) is int and 0 < expected["bytes"] <= limit, "Invalid declared file size")
        require(re.fullmatch(r"[0-9a-f]{64}", expected.get("sha256", "")) is not None, "Invalid declared digest")
        limit = expected["bytes"]
    url = ROOT + urllib.parse.quote(name, safe="")
    started = time.monotonic()
    digest = hashlib.sha256()
    size = 0
    chunks = []
    next_progress = 128 * 1024 * 1024
    with anonymous_open(url) as response:
        require(response.status == 200, "Unexpected HTTP response")
        require(response.headers.get("Content-Encoding") in (None, "identity"), "Unexpected response byte encoding")
        length = response.headers.get("Content-Length")
        require(length is None or (length.isdigit() and int(length) <= limit), "Invalid response Content-Length")
        if expected is not None:
            require(length is None or int(length) == expected["bytes"], "Response length differs from declared bytes")
        while True:
            block = response.read(1024 * 1024)
            if not block:
                break
            size += len(block)
            require(size <= limit, "Response exceeds declared byte count")
            require(time.monotonic() - started < 1800, "Readback exceeded bounded wallclock")
            digest.update(block)
            if collect:
                chunks.append(block)
            if not collect and size >= next_progress:
                print(json.dumps({"phase": "apk_stream", "bytes_read": size, "expected_bytes": limit}), flush=True)
                next_progress += 128 * 1024 * 1024
    actual = {"filename": name, "bytes": size, "sha256": digest.hexdigest(),
              "download_url": url, "authentication": "none", "method": "complete HTTPS GET"}
    if expected is not None:
        require(size == expected["bytes"] and actual["sha256"] == expected["sha256"], "Public bytes differ from manifest")
    print(json.dumps({"phase": "file_verified", "filename": name, "bytes": size, "sha256": actual["sha256"]}), flush=True)
    return b"".join(chunks), actual


def main() -> None:
    started = datetime.now(timezone.utc).isoformat()
    OUT.mkdir(parents=True, exist_ok=True)
    raw, manifest_record = read_file("REGISTRY_MANIFEST.json")
    manifest = json.loads(raw)
    for key, expected in {"source_commit": SOURCE, "source_tree": TREE,
                          "ci_control_commit": CONTROLLER, "pipeline_id": PIPELINE,
                          "job_id": JOB, "package": "at.heinz.imperathen.qa",
                          "recipe": "playable-snapshot", "release_approved": False,
                          "same_commit_dual_platform_acceptance": False,
                          "complete_readback": True}.items():
        require(type(manifest.get(key)) is type(expected) and manifest[key] == expected, "Wrong manifest field: " + key)
    records = manifest.get("files")
    roles = {"apk", "build_report", "validation_report", "delivery_status", "signer_report", "checksums", "source_publication"}
    require(isinstance(records, list) and len(records) == len(roles), "Wrong registry file count")
    require({r.get("role") for r in records} == roles, "Missing or duplicate registry role")
    require(len({r.get("filename") for r in records}) == len(records), "Duplicate registry filename")
    require(manifest["apk"] == {key: next(r for r in records if r["role"] == "apk")[key]
                               for key in ("filename", "bytes", "sha256")}, "Manifest APK mismatch")
    (OUT / "REGISTRY_MANIFEST.json").write_bytes(raw)
    receipts = {}
    verified = [manifest_record]
    for record in sorted(records, key=lambda r: r["role"] == "apk"):
        content, actual = read_file(record["filename"], record, collect=record["role"] != "apk")
        verified.append({**actual, "role": record["role"]})
        if record["role"] != "apk":
            (OUT / record["filename"]).write_bytes(content)
            receipts[record["role"]] = content
    build = json.loads(receipts["build_report"])
    validation = json.loads(receipts["validation_report"])
    delivery = json.loads(receipts["delivery_status"])
    require(build.get("status") == "verified_test_snapshot_apk" and build.get("source_commit") == SOURCE, "Builder source/status mismatch")
    require(build.get("version_code") == 2026113004 and build.get("version_name") == "0.8.0-cloud-20261130.4", "Wrong actual version")
    require(build.get("package") == manifest["package"] and build.get("release_approved") is False, "Wrong build scope")
    require(build.get("apk_sha256") == manifest["apk"]["sha256"] and build.get("apk_size_bytes") == manifest["apk"]["bytes"], "Build APK differs")
    require(validation.get("passed") is True, "Actual package validator did not pass")
    require(validation.get("apk", {}).get("sha256") == manifest["apk"]["sha256"]
            and validation["apk"].get("size_bytes") == manifest["apk"]["bytes"], "Native validator APK binding differs")
    require(build.get("signing_identity", {}).get("status") == "verified"
            and build["signing_identity"].get("apk_sha256") == manifest["apk"]["sha256"], "Native signing receipt is not bound to this APK")
    require(delivery.get("source_commit") == SOURCE and isinstance(delivery.get("open_motion_and_coverage_failures"), list), "Missing current open findings")
    signers = sorted(value.lower() for _, value in re.findall(
        r"^Signer #([1-9][0-9]*) certificate SHA-256 digest:[ \t]*([0-9a-fA-F]{64})[ \t]*$",
        receipts["signer_report"].decode(), re.MULTILINE))
    require(signers and signers == sorted(manifest["signer_certificates_sha256"]), "Signer evidence mismatch")
    require(signers == sorted(build["signing_identity"]["signer_certificates_sha256"]), "Builder signer evidence mismatch")
    proof = {"schema": "imperathen.independent-public-qa-readback/v1", "started_utc": started,
             "completed_utc": datetime.now(timezone.utc).isoformat(), "source_commit": SOURCE, "source_tree": TREE,
             "ci_control_commit": CONTROLLER, "pipeline_id": PIPELINE, "job_id": JOB,
             "passed": True, "files": verified, "apk_written_to_local_disk": False,
             "all_requests_anonymous": True, "build_and_validation_receipts_passed": True,
             "signer_receipts_consistent": True, "physical_device_test": "not_run",
             "independent_native_signature_decode": "not_run; actual APK bytes match the native-verified job publication",
             "release_approved": False, "same_commit_dual_platform_acceptance": False,
             "open_motion_and_coverage_failure_count": len(delivery["open_motion_and_coverage_failures"])}
    (OUT / "PUBLIC_READBACK.json").write_text(json.dumps(proof, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"phase": "public_readback_complete", "source": SOURCE,
                      "apk": manifest["apk"], "open_findings": proof["open_motion_and_coverage_failure_count"]}), flush=True)


if __name__ == "__main__":
    main()
