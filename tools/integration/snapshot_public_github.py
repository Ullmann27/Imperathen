#!/usr/bin/env python3
"""Read-only public GitHub snapshot; produce verified GitLab job artifacts.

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
import shutil
import subprocess
import tempfile


REPOSITORY = "https://github.com/Ullmann27/Imperathen.git"
SOURCE_REF = "refs/heads/fix/nullstand-apk-build-20261129"
SOURCE_SHA = "d9cad7507ecd55beb8718e42c954c8b30d295785"
LIMIT = 950_000_000  # Below GitLab.com's 1 GB compressed job-artifact limit.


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


def deliver(source: Path, output: Path, expected: str) -> Path:
    """Copy across runner filesystems without ever exposing a partial artifact."""
    output.mkdir(parents=True, exist_ok=True)
    destination = output / source.name
    if destination.exists():
        raise ValueError("Refusing to replace an existing snapshot artifact")
    with tempfile.NamedTemporaryFile(prefix=".snapshot-copy-", dir=output.parent, delete=False) as stream:
        temporary = Path(stream.name)
    try:
        shutil.copyfile(source, temporary)
        if digest(temporary) != expected:
            raise ValueError("Snapshot artifact copy differs from its verified source")
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)
    return destination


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
              "passed": False, "remote_mutated": False}
    try:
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
                raise ValueError("Verified bundle exceeds the 950 MB artifact budget; no partial bundle is delivered")
            destination = deliver(bundle, output, report["sha256"])
            (output / "SHA256SUMS.txt").write_text(report["sha256"] + "  " + destination.name + "\n")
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
              "limit_bytes": LIMIT, "passed": False, "remote_mutated": False}
    try:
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
                raise ValueError("Source archive exceeds the 950 MB artifact budget; no partial archive is delivered")
            destination = deliver(archive, output, report["sha256"])
            (output / "source-tree.txt").write_text(inventory)
            (output / "SHA256SUMS.txt").write_text(report["sha256"] + "  " + destination.name + "\n")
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
