#!/usr/bin/env python3
"""Read public GitHub; publish verified complete files to GitLab packages.

No Git push, project setting, authentication workaround or main-branch change.
This helper deliberately needs only Python's standard library, Git and gzip.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import urllib.error
import urllib.request
from urllib.parse import urlsplit


REPOSITORY = "https://github.com/Ullmann27/Imperathen.git"
SOURCE_REF = "refs/heads/fix/nullstand-apk-build-20261129"
SOURCE_SHA = "d9cad7507ecd55beb8718e42c954c8b30d295785"
LIMIT = 4_900_000_000  # Below GitLab.com's documented 5 GB generic-file limit.
PROJECT_ID = "89577832"
API_ROOT = "https://gitlab.com/api/v4"
PACKAGE = "imperathen-public-source-snapshot"


def run(command: list[str], cwd: Path | None = None, *, capture: bool = False):
    environment = dict(os.environ, GIT_TERMINAL_PROMPT="0")
    return subprocess.run(command, cwd=cwd, env=environment, check=True,
                          text=capture, stdout=subprocess.PIPE if capture else None)


def parse_refs(text: str) -> dict[str, str]:
    refs = {}
    for line in text.splitlines():
        fields = line.split()
        if len(fields) != 2 or not re.fullmatch(r"[0-9a-f]{40}", fields[0]):
            raise ValueError("Malformed remote ref manifest")
        digest, ref = fields
        if not ref.startswith("refs/") or ref.endswith("^{}") or ref in refs:
            raise ValueError("Unexpected or duplicate public ref")
        refs[ref] = digest
    if not refs or refs.get(SOURCE_REF) != SOURCE_SHA:
        raise ValueError("Expected exact APK support source is absent or has moved")
    return dict(sorted(refs.items()))


def remote_refs() -> dict[str, str]:
    return parse_refs(run(["git", "ls-remote", "--refs", REPOSITORY], capture=True).stdout)


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def save(path: Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")


class PackageRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, newurl):
        if request.get_method() != "GET" or urlsplit(newurl).scheme != "https":
            raise ValueError("Unexpected package upload or insecure download redirect")
        redirected = super().redirect_request(request, fp, code, message, headers, newurl)
        if redirected is not None and urlsplit(newurl).netloc != "gitlab.com":
            for header in ("Job-token", "Private-token", "Authorization"):
                redirected.remove_header(header)
        return redirected


def registry_target(filename: str) -> tuple[str, str]:
    pipeline = os.environ.get("CI_PIPELINE_ID", "")
    if (os.environ.get("GITLAB_CI") != "true" or os.environ.get("CI_PROJECT_ID") != PROJECT_ID
            or os.environ.get("CI_API_V4_URL") != API_ROOT or not re.fullmatch(r"[1-9][0-9]*", pipeline)
            or not os.environ.get("CI_JOB_TOKEN") or not re.fullmatch(r"[A-Za-z0-9_.-]+", filename)):
        raise ValueError("Authorized GitLab project/job context is required for package publication")
    version = "d9cad750-pipeline-" + pipeline
    return f"{API_ROOT}/projects/{PROJECT_ID}/packages/generic/{PACKAGE}/{version}/{filename}", version


def registry_readback(opener, url: str, token: str, expected_size: int) -> dict | None:
    request = urllib.request.Request(url, headers={"JOB-TOKEN": token, "Accept-Encoding": "identity"})
    try:
        response = opener.open(request, timeout=180)
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        raise ValueError("Package readback HTTP " + str(error.code)) from None
    checksum = hashlib.sha256()
    count = 0
    with response:
        if response.status != 200:
            raise ValueError("Unexpected package readback HTTP status")
        while chunk := response.read(1024 * 1024):
            count += len(chunk)
            if count > expected_size:
                raise ValueError("Package readback is larger than the verified complete file")
            checksum.update(chunk)
    return {"bytes": count, "sha256": checksum.hexdigest()}


def publish_registry_file(source: Path, expected: str) -> dict:
    """Stream one complete file, then read back and hash every remote byte."""
    url, version = registry_target(source.name)
    size = source.stat().st_size
    if not 0 < size <= LIMIT or digest(source) != expected:
        raise ValueError("Complete package file exceeds its size limit or changed before upload")
    token = os.environ["CI_JOB_TOKEN"]
    opener = urllib.request.build_opener(PackageRedirect())
    wanted = {"bytes": size, "sha256": expected}
    existing = registry_readback(opener, url, token, size)
    status = "reused_identical_file"
    if existing is not None and existing != wanted:
        raise ValueError("Refusing to replace a different file in this pipeline's package version")
    if existing is None:
        with source.open("rb") as stream:
            request = urllib.request.Request(url, data=stream, method="PUT", headers={
                "JOB-TOKEN": token, "Content-Type": "application/octet-stream", "Content-Length": str(size)})
            try:
                with opener.open(request, timeout=180) as response:
                    if response.status != 201:
                        raise ValueError("Package upload did not return HTTP 201 Created")
                    response.read(4096)
            except urllib.error.HTTPError as error:
                raise ValueError("Package upload HTTP " + str(error.code)) from None
        status = "created"
        existing = registry_readback(opener, url, token, size)
    if existing != wanted:
        raise ValueError("Remote package size/SHA-256 readback does not match the complete verified file")
    return {"project_id": PROJECT_ID, "package": PACKAGE, "version": version,
            "filename": source.name, "download_url": url, "upload_status": status,
            "readback_bytes": size, "readback_sha256": expected, "readback_verified": True,
            "authentication": "CI_JOB_TOKEN used only for package-registry GET/PUT"}


def reference_snapshot(output: Path) -> None:
    first = remote_refs()
    second = remote_refs()
    if first != second:
        raise ValueError("Public refs changed during inventory; retry a fresh snapshot")
    save(output / "public-refs.json", {
        "schema": 1, "repository": REPOSITORY,
        "observed_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "source_ref": SOURCE_REF, "source_sha": SOURCE_SHA,
        "ref_count": len(first), "refs": first, "two_reads_equal": True,
        "scope": "All refs advertised by public git ls-remote --refs; not hidden/private refs",
    })
    (output / "SHA256SUMS.txt").write_text(digest(output / "public-refs.json") + "  public-refs.json\n")
    print("PUBLIC_REF_SNAPSHOT_PASS", len(first), SOURCE_SHA, flush=True)


def expected_refs(manifest: Path) -> dict[str, str]:
    value = json.loads(manifest.read_text())
    if (value.get("repository") != REPOSITORY or value.get("source_sha") != SOURCE_SHA
            or value.get("source_ref") != SOURCE_REF or value.get("two_reads_equal") is not True):
        raise ValueError("The prior job's public ref manifest is not the expected source")
    return parse_refs("\n".join(digest + " " + ref for ref, digest in value["refs"].items()))


def public_bundle(output: Path, manifest: Path) -> None:
    expected = expected_refs(manifest)
    report = {"kind": "complete_public_git_bundle", "source_sha": SOURCE_SHA,
              "ref_manifest_sha256": digest(manifest), "limit_bytes": LIMIT,
              "passed": False, "remote_git_refs_mutated": False}
    try:
        registry_target("IMPERATHEN-public-refs.bundle")
        if remote_refs() != expected:
            raise ValueError("Public refs changed after the inventory job")
        with tempfile.TemporaryDirectory(prefix="imperathen-public-bundle-") as temporary:
            work = Path(temporary)
            mirror = work / "mirror.git"
            # No depth, sparse mode or object filter: every reachable public object.
            run(["git", "clone", "--mirror", REPOSITORY, str(mirror)])
            actual = parse_refs(run(["git", "for-each-ref", "--format=%(objectname) %(refname)"], mirror, capture=True).stdout)
            if actual != expected or remote_refs() != expected:
                raise ValueError("The complete mirror differs from the stable advertised ref inventory")
            run(["git", "fsck", "--full", "--no-reflogs"], mirror)
            bundle = work / "IMPERATHEN-public-refs.bundle"
            run(["git", "bundle", "create", str(bundle), "--all"], mirror)
            run(["git", "bundle", "verify", str(bundle)], mirror)
            listed = run(["git", "bundle", "list-heads", str(bundle)], mirror, capture=True).stdout
            bundle_refs = parse_refs("\n".join(line for line in listed.splitlines() if line.split()[-1].startswith("refs/")))
            if bundle_refs != expected:
                raise ValueError("Bundle does not expose every exact public ref")
            report.update(bytes=bundle.stat().st_size, sha256=digest(bundle), ref_count=len(bundle_refs),
                          mirror_fsck_passed=True, bundle_verify_passed=True, exact_refs=True)
            if bundle.stat().st_size > LIMIT:
                raise ValueError("Verified complete bundle exceeds the generic-package file budget")
            report["registry"] = publish_registry_file(bundle, report["sha256"])
            output.mkdir(parents=True, exist_ok=True)
            (output / "SHA256SUMS.txt").write_text(report["sha256"] + "  " + bundle.name + "\n")
            (output / "DOWNLOAD_URL.txt").write_text(report["registry"]["download_url"] + "\n")
            report["passed"] = True
            print("PUBLIC_GIT_BUNDLE_PASS", report["bytes"], report["ref_count"], flush=True)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
        raise
    finally:
        save(output / "bundle-receipt.json", report)


def source_archive(output: Path, manifest: Path) -> None:
    expected = expected_refs(manifest)
    report = {"kind": "exact_tracked_source_archive", "source_ref": SOURCE_REF,
              "source_sha": SOURCE_SHA, "ref_manifest_sha256": digest(manifest),
              "limit_bytes": LIMIT, "passed": False, "remote_git_refs_mutated": False}
    try:
        registry_target("IMPERATHEN-source-" + SOURCE_SHA + ".tar.gz")
        with tempfile.TemporaryDirectory(prefix="imperathen-public-source-") as temporary:
            work = Path(temporary)
            checkout = work / "source.git"
            run(["git", "init", "--bare", str(checkout)])
            run(["git", "fetch", "--no-tags", "--depth=1", REPOSITORY, SOURCE_SHA], checkout)
            actual = run(["git", "rev-parse", "FETCH_HEAD"], checkout, capture=True).stdout.strip()
            if actual != SOURCE_SHA or expected[SOURCE_REF] != actual:
                raise ValueError("Fetched archive source differs from its exact commit")
            inventory = run(["git", "ls-tree", "-r", "-l", SOURCE_SHA], checkout, capture=True).stdout
            if any(line.startswith("160000 ") for line in inventory.splitlines()):
                raise ValueError("Submodule payloads need an explicit verified snapshot contract")
            # A Git source archive cannot claim to contain unmaterialized LFS data.
            pointers = subprocess.run(["git", "grep", "-I", "-l", "^version https://git-lfs.github.com/spec/v1$", SOURCE_SHA],
                                      cwd=checkout, text=True, stdout=subprocess.PIPE, check=False)
            if pointers.returncode not in (0, 1) or pointers.stdout:
                raise ValueError("LFS pointers or a failed LFS inspection block a complete source archive")
            run(["git", "fsck", "--full", "--no-reflogs"], checkout)
            archive = work / ("IMPERATHEN-source-" + SOURCE_SHA + ".tar.gz")
            with archive.open("wb") as stream:
                producer = subprocess.Popen(["git", "archive", "--format=tar", "--prefix=IMPERATHEN/", SOURCE_SHA],
                                            cwd=checkout, stdout=subprocess.PIPE)
                compressor = subprocess.Popen(["gzip", "-n", "-6"], stdin=producer.stdout, stdout=stream)
                producer.stdout.close()
                compressed = compressor.wait()
                produced = producer.wait()
            if produced != 0 or compressed != 0:
                raise ValueError("Source archive or deterministic gzip process failed")
            run(["gzip", "--test", str(archive)])
            report.update(bytes=archive.stat().st_size, sha256=digest(archive),
                          source_tree=run(["git", "rev-parse", SOURCE_SHA + "^{tree}"], checkout, capture=True).stdout.strip(),
                          tracked_entries=len(inventory.splitlines()), source_fsck_passed=True, gzip_verified=True)
            if archive.stat().st_size > LIMIT:
                raise ValueError("Complete source archive exceeds the generic-package file budget")
            report["registry"] = publish_registry_file(archive, report["sha256"])
            output.mkdir(parents=True, exist_ok=True)
            (output / "source-tree.txt").write_text(inventory)
            (output / "SHA256SUMS.txt").write_text(report["sha256"] + "  " + archive.name + "\n")
            (output / "DOWNLOAD_URL.txt").write_text(report["registry"]["download_url"] + "\n")
            report["passed"] = True
            print("PUBLIC_SOURCE_ARCHIVE_PASS", report["bytes"], SOURCE_SHA, flush=True)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
        raise
    finally:
        save(output / "source-receipt.json", report)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("kind", choices=("refs", "bundle", "source"))
    parser.add_argument("--manifest", type=Path, default=Path("artifacts/public-refs/public-refs.json"))
    args = parser.parse_args()
    output = Path("artifacts/public-" + args.kind)
    if args.kind == "refs":
        reference_snapshot(output)
    elif args.kind == "bundle":
        public_bundle(output, args.manifest)
    else:
        source_archive(output, args.manifest)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
