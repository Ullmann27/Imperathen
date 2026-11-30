#!/usr/bin/env python3
"""Restore hash-pinned, segmented IMPERATHEN Meshy backups without network access.

This is the offline input stage for recover_meshy_sources.py --local-models.
It restores byte-identical <task-id>.glb files into a NEW private directory
outside every Git checkout. It does not import models into the game, edit a
model, grant historical approval, or change any existing source file.

Example (the output directory must not exist):
  python tools/art/restore_meshy_backup.py \
    --parts-dir /private/backup \
    --parts-sha256 /private/backup/PRUEFSUMMEN_TEILE.sha256 \
    --zips-sha256 /private/backup/PRUEFSUMMEN_ZIPS.sha256 \
    --manifest /private/backup/MANIFEST.json \
    --archive meshy_imperathen_text_zu_3d_3von3.zip \
    --output-dir /private/restored/text3

Then pass /private/restored/text3/models to the existing recovery tool. Its
own source, derivative and runtime gates continue to apply. No credentials,
provider URLs, prompts, foreign-project entries or private-youth records are
copied into the result. The combined ZIP exists only in private staging.
"""

from __future__ import annotations

import argparse
from contextlib import nullcontext, suppress
from dataclasses import dataclass
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import sys
import tempfile
from typing import Any, BinaryIO, Sequence
from uuid import UUID
import zipfile

from inspect_meshy_glb import inspect_glb


ROOT = Path(__file__).resolve().parents[2]
CHUNK_BYTES = 1024 * 1024
METADATA_LIMIT = 8 * 1024 * 1024
DEFAULT_ARCHIVE_LIMIT = 1024 * 1024 * 1024
DEFAULT_MODEL_LIMIT = 256 * 1024 * 1024
DEFAULT_EXPANDED_LIMIT = 2 * 1024 * 1024 * 1024
HASH_LINE = re.compile(r"([0-9a-fA-F]{64}) [ *]([A-Za-z0-9][A-Za-z0-9_.-]*)")
ARCHIVE_NAME = re.compile(r"meshy_imperathen_[A-Za-z0-9_-]+\.zip")
PRIVATE_MARKER = re.compile(r"private|privat|originaljunge", re.IGNORECASE)


class BackupError(ValueError):
    """Stable error code; deliberately excludes sensitive source metadata."""


@dataclass(frozen=True)
class ModelRecord:
    task_id: str
    source_path: str
    project: str
    size: int
    sha256: str
    private: bool


def _require(condition: bool, code: str) -> None:
    if not condition:
        raise BackupError(code)


def _regular_reader(path: Path) -> BinaryIO:
    """Do not follow a file symlink or read a device/FIFO as a backup input."""
    _require(not path.is_symlink(), "input_symlink_rejected")
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0)
    descriptor = os.open(path, flags)
    try:
        _require(stat.S_ISREG(os.fstat(descriptor).st_mode), "input_not_regular_file")
        return os.fdopen(descriptor, "rb")
    except BaseException:
        os.close(descriptor)
        raise


def _metadata_bytes(path: Path) -> bytes:
    with _regular_reader(path) as source:
        data = source.read(METADATA_LIMIT + 1)
    _require(len(data) <= METADATA_LIMIT, "metadata_size_limit")
    return data


def _checksums(path: Path) -> dict[str, str]:
    result: dict[str, str] = {}
    for line in _metadata_bytes(path).decode("utf-8").splitlines():
        if not line.strip():
            continue
        match = HASH_LINE.fullmatch(line)
        _require(match is not None, "invalid_checksum_line")
        if match is None:
            raise BackupError("invalid_checksum_line")
        digest, name = match.groups()
        _require(name not in result, "duplicate_checksum_filename")
        result[name] = digest.lower()
    _require(bool(result), "empty_checksum_file")
    return result


def _member_name(name: str, directory: bool = False) -> str:
    _require(isinstance(name, str) and bool(name), "invalid_archive_member_path")
    normalized = name[:-1] if directory and name.endswith("/") else name
    _require(bool(normalized) and not normalized.startswith("/"), "invalid_archive_member_path")
    _require(not any(c in normalized for c in ("\\", ":", "\x00")), "invalid_archive_member_path")
    _require(all(part not in ("", ".", "..") for part in normalized.split("/")), "invalid_archive_member_path")
    _require(PurePosixPath(normalized).as_posix() == normalized, "invalid_archive_member_path")
    return normalized


def _records(manifest_bytes: bytes) -> dict[str, ModelRecord]:
    document = json.loads(manifest_bytes)
    _require(isinstance(document, dict) and isinstance(document.get("tasks"), list), "invalid_manifest_schema")
    records: dict[str, ModelRecord] = {}
    identities: set[str] = set()
    for task in document["tasks"]:
        _require(isinstance(task, dict), "invalid_manifest_task")
        identity = task.get("id")
        _require(isinstance(identity, str), "invalid_task_identity")
        try:
            canonical = str(UUID(identity))
        except (ValueError, AttributeError, TypeError) as error:
            raise BackupError("invalid_task_identity") from error
        _require(identity == canonical and identity not in identities, "duplicate_or_noncanonical_task_identity")
        identities.add(identity)
        # The actual backup manifest also preserves two failed downloads.
        if task.get("error") and "bytes" not in task and "sha256" not in task:
            continue
        source_path = _member_name(task.get("file", ""))
        _require(source_path.endswith(".glb"), "manifest_non_glb_file")
        size = task.get("bytes")
        digest = task.get("sha256")
        project = task.get("project")
        _require(isinstance(size, int) and not isinstance(size, bool) and size > 0, "invalid_model_size")
        _require(isinstance(digest, str) and re.fullmatch(r"[0-9a-f]{64}", digest) is not None, "invalid_model_sha256")
        _require(isinstance(project, str) and bool(project), "invalid_model_project")
        _require(source_path not in records, "duplicate_manifest_path")
        if project == "imperathen":
            _require(PurePosixPath(source_path).parts[0] == "imperathen", "manifest_project_path_mismatch")
        private = bool(PRIVATE_MARKER.search(source_path + " " + str(task.get("name", ""))))
        private = private or task.get("private") is True or task.get("public_allowed") is False
        private = private or task.get("visibility") == "private"
        records[source_path] = ModelRecord(identity, source_path, project, size, digest, private)
    _require(bool(records), "empty_model_manifest")
    return records


def _private_output(output: Path) -> Path:
    _require(not output.exists() and not output.is_symlink(), "output_already_exists")
    destination = output.resolve()
    _require(destination != ROOT and ROOT not in destination.parents, "output_inside_repository")
    _require(not any((parent / ".git").exists() for parent in (destination, *destination.parents)), "output_inside_repository")
    return destination


def _assemble(parts_dir: Path, archive_name: str, parts: dict[str, str],
              archive_digest: str, target: Path, max_bytes: int) -> int:
    pattern = re.compile(re.escape(archive_name) + r"\.teil(\d{3})")
    expected = sorted(name for name in parts if name.startswith(archive_name + ".teil"))
    _require(bool(expected), "archive_has_no_parts")
    indices: list[int] = []
    for name in expected:
        match = pattern.fullmatch(name)
        _require(match is not None, "invalid_part_filename")
        if match is None:
            raise BackupError("invalid_part_filename")
        indices.append(int(match.group(1)))
    _require(indices == list(range(len(indices))), "noncontiguous_part_sequence")
    actual = sorted(path.name for path in parts_dir.glob(archive_name + ".teil*"))
    _require(actual == expected, "missing_or_unexpected_archive_parts")
    combined = hashlib.sha256()
    total = 0
    with target.open("xb") as assembled:
        for name in expected:
            part_digest = hashlib.sha256()
            with _regular_reader(parts_dir / name) as source:
                while chunk := source.read(CHUNK_BYTES):
                    total += len(chunk)
                    _require(total <= max_bytes, "archive_size_limit")
                    part_digest.update(chunk)
                    combined.update(chunk)
                    assembled.write(chunk)
            _require(part_digest.hexdigest() == parts[name], "part_sha256_mismatch")
    _require(combined.hexdigest() == archive_digest, "archive_sha256_mismatch")
    return len(expected)


def _members(archive: zipfile.ZipFile, records: dict[str, ModelRecord],
             max_model_bytes: int, max_expanded_bytes: int) -> list[zipfile.ZipInfo]:
    seen: set[str] = set()
    files: list[zipfile.ZipInfo] = []
    expanded = 0
    for member in archive.infolist():
        name = _member_name(member.filename, member.is_dir())
        _require(name not in seen, "duplicate_archive_member")
        seen.add(name)
        mode = member.external_attr >> 16
        _require(not stat.S_ISLNK(mode), "archive_symlink_rejected")
        _require(stat.S_IFMT(mode) in (0, stat.S_IFREG, stat.S_IFDIR), "archive_special_file_rejected")
        _require(not member.flag_bits & 1, "encrypted_archive_rejected")
        if member.is_dir():
            continue
        expanded += member.file_size
        _require(expanded <= max_expanded_bytes, "expanded_archive_size_limit")
        if name == "MANIFEST.json":
            _require(member.file_size <= METADATA_LIMIT, "metadata_size_limit")
        else:
            _require(name in records, "archive_member_not_in_manifest")
            record = records[name]
            _require(member.file_size == record.size, "model_declared_size_mismatch")
            _require(member.file_size <= max_model_bytes, "model_size_limit")
        files.append(member)
    _require("MANIFEST.json" in seen, "archive_manifest_missing")
    return files


def _inspection(source: Path) -> dict[str, Any]:
    try:
        metrics = inspect_glb(source)
    except (ValueError, KeyError, TypeError, IndexError, OverflowError) as error:
        raise BackupError("invalid_source_glb") from error
    _require(metrics["triangles"] > 0 and metrics["self_contained"], "incomplete_source_glb")
    # Keep source paths, URIs and all unselected/private metadata out of receipts.
    fields = ("triangles", "meshes", "primitives", "materials", "skins", "animations",
              "primitives_with_normals", "primitives_with_uv0", "primitives_with_tangents",
              "self_contained", "static_binary_gate", "character_rig_gate")
    result = {key: metrics[key] for key in fields}
    result["embedded_images"] = len(metrics["images"])
    return result


def _extract(archive: zipfile.ZipFile, members: list[zipfile.ZipInfo],
             records: dict[str, ModelRecord], requested: set[str],
             staging: Path) -> tuple[list[dict[str, Any]], dict[str, int]]:
    candidates: list[ModelRecord] = [records[item.filename] for item in members if item.filename != "MANIFEST.json"]
    exportable = {item.task_id for item in candidates if item.project == "imperathen" and not item.private}
    _require(requested <= exportable, "requested_task_missing_or_not_exportable")
    chosen = exportable if not requested else requested
    _require(bool(chosen), "no_exportable_assets")
    directory = staging / "models"
    directory.mkdir(mode=0o700)
    restored: list[dict[str, Any]] = []
    excluded = {"other_project": 0, "private_asset": 0, "not_selected": 0}
    for member in members:
        if member.filename == "MANIFEST.json":
            continue
        record = records[member.filename]
        selected = record.task_id in chosen
        target = directory / (record.task_id + ".glb")
        destination = target.open("xb") if selected else nullcontext(None)
        digest = hashlib.sha256()
        size = 0
        with archive.open(member, "r") as source, destination as output:
            while chunk := source.read(CHUNK_BYTES):
                size += len(chunk)
                _require(size <= record.size, "model_size_exceeded")
                digest.update(chunk)
                if output is not None:
                    output.write(chunk)
        _require(size == record.size and digest.hexdigest() == record.sha256, "model_sha256_or_size_mismatch")
        if selected:
            target.chmod(0o600)
            restored.append({"task_id": record.task_id, "source_path": record.source_path,
                             "local_path": "models/" + target.name, "bytes": size,
                             "sha256": digest.hexdigest(), "inspection": _inspection(target)})
        elif record.project != "imperathen":
            excluded["other_project"] += 1
        elif record.private:
            excluded["private_asset"] += 1
        else:
            excluded["not_selected"] += 1
    return sorted(restored, key=lambda item: item["task_id"]), excluded


def _publish(staging: Path, destination: Path) -> None:
    """Exclusive creation: never replace a pre-existing directory or file."""
    destination.mkdir(mode=0o700, exist_ok=False)
    created_files: list[Path] = []
    created_directories: list[Path] = []
    try:
        models = destination / "models"
        models.mkdir(mode=0o700)
        created_directories.append(models)
        for source in sorted((staging / "models").iterdir()):
            target = models / source.name
            os.link(source, target)
            created_files.append(target)
        # Receipt is linked last, after every hash-verified model is available.
        receipt = destination / "receipt.json"
        os.link(staging / "receipt.json", receipt)
        created_files.append(receipt)
    except BaseException:
        for target in reversed(created_files):
            target.unlink(missing_ok=True)
        for directory in reversed(created_directories):
            # Concurrently created files are never removed recursively.
            with suppress(OSError):
                directory.rmdir()
        with suppress(OSError):
            destination.rmdir()
        raise


def restore_backup(*, parts_dir: Path, parts_sha256: Path, zips_sha256: Path,
                   manifest_path: Path, archive_name: str, output_dir: Path,
                   task_ids: Sequence[str] = (),
                   max_archive_bytes: int = DEFAULT_ARCHIVE_LIMIT,
                   max_model_bytes: int = DEFAULT_MODEL_LIMIT,
                   max_expanded_bytes: int = DEFAULT_EXPANDED_LIMIT) -> dict[str, Any]:
    """Verify all archive bytes; export only non-private IMPERATHEN originals."""
    _require(ARCHIVE_NAME.fullmatch(archive_name) is not None, "not_an_imperathen_archive")
    _require(all(isinstance(value, int) and not isinstance(value, bool) and value > 0
                 for value in (max_archive_bytes, max_model_bytes, max_expanded_bytes)), "invalid_size_limit")
    _require(parts_dir.is_dir(), "parts_directory_missing")
    destination = _private_output(output_dir)
    parts = _checksums(parts_sha256)
    archives = _checksums(zips_sha256)
    _require(archive_name in archives, "archive_checksum_missing")
    manifest_bytes = _metadata_bytes(manifest_path)
    records = _records(manifest_bytes)
    manifest_hash = hashlib.sha256(manifest_bytes).hexdigest()
    requested = set(task_ids)
    _require(len(requested) == len(task_ids), "duplicate_requested_task")
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".imperathen-restore-", dir=destination.parent) as scratch:
        staging = Path(scratch)
        combined = staging / "combined.zip"
        count = _assemble(parts_dir, archive_name, parts, archives[archive_name], combined, max_archive_bytes)
        with zipfile.ZipFile(combined, "r") as archive:
            members = _members(archive, records, max_model_bytes, max_expanded_bytes)
            embedded = archive.read("MANIFEST.json")
            _require(hashlib.sha256(embedded).hexdigest() == manifest_hash, "embedded_manifest_mismatch")
            restored, excluded = _extract(archive, members, records, requested, staging)
            # ZipExtFile reads in _extract verify CRC for every model, including
            # excluded models. The bounded read above checks the manifest CRC.
        report: dict[str, Any] = {
            "format": "imperathen-offline-meshy-backup-restore-v1",
            "archive": archive_name, "archive_sha256": archives[archive_name],
            "archive_bytes": combined.stat().st_size, "verified_parts": count,
            "manifest_sha256": manifest_hash, "zip_crc": "passed",
            "verified_archive_models": len(restored) + sum(excluded.values()),
            "restored_models": len(restored), "excluded": excluded,
            "models_directory": "models", "assets": restored,
            "acceptance": {"backup_integrity": "passed", "historical": "not_reviewed",
                           "godot_import": "not_run", "android_runtime": "not_run",
                           "visual": "not_approved"},
        }
        receipt = staging / "receipt.json"
        with receipt.open("x", encoding="utf-8") as output:
            json.dump(report, output, indent=2, ensure_ascii=False, allow_nan=False)
            output.write("\n")
        receipt.chmod(0o600)
        _publish(staging, destination)
    return report


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--parts-dir", required=True, type=Path)
    parser.add_argument("--parts-sha256", required=True, type=Path)
    parser.add_argument("--zips-sha256", required=True, type=Path)
    parser.add_argument("--manifest", required=True, type=Path)
    parser.add_argument("--archive", required=True)
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--task-id", action="append", default=[], help="Optional exact task selection; private and foreign assets remain excluded")
    parser.add_argument("--max-archive-bytes", type=int, default=DEFAULT_ARCHIVE_LIMIT)
    parser.add_argument("--max-model-bytes", type=int, default=DEFAULT_MODEL_LIMIT)
    parser.add_argument("--max-expanded-bytes", type=int, default=DEFAULT_EXPANDED_LIMIT)
    args = parser.parse_args(argv)
    try:
        result = restore_backup(parts_dir=args.parts_dir, parts_sha256=args.parts_sha256,
                                zips_sha256=args.zips_sha256, manifest_path=args.manifest,
                                archive_name=args.archive, output_dir=args.output_dir,
                                task_ids=args.task_id, max_archive_bytes=args.max_archive_bytes,
                                max_model_bytes=args.max_model_bytes, max_expanded_bytes=args.max_expanded_bytes)
    except (BackupError, OSError, ValueError, zipfile.BadZipFile, RuntimeError) as error:
        code = str(error) if isinstance(error, BackupError) else type(error).__name__
        print("MESHY_BACKUP_RESTORE_FAILED " + code, file=sys.stderr)
        return 1
    print(f"MESHY_BACKUP_RESTORED models={result['restored_models']} parts={result['verified_parts']} integrity=passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
