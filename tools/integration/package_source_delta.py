#!/usr/bin/env python3
"""Export committed source changes and prove their patch reconstructs the target tree.

The working tree and its ordinary Git index are never used as package sources.
Binary production assets belong in their separately reviewed asset delivery.
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import subprocess
import tempfile
from typing import Any
import zipfile


SOURCE_SUFFIXES = frozenset({
    ".md", ".py", ".gd", ".gdshader", ".tscn", ".tres", ".godot",
    ".json", ".yml", ".yaml", ".toml", ".cfg", ".ini", ".txt",
    ".sh", ".mjs", ".js", ".cjs", ".csv", ".sha256", ".log", ".uid",
})
SOURCE_NAMES = frozenset({".gitignore", ".gitattributes", ".editorconfig"})
MANIFEST_NAME = "_PACKAGE_MANIFEST.json"
PATCH_NAME = "_AETERNA_SOURCE.patch"
CHECKSUM_NAME = "SHA256SUMS.txt"
RESERVED_NAMES = frozenset({MANIFEST_NAME, PATCH_NAME, CHECKSUM_NAME})


def git(repo: Path, *args: str, index: Path | None = None) -> bytes:
    environment = os.environ.copy()
    if index is not None:
        environment["GIT_INDEX_FILE"] = str(index)
    result = subprocess.run(
        ["git", "-C", str(repo), *args], env=environment,
        capture_output=True, check=False,
    )
    if result.returncode:
        raise ValueError(result.stderr.decode("utf-8", errors="replace").strip())
    return result.stdout


def resolve_commit(repo: Path, ref: str) -> str:
    return git(repo, "rev-parse", "--verify", "--end-of-options", ref + "^{commit}").decode().strip()


def validate_path(value: str) -> PurePosixPath:
    path = PurePosixPath(value)
    if path.is_absolute() or ".." in path.parts or "\\" in value or any(ord(char) < 32 for char in value):
        raise ValueError("Unsafe repository path: " + repr(value))
    if value in RESERVED_NAMES or ".git" in path.parts:
        raise ValueError("Reserved package path: " + repr(value))
    if path.suffix.lower() not in SOURCE_SUFFIXES and path.name not in SOURCE_NAMES:
        raise ValueError("Not an approved source-file extension: " + value)
    return path


def tree_entry(repo: Path, commit: str, path: str) -> tuple[str, str]:
    entries = [entry for entry in git(repo, "ls-tree", "-z", commit, "--", path).split(b"\0") if entry]
    if len(entries) != 1:
        raise ValueError("Expected exactly one tree entry: " + path)
    metadata, found_path = entries[0].split(b"\t", 1)
    mode, kind, blob = metadata.decode().split()
    if found_path.decode() != path or kind != "blob" or mode not in {"100644", "100755"}:
        raise ValueError("Only regular source files may be packaged: " + path)
    return mode, blob


def read_source_blob(repo: Path, commit: str, path: str) -> tuple[str, str, bytes]:
    mode, blob = tree_entry(repo, commit, path)
    content = git(repo, "cat-file", "blob", blob)
    if b"\x00" in content:
        raise ValueError("Binary data in a source-file path: " + path)
    try:
        content.decode("utf-8")
    except UnicodeDecodeError as error:
        raise ValueError("Non-UTF8 data in a source-file path: " + path) from error
    return mode, blob, content


def collect_sources(repo: Path, base: str, head: str) -> tuple[list[dict[str, Any]], dict[str, bytes]]:
    fields = git(repo, "diff", "--no-ext-diff", "--no-textconv", "--name-status", "--no-renames", "-z", base, head, "--").split(b"\0")
    if fields[-1] != b"" or (len(fields) - 1) % 2:
        raise ValueError("Unexpected Git name-status record format")
    entries: list[dict[str, Any]] = []
    payloads: dict[str, bytes] = {}
    for offset in range(0, len(fields) - 1, 2):
        status = fields[offset].decode("ascii")
        path = fields[offset + 1].decode("utf-8")
        validate_path(path)
        if status not in {"A", "M", "D", "T"}:
            raise ValueError("Unsupported change status: " + status)
        previous = read_source_blob(repo, base, path) if status != "A" else None
        if status == "D":
            if previous is None:
                raise ValueError("Deleted source lacks a base blob: " + path)
            mode, blob, content = previous
        else:
            mode, blob, content = read_source_blob(repo, head, path)
        entry: dict[str, Any] = {"path": path, "status": status, "mode": mode, "git_blob": blob}
        if status != "D":
            payloads[path] = content
            entry.update({"bytes": len(content), "sha256": hashlib.sha256(content).hexdigest()})
        entries.append(entry)
    if not entries:
        raise ValueError("No source changes between the supplied commits")
    return entries, payloads


def build_package(repo: Path, base_ref: str, head_ref: str, output: Path) -> dict[str, Any]:
    repo = repo.resolve(strict=True)
    output = output.absolute()
    if output.exists():
        raise FileExistsError("Output already exists; no files were overwritten: " + str(output))
    base = resolve_commit(repo, base_ref)
    head = resolve_commit(repo, head_ref)
    git(repo, "merge-base", "--is-ancestor", base, head)
    entries, payloads = collect_sources(repo, base, head)
    patch = git(repo, "diff", "--no-ext-diff", "--no-textconv", "--binary", "--full-index", "--no-renames", base, head, "--")
    target_tree = git(repo, "rev-parse", head + "^{tree}").decode().strip()
    manifest = {
        "format_version": 1, "base_commit": base, "head_commit": head,
        "base_tree": git(repo, "rev-parse", base + "^{tree}").decode().strip(),
        "head_tree": target_tree, "files": entries,
        "scope": "Committed source delta; separately delivered 3D assets are not included.",
        "approval": "Packaging integrity only; consult SESSION_HANDOFF.md for production and test status.",
    }
    output.mkdir(parents=True, exist_ok=False)
    try:
        patch_path = output / ("IMPERATHEN_AETERNA_" + head[:12] + ".patch")
        patch_path.write_bytes(patch)
        with tempfile.TemporaryDirectory(prefix="index-proof-", dir=output) as temporary:
            index = Path(temporary) / "index"
            git(repo, "read-tree", base, index=index)
            git(repo, "apply", "--cached", "--check", str(patch_path), index=index)
            git(repo, "apply", "--cached", str(patch_path), index=index)
            rebuilt = git(repo, "write-tree", index=index).decode().strip()
            if rebuilt != target_tree:
                raise ValueError("Patch does not reconstruct the exact target Git tree")
        manifest["patch_reconstructed_exact_head_tree"] = True
        payloads[MANIFEST_NAME] = (json.dumps(manifest, ensure_ascii=False, indent=2) + "\n").encode()
        payloads[PATCH_NAME] = patch
        payloads[CHECKSUM_NAME] = "".join(
            hashlib.sha256(content).hexdigest() + "  " + name + "\n"
            for name, content in sorted(payloads.items())
        ).encode()
        timestamp = int(git(repo, "show", "-s", "--format=%ct", head).decode().strip())
        when = datetime.fromtimestamp(timestamp, timezone.utc)
        when = when.replace(year=max(1980, min(2107, when.year)))
        zip_path = output / ("IMPERATHEN_AETERNA_" + head[:12] + "_source.zip")
        temporary_zip = zip_path.with_suffix(".zip.incomplete")
        modes = {entry["path"]: entry["mode"] for entry in entries}
        with zipfile.ZipFile(temporary_zip, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
            for name, content in sorted(payloads.items()):
                info = zipfile.ZipInfo(name, when.timetuple()[:6])
                info.create_system = 3
                info.external_attr = int(modes.get(name, "100644"), 8) << 16
                info.compress_type = zipfile.ZIP_DEFLATED
                archive.writestr(info, content)
        with zipfile.ZipFile(temporary_zip) as archive:
            if archive.testzip() is not None or set(archive.namelist()) != set(payloads):
                raise ValueError("ZIP integrity or file-set mismatch")
            if len(archive.namelist()) != len(payloads):
                raise ValueError("Duplicate ZIP members")
            for name, expected in payloads.items():
                if archive.read(name) != expected:
                    raise ValueError("ZIP bytes differ from committed source: " + name)
        temporary_zip.rename(zip_path)
        receipt: dict[str, Any] = {
            "base_commit": base, "head_commit": head, "head_tree": target_tree,
            "source_files": len(entries), "zip_members": len(payloads),
            "patch_reconstructed_exact_head_tree": True, "zip_crc_and_bytes_verified": True,
            "artifacts": [],
        }
        for path in (zip_path, patch_path):
            with path.open("rb") as stream:
                digest = hashlib.file_digest(stream, "sha256").hexdigest()
            receipt["artifacts"].append({"name": path.name, "bytes": path.stat().st_size, "sha256": digest})
        (output / "PACKAGE_RECEIPT.json").write_text(json.dumps(receipt, indent=2) + "\n")
        return receipt
    except Exception as error:
        (output / "FAILED.json").write_text(json.dumps({"error": type(error).__name__, "message": str(error)}, indent=2) + "\n")
        raise


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path.cwd())
    parser.add_argument("--base", required=True)
    parser.add_argument("--head", default="HEAD")
    parser.add_argument("--output", type=Path, required=True)
    arguments = parser.parse_args()
    print(json.dumps(build_package(arguments.repo, arguments.base, arguments.head, arguments.output), indent=2))


if __name__ == "__main__":
    main()
