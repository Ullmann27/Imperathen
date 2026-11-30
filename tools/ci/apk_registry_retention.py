#!/usr/bin/env python3
"""Guarded five-version retention for one IMPERATHEN GitLab QA package.

Only project 89577832 / generic package imperathen-qa-apk is writable.
Only the exact manifested APK file may be deleted. Original receipts and their
immutable manifest stay in the original package. No package DELETE or PUT exists.
"""
from __future__ import annotations

import argparse
import importlib.util
from contextlib import contextmanager
import fcntl
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import ssl
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import uuid

sys.path.insert(0, str(Path(__file__).resolve().parent))
_local_spec = importlib.util.spec_from_file_location("_imperathen_local_apk_retention", Path(__file__).with_name("apk_retention.py"))
local = importlib.util.module_from_spec(_local_spec)
_local_spec.loader.exec_module(local)
from android_signing_identity import normalize_certificate_sha256

PROJECT_ID = 89577832
PACKAGE = "imperathen-qa-apk"
REPOSITORY = "Ullmann27/Imperathen"
API = "https://gitlab.com/api/v4"
BASE = API + "/projects/" + str(PROJECT_ID)
MANIFEST = "REGISTRY_MANIFEST.json"
SCHEMA = "imperathen.qa-registry-retention/v1"
MANIFEST_SCHEMA = "imperathen.qa-generic-package/v1"
RECEIPT_SCHEMA = "imperathen.qa-registry-receipt/v1"
KEEP = 5
SHA1 = re.compile(r"[0-9a-f]{40}\Z")
VERSION = re.compile(r"([0-9a-f]{40})-([1-9][0-9]*)\Z")
FILENAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,190}\Z")
MAX_JSON = 32 * 1024 * 1024
MAX_APK = 2 * 1024 * 1024 * 1024
STATUSES = ("default", "hidden", "processing", "error", "pending_destruction", "deprecated")
ROLES = {"apk", "build_report", "validation_report", "delivery_status",
         "signer_report", "checksums", "source_publication"}


class RegistryError(local.RetentionError):
    def __init__(self, message: str, *, category: str = "validation", http_status: int | None = None):
        super().__init__(message)
        self.category = category
        self.http_status = http_status


def require(condition: bool, message: str) -> None:
    if not condition:
        raise RegistryError(message)


def positive(value: object) -> bool:
    return type(value) is int and value > 0


def sha256(value: object) -> bool:
    return isinstance(value, str) and local.HEX.fullmatch(value) is not None


def parse_json(raw: bytes):
    require(len(raw) <= MAX_JSON, "JSON response exceeds the bounded report size")
    def unique(pairs):
        result = {}
        for key, value in pairs:
            require(key not in result, "Duplicate JSON field")
            result[key] = value
        return result
    def nonfinite(unused):
        raise RegistryError("Non-finite JSON number")
    return json.loads(raw, object_pairs_hook=unique, parse_constant=nonfinite)


def file_url(version: str, filename: str) -> str:
    require(isinstance(version, str) and VERSION.fullmatch(version), "Unsafe package version")
    require(isinstance(filename, str) and FILENAME.fullmatch(filename) and ".." not in filename,
            "Unsafe package filename")
    return BASE + "/packages/generic/" + PACKAGE + "/" + version + "/" + filename


def project_id(value: object) -> bool:
    return type(value) in {int, str} and str(value) == str(PROJECT_ID)


def clean_environment(token: str | None, source: dict[str, str] | None = None) -> dict[str, str]:
    # This dictionary is passed explicitly to every apksigner subprocess.
    # The controller keeps its own environment; no global mutation is needed.
    base = os.environ if source is None else source
    require(hasattr(base, "items") and all(isinstance(k, str) and isinstance(v, str) for k, v in base.items()),
            "Signer environment must contain string keys and values")
    secrets = {value for name, value in os.environ.items()
               if name in {"CI_JOB_TOKEN", "CI_REGISTRY_PASSWORD", "CI_DEPENDENCY_PROXY_PASSWORD"} and value}
    if token:
        secrets.add(token)
    secrets.update(value for name, value in base.items()
                   if name in {"CI_JOB_TOKEN", "CI_REGISTRY_PASSWORD", "CI_DEPENDENCY_PROXY_PASSWORD"} and value)
    return {name: value for name, value in base.items()
            if name not in {"CI_JOB_TOKEN", "CI_REGISTRY_PASSWORD", "CI_DEPENDENCY_PROXY_PASSWORD"}
            and not any(secret in value for secret in secrets)}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class Client:
    def __init__(self, token: str | None, *, timeout: int = 120):
        require(0 < timeout <= 300, "HTTP timeout must be between 1 and 300 seconds")
        self.token, self.timeout = token, timeout
        self.opener = urllib.request.build_opener(NoRedirect(),
            urllib.request.HTTPSHandler(context=ssl.create_default_context()))

    @contextmanager
    def response(self, url: str, *, method: str = "GET", authenticated: bool = True,
                 redirects: bool = False, missing: bool = False):
        canonical = url
        require(method in {"GET", "DELETE"}, "Unsupported registry operation")
        if method == "DELETE":
            require(re.fullmatch(re.escape(BASE) + r"/packages/[1-9][0-9]*/package_files/[1-9][0-9]*", url) is not None,
                    "DELETE target is outside the fixed individual-package-file endpoint")
        for hop in range(4):
            local.https_url(url)
            headers = {"Accept-Encoding": "identity", "User-Agent": "IMPERATHEN-QA-retention/1"}
            if authenticated and self.token:
                require(url.startswith(API + "/"), "Job token must never leave the GitLab API origin")
                headers["JOB-TOKEN"] = self.token
            request = urllib.request.Request(url, headers=headers, method=method)
            try:
                response = self.opener.open(request, timeout=self.timeout)
            except urllib.error.HTTPError as error:
                if error.code in {301, 302, 303, 307, 308} and redirects and method == "GET" and hop < 3:
                    location = error.headers.get("Location")
                    error.close()
                    require(isinstance(location, str), "Download redirect has no destination")
                    url = urllib.parse.urljoin(url, location)
                    local.https_url(url)
                    # All redirects, even same-host ones, shed the job token.
                    authenticated = False
                    continue
                if missing and error.code == 404:
                    response = error
                else:
                    code = error.code
                    error.close()
                    raise RegistryError("Registry HTTP request was rejected (" + str(code) + ")",
                                        category="permissions" if code in {401, 403} else "http",
                                        http_status=code) from None
            except (OSError, urllib.error.URLError) as error:
                raise RegistryError("Registry transport did not complete", category="transport") from None
            try:
                yield response
            finally:
                response.close()
            return
        raise RegistryError("Download redirect limit exceeded", category="transport")

    def json(self, url: str, *, authenticated: bool = True, missing: bool = False):
        with self.response(url, authenticated=authenticated, missing=missing) as response:
            if response.status == 404:
                return None, dict(response.headers)
            require(response.status == 200 and response.headers.get("Content-Range") is None,
                    "Incomplete metadata response")
            raw = response.read(MAX_JSON + 1)
            return parse_json(raw), dict(response.headers)

    def pages(self, endpoint: str, parameters: dict | None = None, *, page_size: int = 100) -> list[dict]:
        require(type(page_size) is int and 1 <= page_size <= 100, "Invalid metadata page size")
        result, seen = [], set()
        for page in range(1, 101):
            query = urllib.parse.urlencode({**(parameters or {}), "per_page": page_size, "page": page})
            values, headers = self.json(endpoint + "?" + query)
            require(isinstance(values, list) and all(isinstance(v, dict) for v in values), "Malformed paginated metadata")
            for value in values:
                identifier = value.get("id")
                require(positive(identifier) and identifier not in seen, "Repeated or invalid pagination identity")
                seen.add(identifier)
                result.append(value)
            following = headers.get("X-Next-Page") or headers.get("x-next-page")
            if following:
                require(str(following) == str(page + 1), "Nonsequential pagination is not accepted")
            elif len(values) < page_size:
                return result
        raise RegistryError("Registry pagination is incomplete")

    def packages(self) -> dict[int, dict]:
        result = {}
        for status in STATUSES:
            rows = self.pages(BASE + "/packages",
                              {"package_type": "generic", "package_name": PACKAGE, "status": status})
            for row in rows:
                # GitLab documents package_name as a fuzzy filter.
                if row.get("name") != PACKAGE:
                    continue
                require(row.get("package_type") == "generic", "Owned namespace returned an unexpected package type")
                require(row["id"] not in result, "Package status changed during inventory")
                require(row.get("status", status) == status, "Provider ignored the requested package status")
                result[row["id"]] = {**row, "observed_status": status}
        return result

    def package(self, package_id: int, *, missing: bool = False):
        require(positive(package_id), "Invalid package ID")
        value, _ = self.json(BASE + "/packages/" + str(package_id), missing=missing)
        return value

    def files(self, package_id: int) -> list[dict]:
        require(positive(package_id), "Invalid package ID")
        return self.pages(BASE + "/packages/" + str(package_id) + "/package_files")

    def pipelines(self, package_id: int) -> list[dict]:
        require(positive(package_id), "Invalid package ID")
        # Unlike package/file listings this GitLab endpoint caps per_page at
        # 20. A larger value is rejected before provenance can be checked.
        return self.pages(BASE + "/packages/" + str(package_id) + "/pipelines", page_size=20)

    def current_job(self) -> dict:
        if not self.token:
            raise RegistryError("Applying remote retention requires the current CI_JOB_TOKEN", category="permissions")
        value, _ = self.json(API + "/job")
        return value

    def canonical_tree(self, commit: str) -> str:
        require(isinstance(commit, str) and SHA1.fullmatch(commit), "Invalid canonical source commit")
        value, _ = self.json("https://api.github.com/repos/" + REPOSITORY + "/git/commits/" + commit,
                             authenticated=False)
        require(isinstance(value, dict) and value.get("sha") == commit and isinstance(value.get("tree"), dict),
                "GitHub did not confirm the canonical commit")
        tree = value["tree"].get("sha")
        require(isinstance(tree, str) and SHA1.fullmatch(tree), "GitHub commit tree is missing")
        return tree

    def source_hash(self, commit: str, path: str) -> str:
        require(isinstance(commit, str) and SHA1.fullmatch(commit), "Unsafe source commit")
        require(isinstance(path, str) and not PurePosixPath(path).is_absolute()
                and ".." not in PurePosixPath(path).parts and "\\" not in path
                and all(re.fullmatch(r"[A-Za-z0-9_.-]+", part) for part in path.split("/")), "Unsafe source workflow path")
        url = "https://raw.githubusercontent.com/" + REPOSITORY + "/" + commit + "/" + path
        with self.response(url, authenticated=False) as response:
            require(response.status == 200, "Canonical workflow read failed")
            raw = response.read(MAX_JSON + 1)
            require(len(raw) <= MAX_JSON, "Workflow is unexpectedly large")
            return local.digest(raw)

    def download(self, version: str, record: dict, destination: Path) -> dict:
        filename, size, checksum = record["filename"], record["bytes"], record["sha256"]
        require(positive(size) and sha256(checksum), "Invalid download identity")
        require(size <= (MAX_APK if filename.endswith(".apk") else MAX_JSON), "Artifact exceeds the explicit readback bound")
        observed, digest = 0, hashlib.sha256()
        url = file_url(version, filename)
        with self.response(url, redirects=True) as response:
            require(response.status == 200 and response.headers.get("Content-Range") is None,
                    "Complete successful download required")
            with destination.open("xb") as output:
                while block := response.read(1024 * 1024):
                    observed += len(block)
                    require(observed <= size, "Download exceeded its pinned byte count")
                    digest.update(block)
                    output.write(block)
                output.flush()
                os.fsync(output.fileno())
        require(observed == size and digest.hexdigest() == checksum, "Full registry download bytes differ")
        return {"download_url": url, "sha256": checksum, "bytes": observed,
                "complete_readback": True, "verified_utc": local.now()}

    def file_absent(self, version: str, filename: str) -> bool:
        with self.response(file_url(version, filename), redirects=True, missing=True) as response:
            return response.status == 404

    def delete_apk(self, package_id: int, *, expected: dict, files: dict,
                   manifest: dict, apk: dict) -> int:
        require(positive(package_id), "Invalid package ID")
        actual = self.package(package_id)
        require(isinstance(actual, dict) and actual.get("id") == package_id and actual.get("name") == PACKAGE
                and actual.get("package_type") == "generic" and actual.get("version") == expected.get("version")
                and actual.get("created_at") == expected.get("created_at")
                and actual.get("status", "default") == "default"
                and VERSION.fullmatch(str(actual.get("version", ""))) is not None, "Last DELETE scope check failed")
        require(catalog(self.files(package_id), package_id) == files and MANIFEST in files,
                "Last DELETE file-identity check failed")
        roles = manifest_contract(manifest, actual, files)
        require(apk == roles["apk"] and positive(apk.get("file_id")),
                "DELETE must identify the exact manifested APK file, never a receipt")
        endpoint = BASE + "/packages/" + str(package_id) + "/package_files/" + str(apk["file_id"])
        with self.response(endpoint, method="DELETE", missing=True) as response:
            return response.status


def catalog(rows: list[dict], package_id: int) -> dict[str, dict]:
    result, ids = {}, set()
    for row in rows:
        require(isinstance(row, dict) and row.get("package_id") == package_id, "Package file belongs to another package")
        name, identifier = row.get("file_name"), row.get("id")
        require(isinstance(name, str) and FILENAME.fullmatch(name) and ".." not in name, "Unsafe package file name")
        require(positive(identifier) and identifier not in ids and name not in result, "Duplicate registry file ID or name")
        require(positive(row.get("size")) and sha256(row.get("file_sha256")), "Registry file has no exact hash and size")
        result[name] = {"filename": name, "file_id": identifier, "bytes": row["size"], "sha256": row["file_sha256"]}
        ids.add(identifier)
    return result


def manifest_contract(value: dict, package: dict, files: dict[str, dict], *,
                      allow_retired: bool = False) -> dict[str, dict]:
    require(isinstance(value, dict) and value.get("schema") == MANIFEST_SCHEMA and value.get("schema_version") == 1,
            "Missing owned immutable manifest schema")
    require(project_id(value.get("project_id")) and value.get("repository") == REPOSITORY
            and value.get("package_name") == PACKAGE, "Manifest belongs to another project or package")
    version = value.get("package_version")
    match = VERSION.fullmatch(version) if isinstance(version, str) else None
    require(match is not None and package.get("version") == version, "Unsafe or inconsistent owned version")
    for key in ("source_commit", "source_tree", "ci_control_commit", "ci_control_tree"):
        require(isinstance(value.get(key), str) and SHA1.fullmatch(value[key]), "Exact manifest source identities are required")
    require(value["source_commit"] == match[1] and isinstance(value.get("job_id"), str) and value["job_id"] == match[2]
            and isinstance(value.get("pipeline_id"), str) and re.fullmatch(r"[1-9][0-9]*", value["pipeline_id"]), "Version, source commit and CI job do not agree")
    require(value.get("recipe") == "playable-snapshot" and value.get("package") == "at.heinz.imperathen.qa"
            and value.get("release_approved") is False and value.get("same_commit_dual_platform_acceptance") is False,
            "Only the explicitly owned QA snapshot recipe is managed")
    require(sha256(value.get("workflow_sha256")) and value.get("workflow") == ".github/workflows/fold7-playable-snapshot.yml"
            and value.get("complete_readback") is True, "Missing exact completed workflow publication")
    certs = value.get("signer_certificates_sha256")
    require(isinstance(certs, list) and certs and all(sha256(c) for c in certs)
            and len(set(certs)) == len(certs), "Missing exact APK signing certificate identities")
    roles = {}
    entries = value.get("files")
    require(isinstance(entries, list) and len(entries) == len(ROLES), "Owned package must contain exactly seven payloads")
    for entry in entries:
        require(isinstance(entry, dict) and entry.get("role") in ROLES and entry["role"] not in roles,
                "Missing or repeated payload role")
        name = entry.get("filename")
        require(isinstance(name, str) and FILENAME.fullmatch(name) and ".." not in name and name != MANIFEST
                and positive(entry.get("bytes")) and sha256(entry.get("sha256")), "Invalid manifested file identity")
        if name in files:
            require(entry["bytes"] == files[name]["bytes"] and entry["sha256"] == files[name]["sha256"],
                    "Manifest file differs from actual registry metadata")
            roles[entry["role"]] = files[name]
        else:
            require(allow_retired and entry["role"] == "apk", "Manifested receipt or active APK is missing")
            # Historical identity only: no missing file ID or fresh signer result is invented.
            roles["apk"] = {key: entry[key] for key in ("filename", "bytes", "sha256")}
    require(set(roles) == ROLES and len({r["filename"] for r in roles.values()}) == len(ROLES),
            "Owned payload closure is incomplete")
    expected_names = {MANIFEST} | {r["filename"] for r in roles.values()}
    if allow_retired and roles["apk"]["filename"] not in files:
        expected_names.remove(roles["apk"]["filename"])
    require(set(files) == expected_names, "Extra, foreign or unmanifested files block APK retirement")
    apk = value.get("apk")
    require(isinstance(apk, dict) and apk.get("filename") == roles["apk"]["filename"]
            and apk.get("sha256") == roles["apk"]["sha256"] and apk.get("bytes") == roles["apk"]["bytes"]
            and apk["filename"].endswith(".apk"), "APK and manifest roles differ")
    fixed = {"build_report": Path(apk["filename"]).with_suffix(".build.json").name,
             "validation_report": Path(apk["filename"]).with_suffix(".validation.json").name,
             "delivery_status": "DELIVERY_STATUS.json", "signer_report": "certificate-proof.txt",
             "checksums": "SHA256SUMS.txt", "source_publication": "PUBLICATION.json"}
    require(all(roles[role]["filename"] == name for role, name in fixed.items()), "Unrecognized package payload filename")
    return roles


def public_receipts(manifest: dict, roles: dict, directory: Path, build: dict, *,
                    fresh_signing_identity: dict | None) -> dict:
    require(build["source_commit"] == manifest["source_commit"] and build["package"] == manifest["package"],
            "APK build receipt belongs to another source or package")
    if fresh_signing_identity is not None:
        require(fresh_signing_identity["signer_certificates_sha256"] == manifest["signer_certificates_sha256"],
                "Actual APK certificate differs from registry ownership manifest")
    publication, _ = local.read_json(directory / roles["source_publication"]["filename"])
    delivery, _ = local.read_json(directory / roles["delivery_status"]["filename"])
    require(project_id(publication.get("project_id")) and publication.get("repository") == REPOSITORY
            and publication.get("provider") == "gitlab" and publication.get("release_approved") is False
            and publication.get("same_commit_dual_platform_acceptance") is False,
            "Publication receipt belongs to another project")
    mapping = {"product_source_commit": "source_commit", "product_source_tree": "source_tree",
               "ci_control_commit": "ci_control_commit", "ci_control_tree": "ci_control_tree",
               "pipeline_id": "pipeline_id", "job_id": "job_id", "recipe": "recipe",
               "workflow_sha256": "workflow_sha256"}
    require(all(publication.get(key) == manifest[value] for key, value in mapping.items()), "Source/CI publication binding differs")
    require(publication.get("workflow") == manifest["workflow"], "Actual workflow path differs from its immutable manifest")
    candidate = publication.get("candidate", {})
    require(isinstance(candidate, dict) and candidate.get("sha256") == manifest["apk"]["sha256"]
            and candidate.get("bytes") == manifest["apk"]["bytes"]
            and candidate.get("build_receipt_sha256") == roles["build_report"]["sha256"]
            and candidate.get("signer_certificates_sha256") == manifest["signer_certificates_sha256"]
            and candidate.get("package") == manifest["package"] and candidate.get("recipe") == manifest["recipe"]
            and candidate.get("release_approved") is False and candidate.get("same_commit_dual_platform_acceptance") is False,
            "Publication candidate does not bind the complete built APK")
    expected = {roles[role]["filename"]: roles[role] for role in
                ("build_report", "validation_report", "delivery_status", "signer_report", "checksums")}
    observed = {}
    for item in publication.get("receipts", []):
        require(isinstance(item, dict) and isinstance(item.get("file"), str), "Malformed publication receipt inventory")
        name = Path(item["file"]).name
        if name in expected:
            require(name not in observed and item.get("sha256") == expected[name]["sha256"]
                    and item.get("bytes") == expected[name]["bytes"], "Complete publication receipt bytes differ")
            observed[name] = item
    require(set(observed) == set(expected), "Publication omitted a complete required receipt")
    job = publication.get("gitlab_job_api_readback", {})
    require(isinstance(job, dict) and job.get("endpoint") == API + "/job" and job.get("id") == int(manifest["job_id"])
            and project_id(job.get("project_id")) and job.get("pipeline_id") == int(manifest["pipeline_id"])
            and job.get("commit_id") == manifest["ci_control_commit"], "Original CI job receipt is missing or inconsistent")
    require(delivery.get("source_commit") == manifest["source_commit"]
            and delivery.get("package") == manifest["package"]
            and delivery.get("release_approved") is False
            and delivery.get("same_commit_dual_platform_acceptance") is False
            and delivery.get("original_app_preserved") is True, "Delivery status lost the QA boundaries")
    proof_text = (directory / roles["signer_report"]["filename"]).read_text(encoding="utf-8")
    reported = re.findall(r"^Signer #([1-9][0-9]*) certificate SHA-256 digest:\s*([^\r\n]+)$", proof_text, re.MULTILINE)
    require(sorted(int(index) for index, _ in reported) == list(range(1, len(reported) + 1)) and reported,
            "Original non-verbose certificate report is incomplete")
    certs = sorted(normalize_certificate_sha256(value) for _, value in reported)
    require(certs == sorted(manifest["signer_certificates_sha256"]), "Original certificate report differs from verified APK")
    checksum_text = (directory / roles["checksums"]["filename"]).read_text(encoding="utf-8")
    matches = []
    for line in checksum_text.splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})\s+\*?(.+)", line)
        if match and Path(match[2]).name == manifest["apk"]["filename"]:
            matches.append(match[1])
    require(matches == [manifest["apk"]["sha256"]], "Original checksum report does not uniquely identify the APK")
    return publication


def archived_reports(manifest: dict, roles: dict, directory: Path) -> dict:
    """Check preserved original records without claiming a fresh absent-APK check."""
    build, _ = local.read_json(directory / roles["build_report"]["filename"])
    validation, _ = local.read_json(directory / roles["validation_report"]["filename"])
    apk = roles["apk"]
    require(build.get("status") in {"verified_debug_apk", "verified_test_snapshot_apk"}
            and build.get("apk") == apk["filename"] and build.get("apk_sha256") == apk["sha256"]
            and type(build.get("apk_size_bytes")) is int and build["apk_size_bytes"] == apk["bytes"]
            and build.get("validation_report") == roles["validation_report"]["filename"],
            "Preserved build receipt does not bind the retired APK")
    local.timestamp(build.get("created_utc"))
    signing = build.get("signing_identity", {})
    require(isinstance(signing, dict) and signing.get("status") == "verified"
            and signing.get("apk_sha256") == apk["sha256"]
            and signing.get("signer_certificates_sha256") == manifest["signer_certificates_sha256"],
            "Preserved signing receipt does not bind the retired APK")
    observed = validation.get("apk", {})
    compiled = validation.get("manifest", {})
    require(validation.get("schema_version") == 1 and validation.get("overall_status") == "pass"
            and validation.get("passed") is True and isinstance(observed, dict)
            and observed.get("sha256") == apk["sha256"] and type(observed.get("size_bytes")) is int
            and observed["size_bytes"] == apk["bytes"] and isinstance(compiled, dict)
            and compiled.get("package") == manifest["package"]
            and validation.get("expected_package") == manifest["package"]
            and validation.get("expected_abi") == build.get("abi"),
            "Preserved validation receipt does not bind the retired APK")
    return build


class VerifiedPackage:
    def __init__(self, metadata: dict, files: dict, manifest: dict, roles: dict,
                 build_created_utc: str, readbacks: list, fresh_signing_identity: dict | None):
        self.metadata, self.files, self.manifest, self.roles = metadata, files, manifest, roles
        self.build_created_utc, self.readbacks = build_created_utc, readbacks
        self.fresh_signing_identity = fresh_signing_identity

    @property
    def identifier(self) -> int:
        return self.metadata["id"]

    @property
    def version(self) -> str:
        return self.metadata["version"]

    @property
    def retired(self) -> bool:
        return self.roles["apk"]["filename"] not in self.files

    def rank(self):
        return (local.timestamp(self.build_created_utc),
                local.timestamp(self.metadata["created_at"]), self.identifier)

    def summary(self) -> dict:
        return {"package_id": self.identifier, "version": self.version,
                "source_commit": self.manifest["source_commit"], "source_tree": self.manifest["source_tree"],
                "ci_control_commit": self.manifest["ci_control_commit"], "ci_control_tree": self.manifest["ci_control_tree"],
                "pipeline_id": self.manifest["pipeline_id"], "job_id": self.manifest["job_id"],
                "manifest": self.files[MANIFEST], "apk": self.roles["apk"],
                "created_utc": self.build_created_utc, "package_created_at": self.metadata["created_at"],
                "signer_certificates_sha256": self.manifest["signer_certificates_sha256"],
                "apk_state": "retired" if self.retired else "available",
                "signature_verification_scope": ("original_preserved_receipts_only_apk_absent" if self.retired
                                                  else "fresh_complete_apk_signature"),
                "evidence_readback_complete": True,
                "file_catalog_sha256": local.digest(local.encoded(self.files)),
                "readbacks": self.readbacks, "source_tree_verified_by": "GitHub Git commit API",
                "ci_commit_verified_by": "GitLab package pipelines API",
                "ci_tree_scope": "Exact recorded publication value; pipeline API does not expose the CI tree",
                "job_scope": "Original GET /job receipt, version binding and independently checked pipeline",
                "release_approved": False}


def inventory_key(inventory: dict[int, dict]) -> dict:
    return {identifier: {key: row.get(key) for key in
                        ("id", "name", "version", "package_type", "created_at", "observed_status")}
            for identifier, row in inventory.items()}


class Audit:
    def __init__(self, client: Client, apksigner: Path, token: str | None,
                 signer_environment: dict[str, str] | None = None):
        self.client, self.apksigner = client, apksigner
        self.environment = clean_environment(token, signer_environment)
        self.trees, self.workflows = {}, {}

    def package_identity(self, metadata: dict, expected: dict) -> None:
        require(isinstance(metadata, dict) and metadata.get("id") == expected["id"]
                and metadata.get("name") == PACKAGE and metadata.get("package_type") == "generic"
                and metadata.get("version") == expected["version"]
                and metadata.get("created_at") == expected["created_at"]
                and metadata.get("status", "default") == "default", "Package identity or publication state changed")
        local.timestamp(metadata["created_at"])

    def ci_binding(self, manifest: dict, package_id: int) -> None:
        rows = self.client.pipelines(package_id)
        require(any(row.get("id") == int(manifest["pipeline_id"]) and row.get("sha") == manifest["ci_control_commit"]
                    and project_id(row.get("project_id")) for row in rows),
                "GitLab package pipeline does not confirm the recorded CI control commit")

    def verify(self, row: dict, *, known_files: dict | None = None) -> VerifiedPackage:
        metadata = self.client.package(row["id"])
        self.package_identity(metadata, row)
        files = known_files if known_files is not None else catalog(self.client.files(row["id"]), row["id"])
        require(MANIFEST in files, "Complete immutable ownership manifest is absent")
        require(files[MANIFEST]["bytes"] <= MAX_JSON, "Ownership manifest is unexpectedly large")
        with tempfile.TemporaryDirectory(prefix="imperathen-owned-apk-readback-") as temp:
            directory = Path(temp)
            readbacks = [self.client.download(row["version"], files[MANIFEST], directory / MANIFEST)]
            manifest = parse_json((directory / MANIFEST).read_bytes())
            roles = manifest_contract(manifest, metadata, files, allow_retired=True)
            for record in roles.values():
                if record["filename"] in files:
                    readbacks.append(self.client.download(row["version"], record, directory / record["filename"]))
            apk = roles["apk"]
            if apk["filename"] in files:
                verification = local.verify_reports(
                    directory / apk["filename"], directory / roles["build_report"]["filename"],
                    directory / roles["validation_report"]["filename"], apk["sha256"], apk["bytes"],
                    self.apksigner, signer_environment=self.environment)
                build, signing = verification["build_report"], verification["fresh_signing_identity"]
            else:
                require(self.client.file_absent(row["version"], apk["filename"]),
                        "Retired APK is still downloadable despite missing file metadata")
                build, signing = archived_reports(manifest, roles, directory), None
            publication = public_receipts(manifest, roles, directory, build, fresh_signing_identity=signing)
            commit = manifest["source_commit"]
            if commit not in self.trees:
                self.trees[commit] = self.client.canonical_tree(commit)
            require(self.trees[commit] == manifest["source_tree"], "Canonical GitHub tree differs from the published source")
            key = (commit, publication["workflow"])
            if key not in self.workflows:
                self.workflows[key] = self.client.source_hash(*key)
            require(self.workflows[key] == manifest["workflow_sha256"], "Actual canonical workflow bytes differ")
            self.ci_binding(manifest, row["id"])
            verified = VerifiedPackage(metadata, files, manifest, roles, build["created_utc"], readbacks, signing)
        self.recheck(verified)
        return verified

    def recheck(self, verified: VerifiedPackage) -> None:
        self.package_identity(self.client.package(verified.identifier), verified.metadata)
        require(catalog(self.client.files(verified.identifier), verified.identifier) == verified.files,
                "Package file IDs, names, sizes or hashes changed after full readback")
        self.ci_binding(verified.manifest, verified.identifier)
        if verified.retired:
            require(self.client.file_absent(verified.version, verified.roles["apk"]["filename"]),
                    "Retired APK became readable again")


class Journal:
    """Only the explicitly requested small result file is replaced; no APK cleanup."""
    def __init__(self, path: Path):
        self.path = path

    def __enter__(self):
        require(self.path.suffix == ".json", "A dedicated JSON retention report path is required")
        local.path_parts(self.path)
        self.directory = local.directory(self.path.parent)
        self.fd = self.directory.__enter__()
        self.lock_fd = None
        try:
            if self.path.name in os.listdir(self.fd):
                previous, _ = local.read_json(self.path)
                require(previous.get("schema") == SCHEMA and previous.get("project_id") == PROJECT_ID
                        and previous.get("package_name") == PACKAGE, "Report path contains unrelated data")
            name = "." + self.path.name + ".lock"
            self.lock_fd = os.open(name, os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600, dir_fd=self.fd)
            local.regular(self.lock_fd, exclusive_link=True)
            try:
                fcntl.flock(self.lock_fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                raise RegistryError("Another controller is writing this retention journal", category="concurrency") from None
            return self
        except BaseException:
            self.__exit__(*sys.exc_info())
            raise

    def __exit__(self, *unused):
        if self.lock_fd is not None:
            os.close(self.lock_fd)
        self.directory.__exit__(*unused)

    def save(self, value: dict) -> None:
        # Explicit JSON path, no traversal/alias targets and same-directory atomic commit.
        if self.path.name in os.listdir(self.fd):
            with local.source_file(self.path) as existing:
                local.regular(existing, exclusive_link=True)
        data = local.encoded(value)
        require(len(data) <= MAX_JSON, "Retention journal unexpectedly large")
        temporary = ".registry-" + uuid.uuid4().hex + ".tmp"
        fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=self.fd)
        try:
            with os.fdopen(fd, "wb") as stream:
                stream.write(data)
                stream.flush()
                os.fsync(stream.fileno())
            os.replace(temporary, self.path.name, src_dir_fd=self.fd, dst_dir_fd=self.fd)
            os.fsync(self.fd)
        finally:
            try:
                os.unlink(temporary, dir_fd=self.fd)
            except FileNotFoundError:
                pass


def check_receipt(receipt: dict) -> int:
    require(receipt.get("schema") == RECEIPT_SCHEMA and project_id(receipt.get("project_id"))
            and receipt.get("package_name") == PACKAGE and receipt.get("complete_readback") is True,
            "A successful fixed-project upload and complete readback receipt is required")
    require(positive(receipt.get("package_id")) and isinstance(receipt.get("package_version"), str)
            and VERSION.fullmatch(receipt["package_version"]), "Receipt has no exact package identity")
    manifest = receipt.get("manifest", {})
    require(isinstance(manifest, dict) and manifest.get("filename") == MANIFEST and sha256(manifest.get("sha256"))
            and positive(manifest.get("bytes")), "Receipt does not bind its immutable manifest")
    require(isinstance(receipt.get("files"), list), "Receipt lacks exact registry file IDs")
    return receipt["package_id"]


def bind_receipt(receipt: dict, current: VerifiedPackage) -> None:
    require(current.version == receipt["package_version"]
            and all(receipt["manifest"].get(key) == current.files[MANIFEST][key] for key in ("filename", "sha256", "bytes")),
            "Successful upload receipt and actual immutable manifest differ")
    actual, names, ids = {}, set(), set()
    for item in receipt["files"]:
        require(isinstance(item, dict), "Invalid upload receipt file")
        name, identifier = item.get("filename"), item.get("file_id")
        require(isinstance(name, str) and name not in names and positive(identifier) and identifier not in ids,
                "Repeated or invalid upload receipt file ID/name")
        require(item.get("download_url") == file_url(current.version, name), "Receipt download endpoint is not canonical")
        actual[name] = {key: item.get(key) for key in ("filename", "file_id", "bytes", "sha256")}
        names.add(name)
        ids.add(identifier)
    if current.retired:
        apk = actual.pop(current.roles["apk"]["filename"], None)
        require(isinstance(apk, dict) and all(apk[key] == current.roles["apk"][key]
                for key in ("filename", "bytes", "sha256")),
                "Historical upload receipt does not identify the exact retired APK")
    require(actual == current.files, "Upload receipt file IDs or bytes differ from actual registry content")


def run(client: Client, receipt: dict, apksigner: Path, token: str | None,
        apply: bool, report: dict, journal: Journal,
        signer_environment: dict[str, str] | None = None) -> dict:
    identifier = check_receipt(receipt)
    report["current_package_id"] = identifier
    if apply:
        job = client.current_job()
        require(isinstance(job, dict) and positive(job.get("id"))
                and isinstance(job.get("pipeline"), dict)
                and project_id(job["pipeline"].get("project_id")), "Current job token does not belong to the fixed project")
        require(isinstance(job.get("commit"), dict) and SHA1.fullmatch(str(job["commit"].get("id", ""))),
                "Current authenticated CI job commit is missing")
        report["executing_job"] = {"id": job["id"], "pipeline_id": job["pipeline"].get("id"),
                                   "project_id": PROJECT_ID, "commit_id": job["commit"]["id"]}
    inventory = client.packages()
    require(identifier in inventory and inventory[identifier]["observed_status"] == "default",
            "The newly published complete package is not available")
    audit = Audit(client, apksigner, token, signer_environment)
    current = audit.verify(inventory[identifier])
    bind_receipt(receipt, current)
    verified = {} if current.retired else {identifier: current}
    retired = {identifier: current} if current.retired else {}
    for candidate_id, row in sorted(inventory.items()):
        if candidate_id == identifier:
            continue
        if row["observed_status"] != "default" or not isinstance(row.get("version"), str) or not VERSION.fullmatch(row["version"]):
            report["untouched"].append({"package_id": candidate_id, "reason": "outside_completed_owned_version_contract"})
            continue
        files = catalog(client.files(candidate_id), candidate_id)
        if MANIFEST not in files:
            report["untouched"].append({"package_id": candidate_id, "reason": "no_complete_ownership_manifest"})
            continue
        # A manifest-bearing package with wrong bytes or extra files is not
        # silently reclassified as a successful candidate. Stop every deletion.
        candidate = audit.verify(row, known_files=files)
        (retired if candidate.retired else verified)[candidate_id] = candidate
    ordered = sorted(verified.values(), key=lambda value: value.rank(), reverse=True)
    # This preserved QA recipe deliberately creates an isolated certificate per run.
    # Every certificate was freshly verified against that version's exact build,
    # manifest and publication; no production-update signing cohort is inferred.
    report["signing_scope"] = "Per-version verified isolated QA certificate; no production-update compatibility"
    retained, excess = ordered[:KEEP], list(reversed(ordered[KEEP:]))
    report.update(status="planned", verified_versions=len(ordered),
                  retained=[item.summary() for item in retained],
                  retired=[item.summary() for item in retired.values()],
                  current_state=("retired" if current.retired else "retained" if current in retained
                                 else "retirement_pending"),
                  deletion_plan=[item.summary() for item in excess])
    require(inventory_key(client.packages()) == inventory_key(inventory), "Package inventory changed during verification")
    journal.save(report)
    if not apply:
        report["rotation_complete"] = not excess and not report["untouched"]
        report["status"] = "verified_within_limit" if report["rotation_complete"] else "planned"
        return report
    require(not current.retired or not excess, "A retired upload receipt cannot authorize further APK removal")
    for victim in excess:
        require(len(retained) == KEEP and all(value.rank() > victim.rank() for value in retained),
                "Five strictly newer fully verified successors are required")
        require(inventory_key(client.packages()) == inventory_key(inventory), "Concurrent publication changed the deletion snapshot")
        for candidate in list(retained) + [victim]:
            audit.recheck(candidate)
        event = {"package_id": victim.identifier, "version": victim.version,
                 "operation": "delete_exact_manifested_apk_file",
                 "manifest_sha256": victim.files[MANIFEST]["sha256"],
                 "file_catalog_sha256": local.digest(local.encoded(victim.files)),
                 "apk": victim.roles["apk"], "source_commit": victim.manifest["source_commit"],
                 "source_tree": victim.manifest["source_tree"],
                 "state": "prepared", "delete_http_status": None, "absence_confirmed": False}
        report["deletion_events"].append(event)
        journal.save(report)  # No DELETE if this durable intent cannot be saved.
        try:
            status = client.delete_apk(victim.identifier, expected=victim.metadata, files=victim.files,
                                       manifest=victim.manifest, apk=victim.roles["apk"])
        except Exception:
            event["state"] = "request_outcome_unknown"
            journal.save(report)
            raise
        event["delete_http_status"] = status
        event["state"] = "delete_responded"
        journal.save(report)
        require(status == 204, "DELETE did not confirm removal; no further deletion is authorized")
        # The original package and all small evidence bytes must remain readable.
        # A package-level 404 is a failure, never successful retention.
        preserved = audit.verify(victim.metadata)
        expected_files = {name: record for name, record in victim.files.items()
                          if name != victim.roles["apk"]["filename"]}
        require(preserved.retired and preserved.files == expected_files and preserved.manifest == victim.manifest,
                "APK removal did not preserve the exact original receipt archive")
        actual = client.packages()
        require(inventory_key(actual) == inventory_key(inventory), "Post-delete inventory differs; completion is not established")
        for successor in retained:
            audit.recheck(successor)
        event.update(state="confirmed_absent", absence_confirmed=True,
                     package_get_http_status=200, apk_get_http_status=404, confirmed_utc=local.now(),
                     package_preserved=True, evidence_readback_complete=True,
                     preserved_files=preserved.files, preserved_readbacks=preserved.readbacks)
        retired[victim.identifier] = preserved
        report["retired"] = [item.summary() for item in retired.values()]
        report["retired_package_ids"].append(victim.identifier)
        report["deleted_apk_file_ids"].append(victim.roles["apk"]["file_id"])
        if victim.identifier == identifier:
            report["current_state"] = "retired"
        journal.save(report)
    require(inventory_key(client.packages()) == inventory_key(inventory), "Final namespace inventory changed")
    for candidate in list(retained) + list(retired.values()):
        audit.recheck(candidate)
    report["verified_versions_remaining"] = len(retained)
    report["retired_versions"] = len(retired)
    report["rotation_complete"] = not report["untouched"]
    report["status"] = "complete" if report["rotation_complete"] else "owned_complete_unmanaged_entries_remain"
    return report


def guard(receipt_path: Path, apksigner: Path, report_path: Path, *,
          apply: bool = False, token: str | None = None,
          signer_environment: dict[str, str] | None = None) -> dict:
    """Run in the controller process; never pass the API token to product/signing subprocesses."""
    token = token if token is not None else os.environ.get("CI_JOB_TOKEN")
    report = {"schema": SCHEMA, "project_id": PROJECT_ID, "package_name": PACKAGE,
              "scope": "only_manifest_bound_imperathen_qa_apk_files_original_receipts_preserved",
              "keep_successful_versions": KEEP, "started_utc": local.now(),
              "apply_requested": bool(apply), "status": "auditing", "rotation_complete": False,
              "global_storage_limit_verified": False, "product_release_approved": False,
              "deleted_package_ids": [], "retired_package_ids": [], "deleted_apk_file_ids": [],
              "deletion_events": [], "deletion_plan": [],
              "current_package_id": None, "current_state": "unverified",
              "retained": [], "retired": [], "untouched": []}
    with Journal(Path(report_path)) as journal:
        journal.save(report)
        try:
            receipt, raw = local.read_json(Path(receipt_path))
            report["upload_receipt_sha256"] = local.digest(raw)
            client = Client(token)
            result = run(client, receipt, Path(apksigner), token, bool(apply), report, journal, signer_environment)
        except (RegistryError, local.RetentionError, local.SigningIdentityError,
                OSError, ValueError, KeyError, TypeError) as error:
            category = error.category if isinstance(error, RegistryError) else "validation"
            report.update(status="blocked_" + category, rotation_complete=False,
                          failure={"category": category,
                                   "http_status": error.http_status if isinstance(error, RegistryError) else None,
                                   "reason": str(error) if isinstance(error, local.RetentionError) else type(error).__name__})
            result = report
        result["finished_utc"] = local.now()
        journal.save(result)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--receipt", required=True, type=Path)
    parser.add_argument("--apksigner", required=True, type=Path)
    parser.add_argument("--report", required=True, type=Path)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    try:
        result = guard(args.receipt, args.apksigner, args.report, apply=args.apply)
        print(json.dumps(result, ensure_ascii=False, indent=2))
        if result["status"].startswith("blocked"):
            return 2
        return 0 if result["rotation_complete"] or not args.apply else 3
    except (RegistryError, local.RetentionError, OSError, ValueError) as error:
        print("APK_REGISTRY_RETENTION_BLOCKED: " +
              (str(error) if isinstance(error, local.RetentionError) else type(error).__name__), file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
