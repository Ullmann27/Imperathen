#!/usr/bin/env python3
"""Keep five newest verified IMPERATHEN APKs after complete delivery readback.

Linux-only managed store. Never scan or delete source/output directories. Remote
Library deletion is a guarded plan for the authenticated ChatGPT connector,
never a claimed Python-side deletion. No private signing key is read.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager
from datetime import datetime, timezone
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import ssl
import stat
import sys
import urllib.parse
import urllib.request
import uuid

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from android_signing_identity import verify_signing_identity, SigningIdentityError

PROJECT = "IMPERATHEN"
SCHEMA = "imperathen.apk-retention/v1"
MARKER = "store.json"
LEDGER = "ledger.json"
LOCK = "store.lock"
KEEP = 5
HEX = re.compile(r"[0-9a-f]{64}\Z")
FILE_ID = re.compile(r"[A-Za-z0-9_-]{8,160}\Z")
MAX_REPORT = 32 * 1024 * 1024
PACKAGES = {"at.heinz.imperathen", "at.heinz.imperathen.qa"}
REMOTE_OPERATION = "delete_library_file_after_guarded_readback"
REMOTE_GUARDS = [
    "Authenticated connector must re-read this exact file ID and project ownership",
    "Re-read complete remote bytes and compare exact APK SHA-256 and size before deletion",
    "Verify all retained successor IDs remain saved and readable",
    "Reject any source, key, report, different project, file ID or changed bytes",
]
BASE_VALIDATION_CHECKS = {
    "apk_file", "zip_structure", "zip_crc", "apk_core_entries",
    "binary_manifest_header", "resource_table_header", "dex_header",
    "godot_native_library", "godot_project_content", "manifest_metadata",
    "package_identity", "launcher_activity", "signature_verification", "apk_unchanged",
}


class RetentionError(RuntimeError):
    """No new artifact admitted or old artifact evicted without its evidence."""


def require(condition: bool, message: str) -> None:
    if not condition:
        raise RetentionError(message)


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def encoded(value: object) -> bytes:
    return (json.dumps(value, ensure_ascii=False, sort_keys=True, indent=2) + "\n").encode()


def timestamp(value: str) -> datetime:
    require(isinstance(value, str), "Build timestamp is missing")
    try:
        instant = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError as error:
        raise RetentionError("Invalid build timestamp") from error
    require(instant.tzinfo is not None, "Build timestamp needs an explicit timezone")
    return instant.astimezone(timezone.utc)


def now() -> str:
    return datetime.now(timezone.utc).isoformat()


def path_parts(path: Path) -> tuple[str, ...]:
    require(".." not in path.parts and "\x00" not in str(path), "Path traversal is forbidden")
    absolute = path if path.is_absolute() else Path.cwd() / path
    return absolute.parts[1:]


@contextmanager
def directory(path: Path, create_leaf: bool = False):
    """Walk through actual directory descriptors; reject every symlink ancestor."""
    parts = path_parts(path)
    fd = os.open("/", os.O_RDONLY | os.O_DIRECTORY)
    try:
        for index, part in enumerate(parts):
            try:
                child = os.open(part, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=fd)
            except FileNotFoundError:
                require(create_leaf and index == len(parts) - 1, "Store parent directory must exist")
                os.mkdir(part, mode=0o700, dir_fd=fd)
                child = os.open(part, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=fd)
            os.close(fd)
            fd = child
        yield fd
    finally:
        os.close(fd)


def regular(fd: int, *, exclusive_link: bool = False) -> None:
    info = os.fstat(fd)
    require(stat.S_ISREG(info.st_mode), "Expected a regular file, never a device or directory")
    require(not exclusive_link or info.st_nlink == 1, "Managed file must not be a hard link")


@contextmanager
def source_file(path: Path):
    path_parts(path)
    with directory(path.parent) as parent:
        fd = os.open(path.name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=parent)
        try:
            regular(fd)
            yield fd
        finally:
            os.close(fd)


def hash_fd(fd: int) -> tuple[str, int]:
    os.lseek(fd, 0, os.SEEK_SET)
    checksum, size = hashlib.sha256(), 0
    while block := os.read(fd, 1024 * 1024):
        checksum.update(block)
        size += len(block)
    return checksum.hexdigest(), size


def read_json_fd(fd: int) -> tuple[dict, bytes]:
    require(os.fstat(fd).st_size <= MAX_REPORT, "Provenance report is too large")
    os.lseek(fd, 0, os.SEEK_SET)
    chunks, length = [], 0
    while part := os.read(fd, 65536):
        chunks.append(part)
        length += len(part)
        require(length <= MAX_REPORT, "Provenance report grew during read")
    data = b"".join(chunks)
    def unique_object(pairs):
        result = {}
        for key, item in pairs:
            require(key not in result, "Duplicate JSON keys are forbidden")
            result[key] = item
        return result
    def invalid_number(value):
        raise RetentionError("Non-finite JSON numbers are forbidden")
    value = json.loads(data, object_pairs_hook=unique_object, parse_constant=invalid_number)
    require(isinstance(value, dict), "Expected an object report")
    return value, data


def read_json(path: Path) -> tuple[dict, bytes]:
    with source_file(path) as fd:
        return read_json_fd(fd)


def verify_reports(apk: Path, build_path: Path, validation_path: Path, sha: str,
                   size: int, apksigner: Path, *, signer_environment: dict[str, str] | None = None) -> dict:
    build, build_bytes = read_json(build_path)
    validation, validation_bytes = read_json(validation_path)
    require(build.get("status") in {"verified_debug_apk", "verified_test_snapshot_apk"}, "Build did not complete verified APK promotion")
    require(build.get("apk") == apk.name and apk.suffix.lower() == ".apk", "Build artifact name differs")
    require(build.get("apk_sha256") == sha and type(build.get("apk_size_bytes")) is int and build["apk_size_bytes"] == size and size > 0, "Build report describes different APK bytes")
    require(re.fullmatch(r"[0-9a-f]{40}", str(build.get("source_commit", ""))) is not None, "Exact source commit required")
    require(HEX.fullmatch(str(build.get("source_sha256", ""))) is not None, "Full build source fingerprint required")
    require(build.get("package") in PACKAGES and build.get("abi") in {"arm64-v8a", "x86_64"}, "Foreign package or unsupported build ABI")
    timestamp(build.get("created_utc"))
    require(build.get("validation_report") == validation_path.name, "Wrong full validation report supplied")
    require(validation.get("schema_version") == 1 and validation.get("overall_status") == "pass" and validation.get("passed") is True, "APK validation did not pass")
    actual = validation.get("apk", {})
    require(isinstance(actual, dict), "Validator APK identity object is missing")
    require(actual.get("sha256") == sha and type(actual.get("size_bytes")) is int and actual["size_bytes"] == size, "Validation does not bind the exact APK")
    require(isinstance(validation.get("manifest"), dict), "Complete compiled manifest evidence is missing")
    require(validation.get("expected_package") == build["package"] and validation["manifest"].get("package") == build["package"], "Actual compiled package identity differs")
    require(validation.get("expected_abi") == build["abi"], "Validation ABI differs from the build")
    checks = validation.get("checks", [])
    require(isinstance(checks, list) and checks and all(isinstance(c, dict) for c in checks), "Full validation checks required")
    required = [c for c in checks if c.get("required") is True]
    require(required and all(c.get("status") == "pass" for c in required), "A required APK validation check failed or was skipped")
    require(all(isinstance(c.get("id"), str) and type(c.get("required")) is bool for c in checks), "Validation check identity or requirement flag missing")
    require(len({c["id"] for c in checks}) == len(checks), "Duplicate validation check identifiers")
    names = {c["id"]: c for c in required}
    for name in BASE_VALIDATION_CHECKS:
        require(name in names, "Required validation evidence missing: " + name)
    snapshot = validation.get("source_snapshot", {})
    require(isinstance(snapshot, dict) and snapshot.get("status") == "recorded" and isinstance(snapshot.get("sha256"), dict) and snapshot["sha256"], "Full validator source snapshot is missing")
    require(all(HEX.fullmatch(str(value)) for value in snapshot["sha256"].values()), "Validator source snapshot contains invalid hashes")
    signing = build.get("signing_identity", {})
    require(isinstance(signing, dict), "Build signing receipt is missing")
    certs = signing.get("signer_certificates_sha256", [])
    require(signing.get("status") == "verified" and signing.get("apk_sha256") == sha, "Build signature receipt describes different APK bytes")
    require(isinstance(certs, list) and certs and len(set(certs)) == len(certs) and all(isinstance(c, str) and HEX.fullmatch(c) for c in certs), "Missing or invalid signing certificate hashes")
    expected = signing.get("expected_certificate_sha256")
    if expected is not None:
        require(certs == [expected] and signing.get("comparison") == "matched_expected_certificate", "Configured signer pin was not satisfied")
    signer_options = {"environment": signer_environment} if signer_environment is not None else {}
    fresh = verify_signing_identity(apk, apksigner, expected_sha256=expected, **signer_options)
    require(isinstance(fresh, dict) and fresh.get("status") == "verified" and fresh.get("apk_sha256") == sha and fresh.get("signer_certificates_sha256") == certs, "Fresh APK signature differs from the complete build report")
    return {"build_report": build, "build_report_sha256": digest(build_bytes),
            "validation_report": validation, "validation_report_sha256": digest(validation_bytes),
            "fresh_signing_identity": fresh}


def https_url(url: str) -> None:
    parsed = urllib.parse.urlsplit(url)
    require(parsed.scheme == "https" and parsed.hostname is not None and parsed.username is None and parsed.password is None and not parsed.fragment, "Only credential-free HTTPS download endpoints are accepted")


class HttpsRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        https_url(newurl)
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def contains_id(value: object, file_id: str) -> bool:
    if isinstance(value, dict):
        return any(contains_id(item, file_id) for item in value.values())
    if isinstance(value, list):
        return any(contains_id(item, file_id) for item in value)
    return isinstance(value, str) and (value == file_id or file_id in urllib.parse.urlsplit(value).path.split("/"))


def library_identity(receipt: dict, sha: str, size: int) -> str:
    require(isinstance(receipt, dict), "Library attestation must be an object")
    require(receipt.get("schema") == "imperathen.library-readback/v1" and receipt.get("project") == PROJECT, "Wrong Library attestation scope")
    file_id = receipt.get("library_file_id", "")
    require(isinstance(file_id, str) and FILE_ID.fullmatch(file_id), "Invalid concrete Library file ID")
    require(receipt.get("apk_sha256") == sha and type(receipt.get("apk_size_bytes")) is int and receipt["apk_size_bytes"] == size, "Library attestation identifies different bytes")
    require(str(receipt.get("api_tool", "")).startswith("mcp__codex_apps__library_"), "Actual Library connector operation must be identified")
    response = receipt.get("api_response")
    require(isinstance(response, dict) and response and contains_id(response, file_id), "Complete actual API response must bind its Library file ID")
    require(receipt.get("api_response_sha256") == digest(encoded(response)), "Library API response hash differs")
    require(receipt.get("readback_complete") is True, "Connector did not attest a complete readback")
    timestamp(receipt.get("verified_utc"))
    return file_id


def delivery(sha: str, size: int, *, url: str | None = None, library_receipt: Path | None = None,
             returned_file: Path | None = None, original_fd: int, timeout: int = 30) -> dict:
    require(timeout > 0, "Download timeout must be positive")
    attestation, raw = read_json(library_receipt) if library_receipt else ({}, b"")
    file_id = library_identity(attestation, sha, size) if attestation else None
    if url:
        require(returned_file is None, "Choose one actual readback transport")
        https_url(url)
        if attestation:
            require(attestation.get("download_url") == url, "Library response is not bound to this download endpoint")
        opener = urllib.request.build_opener(HttpsRedirect(), urllib.request.HTTPSHandler(context=ssl.create_default_context()))
        request = urllib.request.Request(url, headers={"Accept-Encoding": "identity", "User-Agent": "IMPERATHEN-APK-retention/1"})
        checksum, observed = hashlib.sha256(), 0
        with opener.open(request, timeout=timeout) as response:
            require(response.status == 200 and response.headers.get("Content-Range") is None, "A partial or unsuccessful response cannot admit an APK")
            https_url(response.geturl())
            while block := response.read(1024 * 1024):
                observed += len(block)
                require(observed <= size, "Downloaded artifact exceeds its verified byte size")
                checksum.update(block)
        require(observed == size and checksum.hexdigest() == sha, "Complete download readback does not match the verified APK")
        result = {"mode": "full_https_readback", "download_url": url, "sha256": sha, "bytes": size, "verified_utc": now()}
    else:
        require(attestation and returned_file is not None, "Complete HTTPS readback or explicit Library API response plus returned bytes required")
        with source_file(returned_file) as fd:
            before, original = os.fstat(fd), os.fstat(original_fd)
            require((before.st_dev, before.st_ino) != (original.st_dev, original.st_ino), "Original input is not an independent Library readback")
            require(hash_fd(fd) == (sha, size), "API-returned complete file does not match the APK")
        result = {"mode": "connector_attested_library_api_readback", "sha256": sha, "bytes": size,
                  "verified_utc": now(), "authority": "Externally authenticated ChatGPT Library connector; Python verifies response binding and all returned bytes, not connector authentication"}
    if attestation:
        result.update(library_file_id=file_id, attestation=attestation, attestation_sha256=digest(raw))
    return result


class Store:
    def __init__(self, path: Path, *, initialize: bool = False):
        self.path, self.initialize = Path(path), initialize

    def __enter__(self):
        self._directory = directory(self.path, create_leaf=self.initialize)
        self.fd = self._directory.__enter__()
        self.lock_fd = None
        try:
            names = set(os.listdir(self.fd))
            if MARKER in names:
                require(self._json(MARKER) == {"schema": SCHEMA, "project": PROJECT, "keep": KEEP}, "Foreign or incompatible managed store")
            else:
                require(self.initialize and names <= {LOCK}, "Only an explicitly initialized empty project store is managed")
            self.lock_fd = os.open(LOCK, os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW, 0o600, dir_fd=self.fd)
            regular(self.lock_fd, exclusive_link=True)
            try:
                fcntl.flock(self.lock_fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError as error:
                raise RetentionError("Another retention transaction holds this store lock") from error
            names = set(os.listdir(self.fd))
            if MARKER not in names:
                require(self.initialize and names <= {LOCK}, "Only an explicitly initialized empty project store is managed")
                self._write(MARKER, {"schema": SCHEMA, "project": PROJECT, "keep": KEEP})
            require(self._json(MARKER) == {"schema": SCHEMA, "project": PROJECT, "keep": KEEP}, "Foreign or incompatible managed store")
            if LEDGER not in names:
                require(self.initialize and names <= {LOCK, MARKER}, "Incomplete store initialization; explicit init required")
                self._write(LEDGER, {"schema": SCHEMA, "project": PROJECT, "entries": [], "transaction": None, "pending_evictions": [], "remote_delete_plan": []})
            self.state = self._json(LEDGER)
            self._check_state()
            return self
        except BaseException:
            self.__exit__(*sys.exc_info())
            raise

    def __exit__(self, *args):
        if self.lock_fd is not None:
            os.close(self.lock_fd)
        self._directory.__exit__(*args)

    def _json(self, name: str) -> dict:
        with self._file(name) as fd:
            return read_json_fd(fd)[0]

    @contextmanager
    def _file(self, name: str):
        require(name == Path(name).name and name not in {"", ".", ".."}, "Unsafe managed filename")
        fd = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=self.fd)
        try:
            regular(fd, exclusive_link=True)
            yield fd
        finally:
            os.close(fd)

    def _write(self, name: str, value: dict) -> None:
        require(name == Path(name).name and name not in {"", ".", ".."}, "Unsafe metadata filename")
        # Replacing a pathname never dereferences its final component. Refuse
        # existing aliases as well; all writers must honor this store's lock.
        try:
            info = os.stat(name, dir_fd=self.fd, follow_symlinks=False)
            require(stat.S_ISREG(info.st_mode) and info.st_nlink == 1, "Unsafe managed metadata target")
        except FileNotFoundError:
            pass
        temporary = ".writing-" + uuid.uuid4().hex + ".tmp"
        fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=self.fd)
        try:
            with os.fdopen(fd, "wb") as stream:
                stream.write(encoded(value))
                stream.flush()
                os.fsync(stream.fileno())
            os.replace(temporary, name, src_dir_fd=self.fd, dst_dir_fd=self.fd)
            os.fsync(self.fd)
        finally:
            try:
                os.unlink(temporary, dir_fd=self.fd)
            except FileNotFoundError:
                pass

    def _save(self) -> None:
        self._write(LEDGER, self.state)

    def _check_entry(self, entry: dict) -> None:
        require(isinstance(entry, dict) and HEX.fullmatch(str(entry.get("sha256", ""))) and HEX.fullmatch(str(entry.get("provenance_sha256", ""))), "Invalid managed artifact identity")
        require(type(entry.get("bytes")) is int and entry["bytes"] > 0 and entry.get("project") == PROJECT, "Invalid managed project bytes")
        timestamp(entry.get("created_utc"))
        require(entry.get("package") in PACKAGES, "Foreign managed package")
        require(re.fullmatch(r"[0-9a-f]{40}", str(entry.get("source_commit", ""))) is not None, "Managed source commit is invalid")
        file_id = entry.get("library_file_id")
        require(file_id is None or isinstance(file_id, str) and FILE_ID.fullmatch(file_id), "Invalid managed Library ID")

    def _check_state(self) -> None:
        require(self.state.get("schema") == SCHEMA and self.state.get("project") == PROJECT, "Foreign or corrupt ledger")
        for key in ["entries", "pending_evictions", "remote_delete_plan"]:
            require(isinstance(self.state.get(key), list), "Incomplete ledger")
        entries = self.state["entries"]
        for entry in entries:
            self._check_entry(entry)
        require(len({e["sha256"] for e in entries}) == len(entries) and len(entries) <= KEEP + 1, "Duplicate or overfull ledger")
        active_ids = [e["library_file_id"] for e in entries if e.get("library_file_id")]
        require(len(set(active_ids)) == len(active_ids), "A Library file ID cannot identify two APK versions")
        expected = [e["sha256"] for e in self._ordered()[KEEP:]]
        require(self.state["pending_evictions"] == expected, "Evictions do not identify exactly the oldest excess artifact")
        transaction = self.state.get("transaction")
        if transaction is not None:
            require(isinstance(transaction, dict) and not expected and transaction.get("phase") in {"copying", "ready"}, "Invalid pending transaction")
            self._check_entry(transaction.get("entry"))
            require(transaction["entry"]["sha256"] not in {e["sha256"] for e in entries}, "Transaction duplicates a committed artifact")
            if transaction["entry"].get("library_file_id"):
                require(transaction["entry"]["library_file_id"] not in active_ids, "Transaction reuses a retained Library ID")
                active_ids.append(transaction["entry"]["library_file_id"])
            require(re.fullmatch(r"incoming-[0-9a-f]{32}\.tmp", str(transaction.get("temporary", ""))) is not None, "Unsafe transaction staging path")
        ids = []
        for plan in self.state["remote_delete_plan"]:
            require(isinstance(plan, dict) and plan.get("project") == PROJECT and plan.get("status") == "not_executed" and plan.get("remote_deleted") is False, "Foreign or altered remote deletion plan")
            require(plan.get("operation") == REMOTE_OPERATION and plan.get("guards") == REMOTE_GUARDS, "Remote deletion guards were altered")
            sha = plan.get("apk_sha256", "")
            require(isinstance(sha, str) and HEX.fullmatch(sha), "Unsafe planned artifact identity")
            file_id = plan.get("library_file_id", "")
            require(isinstance(file_id, str) and FILE_ID.fullmatch(file_id) and file_id not in active_ids, "Unsafe or still-retained planned Library ID")
            with self._file(sha + ".provenance.json") as proof_fd:
                proof, raw = read_json_fd(proof_fd)
            require(digest(raw) == plan.get("provenance_sha256"), "Planned artifact provenance changed")
            require(proof.get("project") == PROJECT and proof.get("apk_sha256") == sha and proof.get("apk_size_bytes") == plan.get("apk_size_bytes"), "Plan refers to foreign bytes")
            readback = proof.get("delivery", {})
            require(isinstance(readback, dict), "Planned delivery proof is missing")
            require(readback.get("library_file_id") == file_id and library_identity(readback.get("attestation", {}), sha, plan["apk_size_bytes"]) == file_id, "Planned Library ID differs from authenticated delivery evidence")
            ids.append(file_id)
        require(len(set(ids)) == len(ids), "Duplicate remote deletion targets")

    def _ordered(self) -> list[dict]:
        return sorted(self.state["entries"], key=lambda e: (timestamp(e["created_utc"]), e["sha256"]), reverse=True)

    def _proof(self, entry: dict) -> dict:
        self._check_entry(entry)
        with self._file(entry["sha256"] + ".provenance.json") as fd:
            proof, data = read_json_fd(fd)
        require(digest(data) == entry["provenance_sha256"], "Full managed provenance changed")
        require(proof.get("project") == PROJECT and proof.get("apk_sha256") == entry["sha256"] and proof.get("apk_size_bytes") == entry["bytes"], "Managed provenance identifies another artifact")
        build = proof.get("build_report", {})
        require(isinstance(build, dict) and all(build.get(key) == entry.get(key) for key in ("created_utc", "source_commit", "package")), "Managed build identity was relabelled")
        readback = proof.get("delivery", {})
        require(isinstance(readback, dict), "Managed delivery proof is missing")
        require(readback.get("sha256") == entry["sha256"] and readback.get("bytes") == entry["bytes"] and readback.get("mode") in {"full_https_readback", "connector_attested_library_api_readback"}, "Managed successor lacks complete delivery readback")
        require(readback.get("library_file_id") == entry.get("library_file_id"), "Managed Library identity changed")
        return proof

    def _verify_entry(self, entry: dict, filename: str | None = None) -> None:
        self._proof(entry)
        with self._file(filename or entry["sha256"] + ".apk") as fd:
            require(hash_fd(fd) == (entry["sha256"], entry["bytes"]), "Managed APK was replaced or damaged")

    def add(self, apk: Path, build: Path, validation: Path, apksigner: Path, **readback) -> dict:
        require(self.state["transaction"] is None and not self.state["pending_evictions"], "Recover the preceding committed transaction before a new admission")
        with source_file(apk) as source:
            sha, size = hash_fd(source)
            proof = verify_reports(apk, build, validation, sha, size, apksigner)
            delivery_proof = delivery(sha, size, original_fd=source, **readback)
            require(hash_fd(source) == (sha, size), "Input APK changed during signature/download verification")
            cohort = (proof["build_report"]["package"], tuple(proof["fresh_signing_identity"]["signer_certificates_sha256"]))
            for existing in self.state["entries"]:
                saved = self._proof(existing)
                require((saved["build_report"]["package"], tuple(saved["fresh_signing_identity"]["signer_certificates_sha256"])) == cohort,
                        "Another package or signing cohort needs its own explicitly scoped store; no old APK is evicted")
            duplicate = next((e for e in self.state["entries"] if e["sha256"] == sha), None)
            if duplicate is not None:
                self._verify_entry(duplicate)
                require(duplicate["source_commit"] == proof["build_report"]["source_commit"], "Identical APK cannot be relabelled as another source commit")
                require(duplicate.get("library_file_id") == delivery_proof.get("library_file_id"), "Duplicate upload has another file ID; reconcile it explicitly without evicting old versions")
                return self.result("already_retained")
            library_id = delivery_proof.get("library_file_id")
            if library_id:
                used = {e.get("library_file_id") for e in self.state["entries"]}
                used.update(p["library_file_id"] for p in self.state["remote_delete_plan"])
                require(library_id not in used, "Every new APK needs a new Library file ID; an old ID must never be overwritten or recycled")
            full = {"project": PROJECT, "apk_sha256": sha, "apk_size_bytes": size, **proof, "delivery": delivery_proof}
            entry = {"project": PROJECT, "sha256": sha, "bytes": size,
                     "created_utc": proof["build_report"]["created_utc"], "source_commit": proof["build_report"]["source_commit"],
                     "package": proof["build_report"]["package"], "library_file_id": delivery_proof.get("library_file_id"),
                     "provenance_sha256": digest(encoded(full)), "verified_utc": now()}
            provenance_name = sha + ".provenance.json"
            require(provenance_name not in os.listdir(self.fd) and sha + ".apk" not in os.listdir(self.fd), "Unregistered artifact already exists; never overwrite unmanaged bytes")
            temporary = "incoming-" + uuid.uuid4().hex + ".tmp"
            self.state["transaction"] = {"phase": "copying", "temporary": temporary, "entry": entry}
            self._save()  # Ownership journal precedes every candidate artifact.
            self._write(provenance_name, full)
            fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=self.fd)
            with os.fdopen(fd, "wb") as output:
                os.lseek(source, 0, os.SEEK_SET)
                while block := os.read(source, 1024 * 1024):
                    output.write(block)
                output.flush()
                os.fsync(output.fileno())
            self._verify_entry(entry, temporary)
            self.state["transaction"]["phase"] = "ready"
            self._save()
        return self.recover()

    def recover(self) -> dict:
        transaction = self.state["transaction"]
        if transaction is not None:
            entry, temporary = transaction["entry"], transaction["temporary"]
            target = entry["sha256"] + ".apk"
            if transaction["phase"] == "copying":
                # An interrupted copy never qualifies for eviction. The only
                # removed object is this ledger-owned staging file.
                try:
                    with self._file(temporary):
                        pass
                    os.unlink(temporary, dir_fd=self.fd)
                    os.fsync(self.fd)
                except FileNotFoundError:
                    pass
                # Preserve a small failed-attempt receipt under a journal-owned
                # unique name, leaving the canonical path available for retry.
                name = entry["sha256"] + ".provenance.json"
                archived = temporary + ".aborted-provenance.json"
                try:
                    self._proof(entry)
                    require(archived not in os.listdir(self.fd), "Aborted provenance target already exists")
                    os.rename(name, archived, src_dir_fd=self.fd, dst_dir_fd=self.fd)
                    os.fsync(self.fd)
                except FileNotFoundError:
                    require(name not in os.listdir(self.fd), "Missing inner provenance must not authorize cleanup")
                self.state["transaction"] = None
                self._save()
                return self.result("interrupted_copy_aborted_no_old_apk_removed")
            if target in os.listdir(self.fd):
                self._verify_entry(entry)
            else:
                self._verify_entry(entry, temporary)
                os.replace(temporary, target, src_dir_fd=self.fd, dst_dir_fd=self.fd)
                os.fsync(self.fd)
            self._verify_entry(entry)
            self.state["entries"].append(entry)
            self.state["transaction"] = None
            self.state["pending_evictions"] = [e["sha256"] for e in self._ordered()[KEEP:]]
            self._save()  # Successor and its full readback are durable first.
        cohorts = set()
        for entry in self.state["entries"]:
            saved = self._proof(entry)
            cohorts.add((saved["build_report"]["package"], tuple(saved["fresh_signing_identity"]["signer_certificates_sha256"])))
        require(len(cohorts) <= 1, "A changed package/signing cohort blocks every eviction")
        for sha in list(self.state["pending_evictions"]):
            retained = self._ordered()[:KEEP]
            require(len(retained) == KEEP, "Five verified successors must exist before deleting an older APK")
            for entry in retained:
                self._verify_entry(entry)
            old = next(e for e in self.state["entries"] if e["sha256"] == sha)
            filename = sha + ".apk"
            self._proof(old)  # Retained even after a crash between unlink and save.
            try:
                self._verify_entry(old)
                os.unlink(filename, dir_fd=self.fd)
                os.fsync(self.fd)
            except FileNotFoundError:
                # A crash after unlink but before the ledger write is safely
                # resumable; no unrelated path is probed or removed.
                require(filename not in os.listdir(self.fd), "Missing provenance must not authorize deletion")
            if old.get("library_file_id"):
                plan = {"status": "not_executed", "operation": REMOTE_OPERATION,
                        "project": PROJECT, "library_file_id": old["library_file_id"], "apk_sha256": sha,
                        "apk_size_bytes": old["bytes"], "provenance_sha256": old["provenance_sha256"],
                        "retained_successors": [{"sha256": e["sha256"], "bytes": e["bytes"],
                                                 "library_file_id": e.get("library_file_id"),
                                                 "provenance_sha256": e["provenance_sha256"]} for e in retained],
                        "guards": list(REMOTE_GUARDS),
                        "remote_deleted": False}
                if not any(p.get("library_file_id") == old["library_file_id"] for p in self.state["remote_delete_plan"]):
                    self.state["remote_delete_plan"].append(plan)
            self.state["entries"] = [e for e in self.state["entries"] if e["sha256"] != sha]
            self.state["pending_evictions"].remove(sha)
            self._save()
        self._check_state()
        return self.result("retention_complete_local")

    def result(self, status: str) -> dict:
        return {"schema": SCHEMA, "project": PROJECT, "status": status, "keep": KEEP,
                "scope": "managed_local_apk_store", "global_storage_limit_verified": False,
                "retained": self._ordered(), "pending_transaction": self.state["transaction"] is not None,
                "pending_local_evictions": self.state["pending_evictions"],
                "remote_delete_plan": self.state["remote_delete_plan"],
                "remote_rotation_complete": False if self.state["remote_delete_plan"] else None,
                "remote_deletion_performed_by_this_tool": False,
                "remote_scope": "Only concrete attested Library file IDs; arbitrary HTTPS sources are never deletion targets",
                "product_release_approved": False}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["init", "add", "recover", "status"])
    parser.add_argument("--store", required=True, type=Path)
    parser.add_argument("--apk", type=Path)
    parser.add_argument("--build-report", type=Path)
    parser.add_argument("--validation-report", type=Path)
    parser.add_argument("--apksigner", type=Path)
    parser.add_argument("--download-url")
    parser.add_argument("--library-attestation", type=Path)
    parser.add_argument("--library-returned-file", type=Path)
    parser.add_argument("--timeout", type=int, default=30)
    args = parser.parse_args()
    try:
        with Store(args.store, initialize=args.command == "init") as store:
            if args.command == "add":
                require(all([args.apk, args.build_report, args.validation_report, args.apksigner]), "add requires APK, full build/validation reports and apksigner")
                result = store.add(args.apk, args.build_report, args.validation_report, args.apksigner,
                                   url=args.download_url, library_receipt=args.library_attestation,
                                   returned_file=args.library_returned_file, timeout=args.timeout)
            elif args.command == "recover":
                result = store.recover()
            else:
                result = store.result("initialized" if args.command == "init" else "status")
        print(json.dumps(result, ensure_ascii=False, indent=2))
        return 0
    except (RetentionError, SigningIdentityError, OSError, ValueError, KeyError, TypeError) as error:
        # URLs may contain transient delivery tokens; never dump request errors.
        print("APK_RETENTION_FAIL: " + (str(error) if isinstance(error, (RetentionError, SigningIdentityError)) else type(error).__name__), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
