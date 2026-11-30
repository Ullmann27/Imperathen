#!/usr/bin/env python3
"""Resume-safe retention of verified IMPERATHEN APK assets.

This is a post-publication adapter, not a game/release approval authority.
The caller must run the existing strict publisher and independent provenance
guard first. prepare_marker binds its actual reports; a boolean cannot approve
an APK. Only the APK asset of a confirmed, explicitly managed release may be
deleted. Releases, tags, reports, keys and unmarked history are never deleted.

GitHub Releases are the durable journal. Marker, confirmation and prune intent
are immutable named assets. Concurrent pruners may only delete a version with
at least five strictly newer, currently confirmed versions. No mutable local
index or invented CI identity is used. Temporary overflow is allowed; a failed
cleanup is an error, not a completed retention operation.

The HTTP API has no transaction spanning publication and deletion. These are
live snapshot guards, not a global server lock. Callers requiring a frozen
signing cohort across that last HTTP boundary must serialize all publishers.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import selectors
import stat
import subprocess
import sys
import tempfile
import time
from typing import Any, Iterable, Iterator, Mapping, Protocol
from urllib.parse import quote

REPOSITORY = "Ullmann27/Imperathen"
PACKAGE = "at.heinz.imperathen"
MARKER_NAME = "IMPERATHEN-APK-RETENTION-v1.json"
CONFIRMATION_NAME = "IMPERATHEN-APK-RETENTION-VERIFIED-v1.json"
PRUNE_NAME = "IMPERATHEN-APK-RETENTION-PRUNE-v1.json"
MANAGED_ASSET_NAMES = frozenset({MARKER_NAME, CONFIRMATION_NAME, PRUNE_NAME})
MARKER_SCHEMA = "imperathen.apk-retention-marker/v1"
CONFIRMATION_SCHEMA = "imperathen.apk-retention-confirmation/v1"
PRUNE_SCHEMA = "imperathen.apk-retention-prune/v1"
REPORT_SCHEMA = "imperathen.apk-retention-result/v1"
DEFAULT_POLICY = {
    "schema": "imperathen.apk-retention/v1",
    "repository": REPOSITORY,
    "package": PACKAGE,
    "keep_successful_versions": 5,
    "backend": "github_releases",
    "ordering": "published_at_then_release_id",
    "temporary_overflow_allowed": True,
    "legacy_policy": "inventory_only_not_auto_adopt",
}
REQUIRED_ROLES = frozenset({"build", "apk_validation", "engine", "runtime"})
MAX_RECORD_BYTES = 2 * 1024 * 1024
MAX_REPORT_BYTES = 32 * 1024 * 1024
PAGE_SIZE = 100


class RetentionError(RuntimeError):
    def __init__(self, message: str, *, report: dict | None = None):
        super().__init__(message)
        self.report = report


class TransportError(RetentionError):
    def __init__(self, message: str, *, status: int | None = None):
        super().__init__(message)
        self.status = status


class InventoryChanged(RetentionError):
    """A concurrent update requires a fresh complete inventory."""


def require(condition: bool, message: str) -> None:
    if not condition:
        raise RetentionError(message)


def positive_id(value: Any, label: str) -> int:
    require(type(value) is int and value > 0, "Invalid " + label)
    return value


def hex_value(value: Any, length: int, label: str) -> str:
    require(isinstance(value, str) and re.fullmatch(r"[0-9a-f]{" + str(length) + r"}", value) is not None,
            "Invalid " + label)
    return value


def safe_name(value: Any) -> str:
    require(isinstance(value, str) and re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,239}", value) is not None,
            "Unsafe asset/file name")
    require(value not in {".", ".."}, "Unsafe asset/file name")
    return value


def json_bytes(value: Mapping[str, Any]) -> bytes:
    return (json.dumps(value, sort_keys=True, ensure_ascii=True, indent=2, allow_nan=False) + "\n").encode("utf-8")


def json_object(data: bytes) -> dict:
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "Duplicate JSON field: " + key)
            result[key] = value
        return result

    def invalid(value):
        raise RetentionError("Invalid JSON number: " + value)

    try:
        value = json.loads(data.decode("utf-8"), object_pairs_hook=pairs, parse_constant=invalid)
    except (ValueError, UnicodeError) as exc:
        raise RetentionError("Invalid JSON evidence") from exc
    require(isinstance(value, dict), "Evidence must be a JSON object, not a boolean")
    return value


@contextmanager
def regular_file(path: Path):
    require(not path.is_symlink(), "Symlink is not a publication input: " + path.name)
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0) | getattr(os, "O_NONBLOCK", 0)
    try:
        fd = os.open(path, flags)
    except OSError as exc:
        raise RetentionError("Cannot read regular input: " + path.name) from exc
    try:
        require(stat.S_ISREG(os.fstat(fd).st_mode), "Input is not a regular file: " + path.name)
        with os.fdopen(fd, "rb") as handle:
            fd = -1
            yield handle
    finally:
        if fd >= 0:
            os.close(fd)


def file_digest(path: Path) -> tuple[int, str]:
    digest, size = hashlib.sha256(), 0
    with regular_file(path) as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            size += len(chunk)
            digest.update(chunk)
    return size, digest.hexdigest()


def read_file(path: Path, maximum: int) -> bytes:
    with regular_file(path) as handle:
        data = handle.read(maximum + 1)
    require(len(data) <= maximum, "Evidence exceeds bounded JSON size")
    return data


def policy_value(policy: Mapping[str, Any] | None) -> dict:
    result = dict(DEFAULT_POLICY if policy is None else policy)
    require(set(result) == set(DEFAULT_POLICY), "Unsupported retention policy fields")
    for key, expected in DEFAULT_POLICY.items():
        require(type(result[key]) is type(expected) and result[key] == expected,
                "Unsupported retention policy: " + key)
    return result


def _checks_pass(value: Any, key: str) -> bool:
    return isinstance(value, list) and bool(value) and all(
        isinstance(row, dict) and row.get(key) is True for row in value)


def _report_identity(reports: Mapping[str, dict], source: str, apk: dict, signer: str) -> dict:
    """Check identity/integrity of the caller's reports, not substitute its gates."""
    require(REQUIRED_ROLES <= reports.keys(), "Required publisher evidence is missing")
    build, validation, engine, runtime = (reports[key] for key in ("build", "apk_validation", "engine", "runtime"))
    for key, expected in {
        "source_commit": source, "apk": apk["name"], "apk_sha256": apk["sha256"],
        "apk_size_bytes": apk["bytes"], "package": PACKAGE, "abi": "arm64-v8a",
    }.items():
        require(build.get(key) == expected, "Build identity mismatch: " + key)
    require(build.get("status") in {"verified_debug_apk", "verified_release_apk"},
            "Unverified or QA package cannot enter managed history")
    require(build.get("release_approved") is not False
            and build.get("signing_mode") not in {"ephemeral", "ephemeral_qa", "qa_ephemeral"},
            "Explicitly unreleased/ephemeral QA package is not eligible")
    identity = build.get("signing_identity", {})
    require(isinstance(identity, dict) and identity.get("schema_version") == 1
            and identity.get("status") == "verified"
            and identity.get("apk_sha256") == apk["sha256"]
            and identity.get("signer_certificates_sha256") == [signer]
            and identity.get("expected_certificate_sha256") == signer
            and identity.get("comparison") == "matched_expected_certificate",
            "A measured and explicitly pinned signing identity is required")
    require(validation.get("passed") is True and validation.get("overall_status") == "pass",
            "APK validation did not pass")
    require(validation.get("apk", {}).get("sha256") == apk["sha256"]
            and validation.get("apk", {}).get("size_bytes") == apk["bytes"],
            "APK validation describes different bytes")
    manifest = validation.get("manifest", {})
    require(isinstance(manifest, dict) and manifest.get("package") == PACKAGE,
            "APK validation has a different package")
    version_code = str(manifest.get("version_code", ""))
    version_name = manifest.get("version_name")
    require(version_code.isdigit() and 0 < int(version_code) <= 2147483647
            and isinstance(version_name, str) and bool(version_name),
            "APK version identity is missing")
    checks = validation.get("checks")
    require(isinstance(checks, list) and bool(checks)
            and all(isinstance(row, dict) for row in checks), "APK checks are missing")
    indexed = {row.get("id"): row for row in checks}
    require(len(indexed) == len(checks) and None not in indexed,
            "APK check IDs are missing or duplicated")
    required = {"apk_file", "package_identity", "signature_verification", "apk_unchanged"}
    require(required <= indexed.keys()
            and all(indexed[key].get("status") == "pass" for key in required)
            and all(row.get("status") == "pass" for row in checks if row.get("required")),
            "Required APK evidence failed")
    require(engine.get("source_commit") == source and engine.get("passed") is True
            and _checks_pass(engine.get("checks"), "passed"), "Engine evidence is missing or failed")
    require(runtime.get("source_commit") == source and runtime.get("test_harness_commit") == source
            and runtime.get("status") == "passed" and runtime.get("errors") == []
            and _checks_pass(runtime.get("checks"), "passed")
            and runtime.get("arm64_package", {}).get("sha256") == apk["sha256"]
            and runtime.get("arm64_package", {}).get("name") == apk["name"],
            "Runtime evidence is missing or describes a different APK")
    return {"version_code": version_code, "version_name": version_name}


def _validate_marker(marker: dict) -> None:
    require(set(marker) == {"schema", "repository", "package", "source_commit", "source_tree",
                            "apk", "signing", "approval_files", "state"}, "Malformed retention marker")
    require(marker["schema"] == MARKER_SCHEMA and marker["repository"] == REPOSITORY
            and marker["package"] == PACKAGE and marker["state"] == "prepared_requires_download",
            "Foreign or unsupported retention marker")
    hex_value(marker["source_commit"], 40, "source commit")
    hex_value(marker["source_tree"], 40, "source tree")
    apk = marker["apk"]
    require(isinstance(apk, dict) and set(apk) == {"name", "sha256", "bytes", "abi", "version_code", "version_name"},
            "Malformed APK binding")
    safe_name(apk["name"])
    require(apk["name"].endswith(".apk") and apk["abi"] == "arm64-v8a", "Wrong managed APK kind")
    positive_id(apk["bytes"], "APK byte count")
    hex_value(apk["sha256"], 64, "APK hash")
    require(isinstance(apk["version_code"], str) and apk["version_code"].isdigit()
            and 0 < int(apk["version_code"]) <= 2147483647
            and isinstance(apk["version_name"], str) and bool(apk["version_name"]), "Invalid APK version")
    signing = marker["signing"]
    require(isinstance(signing, dict) and set(signing) == {"certificate_sha256", "update_compatibility_claimed"}
            and signing["update_compatibility_claimed"] is False, "Marker cannot grant update compatibility")
    hex_value(signing["certificate_sha256"], 64, "certificate pin")
    approvals = marker["approval_files"]
    require(isinstance(approvals, dict) and REQUIRED_ROLES <= approvals.keys(), "Approval reports are missing")
    names = set()
    for role, descriptor in approvals.items():
        require(isinstance(role, str) and re.fullmatch(r"[a-z][a-z0-9_]{0,63}", role) is not None,
                "Invalid approval role")
        require(isinstance(descriptor, dict) and set(descriptor) == {"name", "bytes", "sha256"},
                "Malformed approval binding")
        name = safe_name(descriptor["name"])
        require(name.endswith(".json") and name not in MANAGED_ASSET_NAMES and name not in names,
                "Approval files must be distinct ordinary JSON reports")
        names.add(name)
        require(type(descriptor["bytes"]) is int and 0 < descriptor["bytes"] <= MAX_REPORT_BYTES,
                "Invalid approval size")
        hex_value(descriptor["sha256"], 64, "approval hash")


def prepare_marker(public_dir: Path, *, source_commit: str, source_tree: str, apk_name: str,
                   expected_signer_sha256: str, approval_files: Mapping[str, str],
                   repository: str = REPOSITORY) -> Path:
    """Call after the existing strict release path, before its first upload.

    Required report roles: build, apk_validation, engine, runtime. Additional
    reports (for example dual_platform and motion_gate) are hash-bound unchanged.
    No CI provider/run ID is invented or required by this adapter.
    """
    require(repository == REPOSITORY, "Wrong project")
    hex_value(source_commit, 40, "source commit")
    hex_value(source_tree, 40, "source tree")
    hex_value(expected_signer_sha256, 64, "expected certificate")
    public_dir = Path(public_dir)
    require(public_dir.is_dir() and not public_dir.is_symlink(), "Invalid publication directory")
    safe_name(apk_name)
    apks = [path.name for path in public_dir.iterdir() if path.name.lower().endswith(".apk")]
    require(apks == [apk_name] or sorted(apks) == [apk_name], "Exactly one APK must be prepared")
    size, checksum = file_digest(public_dir / apk_name)
    require(size > 0, "Empty APK")
    require(isinstance(approval_files, Mapping) and REQUIRED_ROLES <= approval_files.keys(),
            "A boolean is not publication evidence")
    bindings, reports = {}, {}
    for role, name in approval_files.items():
        safe_name(name)
        data = read_file(public_dir / name, MAX_REPORT_BYTES)
        reports[role] = json_object(data)
        bindings[role] = {"name": name, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
    apk = {"name": apk_name, "bytes": size, "sha256": checksum, "abi": "arm64-v8a"}
    apk.update(_report_identity(reports, source_commit, apk, expected_signer_sha256))
    marker = {"schema": MARKER_SCHEMA, "repository": repository, "package": PACKAGE,
              "source_commit": source_commit, "source_tree": source_tree, "apk": apk,
              "signing": {"certificate_sha256": expected_signer_sha256, "update_compatibility_claimed": False},
              "approval_files": bindings, "state": "prepared_requires_download"}
    _validate_marker(marker)
    content, target = json_bytes(marker), public_dir / MARKER_NAME
    if target.exists() or target.is_symlink():
        require(read_file(target, MAX_RECORD_BYTES) == content, "Existing marker differs; never overwrite")
        return target
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(prefix=".apk-retention-", dir=public_dir, delete=False) as handle:
            temporary = Path(handle.name)
            handle.write(content)
            handle.flush()
            os.fsync(handle.fileno())
        try:
            os.link(temporary, target)
        except FileExistsError:
            require(read_file(target, MAX_RECORD_BYTES) == content, "Concurrent marker differs")
        directory = os.open(public_dir, os.O_RDONLY | getattr(os, "O_DIRECTORY", 0))
        try:
            os.fsync(directory)
        finally:
            os.close(directory)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)
    return target


class ReleaseTransport(Protocol):
    repository: str

    def list_releases(self, page: int, per_page: int) -> list[dict]: ...
    def get_release(self, release_id: int) -> dict: ...
    def list_assets(self, release_id: int, page: int, per_page: int) -> list[dict]: ...
    def get_asset(self, asset_id: int) -> dict: ...
    def iter_asset(self, asset_id: int) -> Iterable[bytes]: ...
    def upload_asset(self, release_id: int, name: str, content: bytes) -> dict: ...
    def delete_asset(self, asset_id: int) -> None: ...
    def resolve_tag(self, tag: str) -> dict: ...


class GhReleaseTransport:
    """GitHub CLI transport. Construction performs no network/authentication call."""

    def __init__(self, repository: str = REPOSITORY, *, executable: str = "gh", timeout: float = 300):
        require(repository == REPOSITORY, "Wrong project")
        require(timeout > 0, "Invalid transport timeout")
        self.repository, self.executable, self.timeout = repository, executable, timeout

    def _endpoint(self, suffix: str) -> str:
        return "repos/" + self.repository + "/" + suffix

    def _json(self, endpoint: str, *, method: str = "GET", content: bytes | None = None):
        args = [self.executable, "api", endpoint, "--method", method, "-H", "Accept: application/vnd.github+json"]
        if content is not None:
            args += ["-H", "Content-Type: application/json", "--input", "-"]
        try:
            result = subprocess.run(args, input=content, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                    timeout=self.timeout, check=False)
        except (OSError, subprocess.TimeoutExpired) as exc:
            raise TransportError("GitHub transport unavailable or timed out") from exc
        if result.returncode:
            match = re.search(rb"HTTP (\d{3})", result.stderr)
            raise TransportError("GitHub operation failed", status=int(match.group(1)) if match else None)
        if method == "DELETE":
            return None
        try:
            return json.loads(result.stdout)
        except ValueError as exc:
            raise TransportError("GitHub returned invalid JSON") from exc

    def list_releases(self, page: int, per_page: int) -> list[dict]:
        return self._json(self._endpoint(f"releases?per_page={per_page}&page={page}"))

    def get_release(self, release_id: int) -> dict:
        return self._json(self._endpoint(f"releases/{positive_id(release_id, 'release ID')}"))

    def list_assets(self, release_id: int, page: int, per_page: int) -> list[dict]:
        return self._json(self._endpoint(f"releases/{positive_id(release_id, 'release ID')}/assets?per_page={per_page}&page={page}"))

    def get_asset(self, asset_id: int) -> dict:
        return self._json(self._endpoint(f"releases/assets/{positive_id(asset_id, 'asset ID')}"))

    def iter_asset(self, asset_id: int) -> Iterator[bytes]:
        endpoint = self._endpoint(f"releases/assets/{positive_id(asset_id, 'asset ID')}")
        args = [self.executable, "api", endpoint, "--method", "GET", "-H", "Accept: application/octet-stream"]
        with tempfile.TemporaryFile() as errors:
            try:
                process = subprocess.Popen(args, stdout=subprocess.PIPE, stderr=errors)
            except OSError as exc:
                raise TransportError("GitHub download transport unavailable") from exc
            selector = selectors.DefaultSelector()
            try:
                assert process.stdout is not None
                selector.register(process.stdout, selectors.EVENT_READ)
                deadline = time.monotonic() + self.timeout
                while True:
                    remaining = deadline - time.monotonic()
                    if remaining <= 0:
                        raise TransportError("APK download timed out")
                    if not selector.select(min(remaining, 1.0)):
                        continue
                    chunk = os.read(process.stdout.fileno(), 1024 * 1024)
                    if not chunk:
                        break
                    yield chunk
                code = process.wait(timeout=max(0.01, deadline - time.monotonic()))
                if code:
                    errors.seek(0)
                    match = re.search(rb"HTTP (\d{3})", errors.read(65536))
                    raise TransportError("GitHub download failed", status=int(match.group(1)) if match else None)
            except subprocess.TimeoutExpired as exc:
                raise TransportError("GitHub download timed out") from exc
            finally:
                selector.close()
                if process.stdout is not None:
                    process.stdout.close()
                if process.poll() is None:
                    process.kill()
                process.wait()

    def upload_asset(self, release_id: int, name: str, content: bytes) -> dict:
        require(name in {CONFIRMATION_NAME, PRUNE_NAME}, "Transport may upload only retention control records")
        require(len(content) <= MAX_RECORD_BYTES, "Control record too large")
        endpoint = (f"https://uploads.github.com/repos/{self.repository}/releases/"
                    f"{positive_id(release_id, 'release ID')}/assets?name={quote(name, safe='')}")
        return self._json(endpoint, method="POST", content=content)

    def delete_asset(self, asset_id: int) -> None:
        self._json(self._endpoint(f"releases/assets/{positive_id(asset_id, 'asset ID')}"), method="DELETE")

    def resolve_tag(self, tag: str) -> dict:
        require(isinstance(tag, str) and bool(tag), "Missing tag")
        obj = self._json(self._endpoint("git/ref/tags/" + quote(tag, safe="")))["object"]
        seen = set()
        for _ in range(16):
            sha = hex_value(obj.get("sha"), 40, "tag object")
            require(sha not in seen, "Tag cycle")
            seen.add(sha)
            if obj.get("type") == "commit":
                commit = self._json(self._endpoint("git/commits/" + sha))
                return {"commit": sha, "tree": commit["tree"]["sha"]}
            require(obj.get("type") == "tag", "Tag does not resolve to a commit")
            obj = self._json(self._endpoint("git/tags/" + sha))["object"]
        raise RetentionError("Tag chain exceeds bound")


def _pages(fetch) -> list[dict]:
    items, seen = [], set()
    for page in range(1, 10001):
        rows = fetch(page, PAGE_SIZE)
        require(isinstance(rows, list) and len(rows) <= PAGE_SIZE, "Invalid paginated response")
        for row in rows:
            require(isinstance(row, dict), "Invalid inventory item")
            ident = positive_id(row.get("id"), "inventory ID")
            if ident in seen:
                raise InventoryChanged("Inventory changed while paging")
            seen.add(ident)
            items.append(row)
        if len(rows) < PAGE_SIZE:
            return items
    raise RetentionError("Pagination did not finish; partial inventories cannot delete")


def _assets(transport: ReleaseTransport, release_id: int) -> dict[str, dict]:
    rows = _pages(lambda page, size: transport.list_assets(release_id, page, size))
    result = {}
    for row in rows:
        name = row.get("name")
        require(isinstance(name, str) and name not in result, "Duplicate or invalid asset names")
        require(row.get("url") == f"https://api.github.com/repos/{REPOSITORY}/releases/assets/{row['id']}",
                "Foreign asset ID/URL")
        result[name] = row
    return result


def _metadata(asset: dict, descriptor: dict) -> None:
    require(asset.get("name") == descriptor["name"] and asset.get("state") == "uploaded"
            and type(asset.get("size")) is int and asset["size"] == descriptor["bytes"], "Asset metadata differs")
    if asset.get("digest") is not None:
        require(asset["digest"] == "sha256:" + descriptor["sha256"], "Asset API digest differs")


def _download(transport: ReleaseTransport, asset: dict, *, maximum: int, collect: bool) -> tuple[int, str, bytes]:
    require(type(asset.get("size")) is int and 0 <= asset["size"] <= maximum, "Invalid download size")
    digest, size, chunks = hashlib.sha256(), 0, []
    stream = iter(transport.iter_asset(positive_id(asset.get("id"), "asset ID")))
    try:
        for chunk in stream:
            require(isinstance(chunk, bytes), "Download yielded non-byte data")
            size += len(chunk)
            require(size <= maximum and size <= asset["size"], "Download exceeded declared byte count")
            digest.update(chunk)
            if collect:
                chunks.append(chunk)
    finally:
        close = getattr(stream, "close", None)
        if close is not None:
            close()
    require(size == asset["size"], "Download is truncated")
    return size, digest.hexdigest(), b"".join(chunks)


def _json_asset(transport: ReleaseTransport, asset: dict, maximum: int = MAX_RECORD_BYTES) -> tuple[dict, str]:
    _, checksum, content = _download(transport, asset, maximum=maximum, collect=True)
    if asset.get("digest") is not None:
        require(asset["digest"] == "sha256:" + checksum, "Downloaded control record differs from API digest")
    return json_object(content), checksum


def _order(release: dict) -> tuple[datetime, int]:
    value = release.get("published_at")
    require(isinstance(value, str), "Published release has no server timestamp")
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError as exc:
        raise RetentionError("Invalid publication timestamp") from exc
    require(parsed.tzinfo is not None, "Publication timestamp must have a timezone")
    return parsed, positive_id(release.get("id"), "release ID")


def _binding(record: dict, apk_id: int, approval_ids: dict) -> dict:
    return {"schema": CONFIRMATION_SCHEMA, "repository": REPOSITORY,
            "release_id": record["release"]["id"], "published_at": record["release"]["published_at"],
            "marker_asset_id": record["assets"][MARKER_NAME]["id"],
            "marker_sha256": record["marker_sha256"], "apk_asset_id": apk_id,
            "apk_sha256": record["marker"]["apk"]["sha256"], "apk_bytes": record["marker"]["apk"]["bytes"],
            "approval_asset_ids": approval_ids}


def _intent(record: dict) -> dict:
    return {"schema": PRUNE_SCHEMA, "repository": REPOSITORY,
            "release_id": record["release"]["id"], "marker_sha256": record["marker_sha256"],
            "apk_asset_id": record["confirmation"]["apk_asset_id"],
            "confirmation_asset_id": record["assets"][CONFIRMATION_NAME]["id"],
            "keep_successful_versions": 5}


def _record(transport: ReleaseTransport, release_id: int) -> dict:
    release = transport.get_release(positive_id(release_id, "release ID"))
    require(isinstance(release, dict) and release.get("id") == release_id
            and release.get("url") == f"https://api.github.com/repos/{REPOSITORY}/releases/{release_id}",
            "Foreign release identity")
    assets = _assets(transport, release_id)
    record = {"release": release, "assets": assets, "managed": False, "active": False, "retired": False}
    if MARKER_NAME not in assets:
        require(not ({CONFIRMATION_NAME, PRUNE_NAME} & assets.keys()), "Orphan retention control record")
        return record
    marker, marker_hash = _json_asset(transport, assets[MARKER_NAME])
    _validate_marker(marker)
    record.update(managed=True, marker=marker, marker_sha256=marker_hash)
    require(release.get("target_commitish") == marker["source_commit"], "Release target differs from approved source")
    apks = [a for a in assets.values() if str(a.get("name", "")).lower().endswith(".apk")]
    require(len(apks) <= 1, "Managed release contains more than one APK")
    apk_asset = assets.get(marker["apk"]["name"])
    if apks:
        require(apk_asset is not None and apks[0]["id"] == apk_asset["id"], "Unexpected managed APK asset")
        _metadata(apk_asset, marker["apk"])
    record["apk_asset"] = apk_asset
    if release.get("draft") is False:
        _order(release)
        resolved = transport.resolve_tag(release.get("tag_name"))
        require(resolved == {"commit": marker["source_commit"], "tree": marker["source_tree"]},
                "Actual release tag commit/tree differs")
    else:
        require(release.get("draft") is True, "Invalid draft state")
    if CONFIRMATION_NAME not in assets:
        require(PRUNE_NAME not in assets, "Prune intent without confirmation")
        return record
    require(release.get("draft") is False, "Confirmed release became a draft")
    confirmation, _ = _json_asset(transport, assets[CONFIRMATION_NAME])
    apk_id = positive_id(confirmation.get("apk_asset_id"), "confirmed APK ID")
    approval_ids = {}
    for role, descriptor in marker["approval_files"].items():
        require(descriptor["name"] in assets, "Confirmed approval asset is missing")
        evidence = assets[descriptor["name"]]
        _metadata(evidence, descriptor)
        approval_ids[role] = evidence["id"]
    require(confirmation == _binding(record, apk_id, approval_ids), "Confirmation binds different assets or source")
    record["confirmation"] = confirmation
    if apk_asset is not None:
        require(apk_asset["id"] == apk_id, "APK was replaced after confirmation")
        record["active"] = True
    if PRUNE_NAME in assets:
        intent, _ = _json_asset(transport, assets[PRUNE_NAME])
        require(intent == _intent(record), "Prune intent binds a foreign APK ID")
        record["prune_intent"] = intent
    if apk_asset is None:
        require("prune_intent" in record, "Confirmed APK disappeared without a prune intent")
        record["retired"] = True
    return record


def _inventory(transport: ReleaseTransport) -> list[dict]:
    for _ in range(3):
        try:
            releases = _pages(transport.list_releases)
            records = [_record(transport, row["id"]) for row in releases]
            after = _pages(transport.list_releases)
            if {row["id"] for row in releases} != {row["id"] for row in after}:
                continue
            cohorts = {row["marker"]["signing"]["certificate_sha256"] for row in records if row["managed"]}
            require(len(cohorts) <= 1, "Multiple managed signing cohorts; global retention is blocked")
            active = [row for row in records if row["active"]]
            hashes = [row["marker"]["apk"]["sha256"] for row in active]
            require(len(hashes) == len(set(hashes)), "Duplicate managed APK bytes across releases")
            return records
        except InventoryChanged:
            continue
    raise InventoryChanged("Inventory did not stabilize; no complete retention claim")


def _ensure_asset(transport: ReleaseTransport, release_id: int, name: str, payload: dict) -> dict:
    content = json_bytes(payload)
    assets = _assets(transport, release_id)
    if name not in assets:
        try:
            transport.upload_asset(release_id, name, content)
        except TransportError:
            # Upload may have succeeded before an acknowledgement was lost.
            # A competing publisher also wins the same immutable asset name.
            assets = _assets(transport, release_id)
            if name not in assets:
                raise
        assets = _assets(transport, release_id)
    require(name in assets, "Control-record upload was not observed")
    value, checksum = _json_asset(transport, assets[name])
    require(value == payload and checksum == hashlib.sha256(content).hexdigest(),
            "Existing immutable control record differs")
    return assets[name]


def _approve_remote_candidate(transport: ReleaseTransport, record: dict) -> dict:
    marker, assets = record["marker"], record["assets"]
    reports, ids = {}, {}
    for role, descriptor in marker["approval_files"].items():
        require(descriptor["name"] in assets, "Publication evidence upload is incomplete")
        asset = assets[descriptor["name"]]
        _metadata(asset, descriptor)
        report, checksum = _json_asset(transport, asset, MAX_REPORT_BYTES)
        require(checksum == descriptor["sha256"], "Downloaded publication evidence differs")
        reports[role], ids[role] = report, asset["id"]
    version = _report_identity(reports, marker["source_commit"], marker["apk"],
                               marker["signing"]["certificate_sha256"])
    require(all(marker["apk"][key] == value for key, value in version.items()), "Version binding differs")
    apk = record["apk_asset"]
    require(apk is not None, "Candidate APK is missing")
    size, checksum, _ = _download(transport, apk, maximum=marker["apk"]["bytes"], collect=False)
    require(size == marker["apk"]["bytes"] and checksum == marker["apk"]["sha256"],
            "Complete APK download readback failed")
    return ids


def _cleanup(transport: ReleaseTransport, report: dict) -> None:
    for _ in range(256):
        records = _inventory(transport)
        active = sorted((row for row in records if row["active"]), key=lambda row: _order(row["release"]))
        if len(active) <= 5:
            require(not any("prune_intent" in row for row in active),
                    "Pending prune intent no longer has five newer witnesses")
            report.update(complete=True, status="complete", retained_release_ids=[row["release"]["id"] for row in active],
                          unmanaged_release_ids=[row["release"]["id"] for row in records if not row["managed"]],
                          managed_retired_release_ids=[row["release"]["id"] for row in records if row["retired"]])
            return
        victim, witnesses = active[0], active[-5:]
        victim_id = victim["release"]["id"]
        live = _record(transport, victim_id)
        if live["retired"]:
            continue
        require(live["active"] and live["marker_sha256"] == victim["marker_sha256"],
                "Prune victim changed")
        newer = [_record(transport, row["release"]["id"]) for row in witnesses]
        if not all(row["active"] and _order(row["release"]) > _order(live["release"]) for row in newer):
            continue
        require(all(row["marker"]["signing"] == live["marker"]["signing"] for row in newer),
                "Prune witnesses have a different signing identity")
        _ensure_asset(transport, victim_id, PRUNE_NAME, _intent(live))
        # The durable intent is never sufficient alone. Recheck the victim and
        # all five live witnesses immediately before deleting its exact APK ID.
        live = _record(transport, victim_id)
        if live["retired"]:
            continue
        newer = [_record(transport, row["release"]["id"]) for row in witnesses]
        if not all(row["active"] and _order(row["release"]) > _order(live["release"]) for row in newer):
            continue
        apk_id = live["confirmation"]["apk_asset_id"]
        try:
            actual = transport.get_asset(apk_id)
        except TransportError as exc:
            if exc.status != 404:
                raise
            after = _record(transport, victim_id)
            require(after["retired"], "Asset 404 is not a verified completed deletion")
            continue
        require(actual.get("id") == apk_id and actual.get("url") == live["apk_asset"]["url"],
                "Live APK ID/URL differs")
        _metadata(actual, live["marker"]["apk"])
        # Publication may have added a foreign signing cohort while the
        # immutable intent was being uploaded. Revalidate the entire managed
        # history, not just the original witnesses, before the destructive call.
        final_inventory = _inventory(transport)
        final_by_id = {row["release"]["id"]: row for row in final_inventory}
        require(victim_id in final_by_id, "Prune victim disappeared from inventory")
        final_victim = final_by_id[victim_id]
        if final_victim["retired"]:
            continue
        require(final_victim["active"]
                and final_victim["marker_sha256"] == live["marker_sha256"]
                and final_victim["confirmation"]["apk_asset_id"] == apk_id,
                "Prune victim changed during global revalidation")
        newer = sorted(
            (row for row in final_inventory
             if row["active"] and _order(row["release"]) > _order(final_victim["release"])),
            key=lambda row: _order(row["release"]),
        )[-5:]
        if len(newer) < 5:
            continue
        require(all(row["marker"]["signing"] == final_victim["marker"]["signing"] for row in newer),
                "Final prune witnesses have a different signing identity")
        try:
            transport.delete_asset(apk_id)
        except TransportError as exc:
            if exc.status != 404:
                raise
        # A successful DELETE or an opaque 404 is not enough: the accessible
        # same release and its immutable evidence must confirm the absence.
        after = _record(transport, victim_id)
        require(after["retired"] and after["confirmation"]["apk_asset_id"] == apk_id,
                "APK deletion was not confirmed")
        report["deleted_apk_assets"].append({"release_id": victim_id, "asset_id": apk_id,
                                            "newer_witness_release_ids": [row["release"]["id"] for row in newer]})
    raise InventoryChanged("Concurrent publications prevented retention convergence")


def finalize_publication(transport: ReleaseTransport, *, release_id: int, expected_marker: Path,
                         policy: Mapping[str, Any] | None = None) -> dict:
    """After the existing publisher makes a release public, verify and rotate.

    The marker path must be the byte-identical locally prepared input. No APK is
    overwritten or uploaded here. An already pruned version is not resurrected.
    On failure RetentionError.report records incomplete cleanup; callers must
    not print publication/retention completion in that case.
    """
    policy_value(policy)
    require(transport.repository == REPOSITORY, "Transport points to another repository")
    content = read_file(Path(expected_marker), MAX_RECORD_BYTES)
    expected = json_object(content)
    _validate_marker(expected)
    expected_hash = hashlib.sha256(content).hexdigest()
    report = {"schema": REPORT_SCHEMA, "repository": REPOSITORY, "release_id": release_id,
              "complete": False, "status": "verification_pending", "download_verified": False,
              "deleted_apk_assets": [], "update_compatibility_claimed": False}
    try:
        record = _record(transport, release_id)
        require(record["managed"] and record["marker_sha256"] == expected_hash and record["marker"] == expected,
                "Release does not contain the caller's exact marker")
        require(record["release"].get("draft") is False, "Release is not published")
        inventory = _inventory(transport)
        require(any(row["release"]["id"] == release_id for row in inventory), "Release absent from complete inventory")
        if record["retired"]:
            report["status"] = "previously_retired"
        else:
            ids = _approve_remote_candidate(transport, record)
            report["download_verified"] = True
            payload = _binding(record, record["apk_asset"]["id"], ids)
            _ensure_asset(transport, release_id, CONFIRMATION_NAME, payload)
            fresh = _record(transport, release_id)
            require(fresh["active"] or fresh["retired"], "Confirmation was not observed")
        report["status"] = "cleanup_pending"
        _cleanup(transport, report)
        return report
    except RetentionError as exc:
        report.update(complete=False, status="blocked", error=str(exc))
        exc.report = report
        raise


def inspect_inventory(transport: ReleaseTransport, *, policy: Mapping[str, Any] | None = None) -> dict:
    """Read-only inventory; unmarked history is never implicitly adopted."""
    policy_value(policy)
    require(transport.repository == REPOSITORY, "Wrong repository")
    rows = _inventory(transport)
    return {"schema": REPORT_SCHEMA, "repository": REPOSITORY, "read_only": True,
            "versions": [{"release_id": row["release"]["id"], "managed": row["managed"],
                          "active": row["active"], "retired": row["retired"]} for row in rows],
            "release_approval_claimed": False}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    prepare = commands.add_parser("prepare", help="Bind reports only after the existing strict publisher approves")
    prepare.add_argument("--public-dir", type=Path, required=True)
    prepare.add_argument("--source-commit", required=True)
    prepare.add_argument("--source-tree", required=True)
    prepare.add_argument("--apk-name", required=True)
    prepare.add_argument("--expected-signer-sha256", required=True)
    prepare.add_argument("--approval", action="append", required=True, metavar="ROLE=FILENAME")
    finalize = commands.add_parser("finalize", help="Verify published bytes and finish managed APK-only cleanup")
    finalize.add_argument("--release-id", type=int, required=True)
    finalize.add_argument("--expected-marker", type=Path, required=True)
    finalize.add_argument("--policy", type=Path)
    inventory = commands.add_parser("inventory", help="Read-only, never adopt legacy releases")
    inventory.add_argument("--policy", type=Path)
    args = parser.parse_args(argv)
    try:
        if args.command == "prepare":
            approvals = {}
            for value in args.approval:
                role, separator, filename = value.partition("=")
                require(bool(separator) and role not in approvals, "Invalid/duplicate approval argument")
                approvals[role] = filename
            result = {"marker": str(prepare_marker(args.public_dir, source_commit=args.source_commit,
                        source_tree=args.source_tree, apk_name=args.apk_name,
                        expected_signer_sha256=args.expected_signer_sha256, approval_files=approvals))}
        else:
            policy = json_object(read_file(args.policy, MAX_RECORD_BYTES)) if args.policy else None
            transport = GhReleaseTransport()
            result = (finalize_publication(transport, release_id=args.release_id,
                        expected_marker=args.expected_marker, policy=policy)
                      if args.command == "finalize" else inspect_inventory(transport, policy=policy))
        print(json.dumps(result, sort_keys=True, indent=2))
        return 0
    except RetentionError as exc:
        print(json.dumps(exc.report or {"complete": False, "status": "blocked", "error": str(exc)},
                         sort_keys=True, indent=2), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
