#!/usr/bin/env python3
"""Publish only a verified IMPERATHEN QA candidate to its fixed GitLab package.

Streams PUT and complete GET without copying or buffering an APK. Tokens never
enter URLs, product subprocesses, logs, manifests or object-storage redirects.
The separate retention guard owns every DELETE decision.
"""
from __future__ import annotations

from datetime import datetime, timezone
import hashlib
import http.client
import json
from pathlib import Path
import re
import time
import urllib.parse

PROJECT_ID = "89577832"
REPOSITORY = "Ullmann27/Imperathen"
PACKAGE_NAME = "imperathen-qa-apk"
API_ROOT = "/api/v4/projects/" + PROJECT_ID + "/packages"
ORIGIN = "https://gitlab.com"
MANIFEST_NAME = "REGISTRY_MANIFEST.json"
SHA1 = re.compile(r"[0-9a-f]{40}")
SHA256 = re.compile(r"[0-9a-f]{64}")
IDENTIFIER = re.compile(r"[1-9][0-9]*")
FILENAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,219}")
CHUNK = 1024 * 1024
MAX_RECEIPT = 16 * 1024 * 1024


class RegistryError(ValueError):
    pass


class RegistryStatus(RegistryError):
    def __init__(self, status: int):
        self.status = status
        super().__init__("Registry HTTP status " + str(status))


def require(condition: bool, message: str) -> None:
    if not condition:
        raise RegistryError(message)


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write_json(path: Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".part")
    require(not path.is_symlink() and not temporary.exists() and not temporary.is_symlink(), "Unsafe receipt output path")
    with temporary.open("x", encoding="utf-8") as stream:
        json.dump(value, stream, ensure_ascii=False, sort_keys=True, indent=2)
        stream.write("\n")
    temporary.replace(path)


def regular(directory: Path, filename: str) -> Path:
    require(isinstance(filename, str) and FILENAME.fullmatch(filename) is not None
            and filename not in (".", ".."), "Invalid package filename")
    path = directory / filename
    require(path.is_file() and not path.is_symlink()
            and path.resolve().parent == directory.resolve(), "Package file is missing or escapes its directory")
    return path


def read_json(path: Path) -> dict:
    require(path.stat().st_size <= MAX_RECEIPT, "Receipt exceeds the small-evidence bound")
    value = json.loads(path.read_text(encoding="utf-8"))
    require(isinstance(value, dict), "Receipt must be an object")
    return value


def file_record(path: Path, role: str) -> dict:
    require(path.stat().st_size > 0, "Cannot publish an empty package file")
    if role != "apk":
        require(path.stat().st_size <= MAX_RECEIPT, "Only small evidence files may accompany the APK")
    return {"filename": path.name, "role": role, "bytes": path.stat().st_size, "sha256": digest(path)}


def package_url(version: str, filename: str) -> str:
    require(re.fullmatch(r"[0-9a-f]{40}-[1-9][0-9]*", version) is not None,
            "Package version must bind the full source SHA and actual job ID")
    require(FILENAME.fullmatch(filename) is not None, "Invalid package filename")
    return ORIGIN + API_ROOT + "/generic/" + PACKAGE_NAME + "/" + version + "/" + filename


class RegistryClient:
    def __init__(self, token: str, connection_factory=http.client.HTTPSConnection):
        require(isinstance(token, str) and token and len(token) <= 8192
                and "\r" not in token and "\n" not in token, "The actual GitLab job token is required")
        self._token = token
        self._connect = connection_factory

    @staticmethod
    def _destination(url: str, canonical: str) -> tuple[str, str, bool]:
        parsed = urllib.parse.urlsplit(url)
        host = parsed.hostname or ""
        allowed = (host == "gitlab.com" or host.endswith(".gitlab.com")
                   or host == "storage.googleapis.com" or host.endswith(".storage.googleapis.com")
                   or host.endswith(".amazonaws.com"))
        require(parsed.scheme == "https" and parsed.port in (None, 443) and allowed
                and not parsed.username and not parsed.password and not parsed.fragment,
                "Package redirect left the reviewed HTTPS storage hosts")
        path = urllib.parse.urlunsplit(("", "", parsed.path or "/", parsed.query, ""))
        return host, path, url == canonical

    def json_get(self, path: str) -> tuple[object, str | None]:
        require(path == "/api/v4/job" or path == API_ROOT or path.startswith(API_ROOT + "?")
                or re.fullmatch(re.escape(API_ROOT) + r"/[1-9][0-9]*(/package_files)?(\?[^#]*)?", path) is not None,
                "Metadata request left the fixed IMPERATHEN package API")
        connection = self._connect("gitlab.com", timeout=60)
        try:
            connection.request("GET", path, headers={"JOB-TOKEN": self._token, "Accept": "application/json"})
            response = connection.getresponse()
            if response.status != 200:
                raise RegistryStatus(response.status)
            data = response.read(5 * 1024 * 1024 + 1)
            require(len(data) <= 5 * 1024 * 1024, "Package metadata response is too large")
            return json.loads(data), response.getheader("X-Next-Page")
        finally:
            connection.close()

    def list_all(self, path: str, parameters: dict | None = None) -> list[dict]:
        rows, page = [], 1
        for _ in range(100):
            query = {**(parameters or {}), "per_page": "100", "page": str(page)}
            result, following = self.json_get(path + "?" + urllib.parse.urlencode(query))
            require(isinstance(result, list) and all(isinstance(row, dict) for row in result),
                    "Unexpected paginated package response")
            rows.extend(result)
            if following == "" or (following is None and len(result) < 100):
                return rows
            next_page = page + 1 if following is None else int(following)
            require(next_page == page + 1, "Package pagination is incomplete or looping")
            page = next_page
        raise RegistryError("Package pagination exceeded its bounded inventory")

    def _download(self, url: str, expected: dict, authenticated: bool) -> dict:
        original, current = url, url
        deadline = time.monotonic() + 1800
        for _ in range(6):
            host, path, canonical = self._destination(current, original)
            connection = self._connect(host, timeout=60)
            try:
                headers = {"Accept-Encoding": "identity"}
                if authenticated and canonical:
                    headers["JOB-TOKEN"] = self._token
                connection.request("GET", path, headers=headers)
                response = connection.getresponse()
                if response.status in (301, 302, 303, 307, 308):
                    location = response.getheader("Location")
                    require(isinstance(location, str) and location, "Package redirect has no destination")
                    current = urllib.parse.urljoin(current, location)
                    continue
                if response.status != 200:
                    raise RegistryStatus(response.status)
                length = response.getheader("Content-Length")
                require(length is None or (length.isdigit() and int(length) == expected["bytes"]),
                        "Downloaded package Content-Length differs")
                require(response.getheader("Content-Encoding") in (None, "identity"),
                        "Package download changed its byte encoding")
                count, checksum = 0, hashlib.sha256()
                while chunk := response.read(CHUNK):
                    require(time.monotonic() < deadline, "Package readback deadline exceeded")
                    count += len(chunk)
                    require(count <= expected["bytes"], "Package readback exceeds its verified byte count")
                    checksum.update(chunk)
                require(count == expected["bytes"] and checksum.hexdigest() == expected["sha256"],
                        "Full package GET differs from the verified local bytes")
                return {"method": "full HTTPS GET", "bytes": count, "sha256": checksum.hexdigest(),
                        "verified": True, "access": "gitlab-authenticated" if authenticated else "public"}
            finally:
                connection.close()
        raise RegistryError("Package download exceeded the redirect bound")

    def readback(self, url: str, expected: dict, *, allow_missing: bool = False) -> dict | None:
        try:
            return self._download(url, expected, False)
        except RegistryStatus as error:
            if error.status not in (401, 403, 404):
                raise
        try:
            return self._download(url, expected, True)
        except RegistryStatus as error:
            if allow_missing and error.status == 404:
                return None
            raise

    def put(self, url: str, path: Path, expected: dict) -> None:
        parsed = urllib.parse.urlsplit(url)
        require(parsed.scheme == "https" and parsed.netloc == "gitlab.com"
                and parsed.path.startswith(API_ROOT + "/generic/" + PACKAGE_NAME + "/")
                and not parsed.query and not parsed.fragment, "Upload destination is not the fixed project package")
        before = path.stat()
        require(before.st_size == expected["bytes"] and digest(path) == expected["sha256"],
                "Local bytes changed before package upload")
        connection = self._connect("gitlab.com", timeout=60)
        try:
            connection.putrequest("PUT", parsed.path)
            connection.putheader("JOB-TOKEN", self._token)
            connection.putheader("Content-Type", "application/octet-stream")
            connection.putheader("Content-Length", str(expected["bytes"]))
            connection.endheaders()
            count, checksum = 0, hashlib.sha256()
            deadline = time.monotonic() + 1800
            with path.open("rb") as stream:
                while chunk := stream.read(CHUNK):
                    require(time.monotonic() < deadline, "Package upload deadline exceeded")
                    count += len(chunk)
                    require(count <= expected["bytes"], "Local APK changed during upload")
                    checksum.update(chunk)
                    connection.send(chunk)
            after = path.stat()
            require(count == expected["bytes"] and checksum.hexdigest() == expected["sha256"]
                    and (before.st_dev, before.st_ino, before.st_size, before.st_mtime_ns)
                    == (after.st_dev, after.st_ino, after.st_size, after.st_mtime_ns),
                    "Local package bytes changed during streaming upload")
            response = connection.getresponse()
            require(response.status == 201, "Package PUT did not return 201 Created (status " + str(response.status) + ")")
            require(len(response.read(65537)) <= 65536, "Unexpected package upload response size")
        finally:
            connection.close()

    def assert_unregistered(self, version: str, filename: str) -> None:
        packages = self.list_all(API_ROOT, {"package_type": "generic", "package_name": PACKAGE_NAME,
                                           "package_version": version})
        matches = [row for row in packages if row.get("name") == PACKAGE_NAME and row.get("version") == version
                   and row.get("package_type") == "generic"]
        require(len(matches) <= 1, "Existing package identity is ambiguous")
        if matches:
            package_id = matches[0].get("id")
            require(type(package_id) is int and package_id > 0, "Existing package has an invalid ID")
            files = self.list_all(API_ROOT + "/" + str(package_id) + "/package_files")
            require(all(row.get("file_name") != filename for row in files),
                    "An existing registry filename has unavailable bytes; never overwrite it")
            require(all(row.get("file_name") != MANIFEST_NAME for row in files),
                    "A completed registry version has missing bytes; never resurrect a retired APK or alter its evidence")

    def ensure_file(self, version: str, directory: Path, record: dict) -> dict:
        path = regular(directory, record["filename"])
        url = package_url(version, path.name)
        existing = self.readback(url, record, allow_missing=True)
        if existing is not None:
            return {**record, "download_url": url, "readback": existing, "uploaded": False}
        self.assert_unregistered(version, record["filename"])
        self.put(url, path, record)
        confirmed = self.readback(url, record)
        require(confirmed is not None, "Package disappeared after upload")
        return {**record, "download_url": url, "readback": confirmed, "uploaded": True}


def actual_job(client: RegistryClient, publication: dict) -> dict:
    job, _ = client.json_get("/api/v4/job")
    require(isinstance(job, dict), "GitLab did not return the actual job")
    project_fields = {}
    if isinstance(job.get("project"), dict) and "id" in job["project"]:
        project_fields["project.id"] = job["project"]["id"]
    if isinstance(job.get("pipeline"), dict) and "project_id" in job["pipeline"]:
        project_fields["pipeline.project_id"] = job["pipeline"]["project_id"]
    if "project_id" in job:
        project_fields["project_id"] = job["project_id"]
    require(project_fields and all(type(value) is int and value == int(PROJECT_ID)
                                   for value in project_fields.values()), "Actual job belongs to another project")
    require(type(job.get("id")) is int and str(job["id"]) == publication["job_id"]
            and type(job.get("pipeline", {}).get("id")) is int
            and str(job["pipeline"]["id"]) == publication["pipeline_id"]
            and job.get("commit", {}).get("id") == publication["ci_control_commit"],
            "Job token does not belong to the recorded pipeline/control commit")
    return {"endpoint": ORIGIN + "/api/v4/job", "id": job["id"],
            "project_id": int(PROJECT_ID), "project_id_source_fields": project_fields,
            "pipeline_id": job["pipeline"]["id"], "commit_id": job["commit"]["id"]}


def prepare_manifest(directory: Path, publication: dict) -> dict:
    candidate = publication.get("candidate", {})
    require(publication.get("workflow") == ".github/workflows/fold7-playable-snapshot.yml"
            and isinstance(publication.get("workflow_sha256"), str)
            and SHA256.fullmatch(publication["workflow_sha256"]) is not None, "Missing exact snapshot workflow binding")
    require(directory.is_dir() and not directory.is_symlink(), "Verified publication directory is missing")
    require(publication.get("repository") == REPOSITORY and publication.get("project_id") == PROJECT_ID
            and publication.get("provider") == "gitlab" and publication.get("recipe") == "playable-snapshot"
            and publication.get("release_approved") is False
            and publication.get("same_commit_dual_platform_acceptance") is False,
            "Only the exact isolated IMPERATHEN GitLab candidate may be uploaded")
    for key in ("product_source_commit", "product_source_tree", "ci_control_commit", "ci_control_tree"):
        require(isinstance(publication.get(key), str) and SHA1.fullmatch(publication[key]) is not None,
                "Missing complete source/controller identity")
    for key in ("pipeline_id", "job_id"):
        require(isinstance(publication.get(key), str) and IDENTIFIER.fullmatch(publication[key]) is not None,
                "Missing actual GitLab job/pipeline identity")
    require(candidate.get("recipe") == "playable-snapshot" and candidate.get("release_approved") is False
            and candidate.get("package") == "at.heinz.imperathen.qa"
            and candidate.get("same_commit_dual_platform_acceptance") is False,
            "Candidate has another package or release scope")
    apk_name = Path(candidate["path"]).name
    require(re.fullmatch(r"IMPERATHEN-[A-Za-z0-9._-]+\.apk", apk_name) is not None, "Unexpected QA APK filename")
    apk = regular(directory, apk_name)
    require(type(candidate.get("bytes")) is int and candidate["bytes"] > 0
            and candidate["bytes"] == apk.stat().st_size and SHA256.fullmatch(candidate.get("sha256", "")) is not None
            and digest(apk) == candidate["sha256"], "APK differs from the verified publication")
    build_name, validation_name = apk.with_suffix(".build.json").name, apk.with_suffix(".validation.json").name
    build, validation = read_json(regular(directory, build_name)), read_json(regular(directory, validation_name))
    require(candidate.get("build_receipt_sha256") == digest(regular(directory, build_name)),
            "Candidate build receipt changed after verification")
    delivery = read_json(regular(directory, "DELIVERY_STATUS.json"))
    signers = candidate.get("signer_certificates_sha256")
    require(isinstance(signers, list) and signers and all(isinstance(value, str) and SHA256.fullmatch(value) for value in signers),
            "Verified signing identities are required")
    require(build.get("status") == "verified_test_snapshot_apk"
            and build.get("source_commit") == publication["product_source_commit"]
            and build.get("apk") == apk_name and build.get("apk_sha256") == candidate["sha256"]
            and build.get("apk_size_bytes") == candidate["bytes"]
            and build.get("package") == "at.heinz.imperathen.qa"
            and build.get("release_approved") is False
            and build.get("update_compatible_with_installed_imperathen") is False
            and build.get("signing_identity", {}).get("status") == "verified"
            and build["signing_identity"].get("apk_sha256") == candidate["sha256"]
            and build["signing_identity"].get("signer_certificates_sha256") == signers
            and validation.get("passed") is True, "Actual builder/validation/signing receipts do not match")
    require(delivery.get("source_commit") == publication["product_source_commit"]
            and delivery.get("release_approved") is False
            and delivery.get("same_commit_dual_platform_acceptance") is False
            and isinstance(delivery.get("open_motion_and_coverage_failures"), list),
            "Current open product findings are missing")
    roles = [(apk_name, "apk"), (build_name, "build_report"), (validation_name, "validation_report"),
             ("DELIVERY_STATUS.json", "delivery_status"), ("certificate-proof.txt", "signer_report"),
             ("SHA256SUMS.txt", "checksums"), ("PUBLICATION.json", "source_publication")]
    proof_path = regular(directory, "certificate-proof.txt")
    require(proof_path.stat().st_size <= MAX_RECEIPT, "Signer proof exceeds the small-evidence bound")
    proof = proof_path.read_text(encoding="utf-8")
    found = re.findall(r"^Signer #([1-9][0-9]*) certificate SHA-256 digest:[ \t]*([0-9a-fA-F]{64})[ \t]*$",
                       proof, re.MULTILINE)
    require(found and sorted(int(index) for index, _ in found) == list(range(1, len(found) + 1)),
            "Actual apksigner text has incomplete or malformed signing identities")
    require(sorted(value.lower() for _, value in found) == sorted(signers),
            "Actual apksigner text differs from the signer receipt")
    # Keep the integration-side whole-text check as well: any additional
    # certificate digest line (for example a stamp or lineage signer) that is
    # not an exact receipt signer still blocks publication.
    anywhere = re.findall(r"certificate SHA-256 digest:\s*([0-9a-fA-F]{64})", proof)
    require(sorted(value.lower() for value in anywhere) == sorted(signers),
            "Actual apksigner text differs from the signer receipt")
    expected_receipts = {row["file"]: row for row in publication.get("receipts", [])}
    for filename, role in roles:
        if role not in ("apk", "source_publication"):
            path = regular(directory, filename)
            row = expected_receipts.get(filename, {})
            require(row.get("bytes") == path.stat().st_size and row.get("sha256") == digest(path),
                    "Publication evidence changed before registry transfer")
    records = [file_record(regular(directory, filename), role) for filename, role in roles]
    return {"schema_version": 1, "schema": "imperathen.qa-generic-package/v1", "repository": REPOSITORY,
            "project_id": PROJECT_ID, "package_name": PACKAGE_NAME,
            "package_version": publication["product_source_commit"] + "-" + publication["job_id"],
            "source_commit": publication["product_source_commit"], "source_tree": publication["product_source_tree"],
            "ci_control_commit": publication["ci_control_commit"], "ci_control_tree": publication["ci_control_tree"],
            "pipeline_id": publication["pipeline_id"], "job_id": publication["job_id"],
            "workflow": publication["workflow"], "workflow_sha256": publication["workflow_sha256"], "recipe": "playable-snapshot",
            "package": "at.heinz.imperathen.qa", "release_approved": False,
            "same_commit_dual_platform_acceptance": False, "physical_device_test": "not_run",
            "signer_certificates_sha256": signers,
            "apk": {"filename": apk_name, "bytes": candidate["bytes"], "sha256": candidate["sha256"]},
            "files": records, "complete_readback": True,
            "retention_scope": "managed GitLab imperathen-qa-apk cohort only",
            "global_cross_provider_five_version_limit_verified": False,
            "readback_method": "full HTTPS GET of every declared file before this manifest is published"}


def bind_package_ids(client: RegistryClient, manifest: dict, files: list[dict]) -> dict:
    packages = client.list_all(API_ROOT, {"package_type": "generic", "package_name": PACKAGE_NAME,
                                        "package_version": manifest["package_version"]})
    matches = [row for row in packages if row.get("name") == PACKAGE_NAME
               and row.get("version") == manifest["package_version"] and row.get("package_type") == "generic"]
    require(len(matches) == 1 and type(matches[0].get("id")) is int and matches[0]["id"] > 0,
            "Registry package identity is missing or ambiguous")
    package_id = matches[0]["id"]
    remote_files = client.list_all(API_ROOT + "/" + str(package_id) + "/package_files")
    require(len(remote_files) == len(files), "Registry contains missing, duplicate or additional files")
    mapped, ids = {}, set()
    for row in remote_files:
        filename = row.get("file_name")
        require(isinstance(filename, str) and filename not in mapped
                and type(row.get("id")) is int and row["id"] > 0 and row["id"] not in ids
                and row.get("package_id", package_id) == package_id, "Ambiguous or foreign registry file identity")
        mapped[filename] = row
        ids.add(row["id"])
    bound = []
    for record in files:
        row = mapped.get(record["filename"], {})
        require(type(row.get("size")) is int and row["size"] == record["bytes"]
                and row.get("file_sha256") == record["sha256"],
                "Registry file metadata differs from full GET readback")
        bound.append({**record, "file_id": row["id"]})
    return {"package_id": package_id, "package_created_at": matches[0].get("created_at"),
            "package_url": "https://gitlab.com/Ullmann27/Imperathen/-/packages/" + str(package_id),
            "files": bound}


def publish(directory: Path, publication: dict, token: str, output: Path,
            *, client: RegistryClient | None = None) -> dict:
    client = client or RegistryClient(token)
    result = {"schema_version": 1, "schema": "imperathen.qa-registry-receipt/v1",
              "repository": REPOSITORY, "project_id": PROJECT_ID, "package_name": PACKAGE_NAME,
              "complete_readback": False, "files": [], "release_approved": False,
              "same_commit_dual_platform_acceptance": False,
              "remote_retention": {"status": "not_yet_executed", "requested_verified_packages": 5,
                                   "scope": "managed GitLab imperathen-qa-apk cohort only"},
              "global_cross_provider_five_version_limit_verified": False}
    write_json(output, result)
    try:
        job = actual_job(client, publication)
        publication["gitlab_job_api_readback"] = job
        write_json(regular(directory, "PUBLICATION.json"), publication)
        manifest = prepare_manifest(directory, publication)
        result.update({key: manifest[key] for key in ("package_version", "source_commit", "source_tree",
                      "ci_control_commit", "ci_control_tree", "pipeline_id", "job_id", "workflow_sha256")})
        result["gitlab_job_api_readback"] = job
        for record in manifest["files"]:
            result["files"].append(client.ensure_file(manifest["package_version"], directory, record))
            write_json(output, result)
        manifest_path = directory / MANIFEST_NAME
        write_json(manifest_path, manifest)
        manifest_record = file_record(manifest_path, "registry_manifest")
        result["files"].append(client.ensure_file(manifest["package_version"], directory, manifest_record))
        result["manifest"] = {key: manifest_record[key] for key in ("filename", "sha256", "bytes")}
        result.update(bind_package_ids(client, manifest, result["files"]))
        result["apk"] = next(row for row in result["files"] if row["role"] == "apk")
        result["download_url"] = result["apk"]["download_url"]
        result["complete_readback"] = True
        result["status"] = "verified_registry_candidate"
        result["observed_at_utc"] = datetime.now(timezone.utc).isoformat()
        write_json(output, result)
        return result
    except BaseException as error:
        result["status"] = "blocked"
        # Response bodies, signed redirects and authentication headers are never logged.
        result["error"] = str(error) if isinstance(error, RegistryError) else type(error).__name__
        write_json(output, result)
        raise RegistryError("Registry publication blocked: " + result["error"]) from None
