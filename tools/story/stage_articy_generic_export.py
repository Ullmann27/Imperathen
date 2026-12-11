#!/usr/bin/env python3
"""Stage untrusted articy:draft X Generic Engine JSON exports, without altering gameplay.

The official Generic Engine export is a ZIP of segmented JSON and optional
art files. Since the producer's ruleset controls JSON layout, the staging
receipt deliberately does not infer a Godot quest/condition/schema mapping.
Never run exported script strings or replace authoritative mission resources.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import stat
import sys
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "integration"))
from authoring_review import require_articy_export_json, require_articy_export_member

MAX_FILES = 4000
MAX_JSON_FILES = 1000
MAX_JSON_BYTES = 16 * 1024 * 1024
MAX_ZIP_BYTES = 512 * 1024 * 1024
MAX_UNCOMPRESSED_BYTES = 1024 * 1024 * 1024


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def pairs_unique(pairs: list[tuple[str, object]]) -> dict:
    output = {}
    for key, value in pairs:
        if key in output:
            raise ValueError(f"Duplicate JSON key: {key}")
        output[key] = value
    return output


def load_json(source: bytes, origin: str) -> object:
    if not source or len(source) > MAX_JSON_BYTES:
        raise ValueError("JSON export is empty or too large: " + origin)
    try:
        # Fail on duplicate keys, NaN and Infinity; preserving ambiguous
        # articy conditions could change mission outcomes.
        result = json.loads(source.decode("utf-8-sig"), object_pairs_hook=pairs_unique,
                            parse_constant=lambda raw: (_ for _ in ()).throw(ValueError(
                                "Invalid numeric literal: " + raw)))
    except UnicodeError as error:
        raise ValueError("JSON export must be UTF-8: " + origin) from error
    if not isinstance(result, (dict, list)) or not result:
        raise ValueError("JSON export requires a nonempty object/list: " + origin)
    require_articy_export_json(result)
    return result


def entries(source: Path) -> list[tuple[str, bytes]]:
    if not source.is_file() or source.is_symlink() or source.stat().st_size > MAX_ZIP_BYTES:
        raise ValueError("Missing or unsafe articy export source")
    if source.suffix.lower() == ".json":
        return [(source.name, source.read_bytes())]
    if source.suffix.lower() != ".zip":
        raise ValueError("Expected official articy .zip or .json export")
    selected = []
    normalized = set()
    total = 0
    with zipfile.ZipFile(source) as bundle:
        members = bundle.infolist()
        if len(members) > MAX_FILES:
            raise ValueError("Archive contains too many files")
        for member in members:
            if member.is_dir():
                continue
            name = member.filename
            relative = PurePosixPath(name)
            if (not name or name.startswith("/") or "\\" in name or ":" in name
                    or any(p in ("", ".", "..") for p in relative.parts)
                    or not relative.parts or relative.parts[0] == "__MACOSX"):
                raise ValueError("Unsafe articy export path: " + name)
            key = name.casefold()
            if key in normalized:
                raise ValueError("Duplicate articy archive name: " + name)
            normalized.add(key)
            require_articy_export_member(name)
            mode = (member.external_attr >> 16) & 0xFFFF
            if stat.S_IFMT(mode) not in (0, stat.S_IFREG):
                raise ValueError("Unsupported archive entry type: " + name)
            total += member.file_size
            if total > MAX_UNCOMPRESSED_BYTES:
                raise ValueError("Archive exceeds decoded size limit")
            if relative.suffix.lower() != ".json":
                continue  # Images/audio are not imported through narrative staging.
            if member.file_size > MAX_JSON_BYTES:
                raise ValueError("Oversized narrative JSON: " + name)
            if len(selected) >= MAX_JSON_FILES:
                raise ValueError("Too many narrative packages")
            data = bundle.read(member)
            if len(data) != member.file_size:
                raise ValueError("Incomplete JSON payload: " + name)
            selected.append((name, data))
    if not selected:
        raise ValueError("The export contains no JSON content")
    return selected


def audit(source: Path, target: Path) -> dict:
    if target.exists() or source.resolve() == target.resolve():
        raise ValueError("Use a new empty staging destination; no overwrites")
    files = entries(source)
    decoded = []
    for name, content in files:
        parsed = load_json(content, name)
        decoded.append((name, content, len(parsed), type(parsed).__name__))
    target.mkdir(parents=True)
    records = []
    for index, (name, payload, length, shape) in enumerate(decoded, start=1):
        output = target / f"package_{index:04d}.json"
        output.write_bytes(payload)
        if hashlib.sha256(output.read_bytes()).digest() != hashlib.sha256(payload).digest():
            raise ValueError("Narrative package readback changed")
        records.append({"export_member": name, "staged_file": output.name,
                        "sha256": hashlib.sha256(payload).hexdigest(),
                        "bytes": len(payload), "top_level_length": length,
                        "top_level_type": shape})
    receipt = {"schema": "imperathen.articy.generic-export-intake/v1",
               "export_sha256": digest(source), "package_count": len(records),
               "packages": records, "provider_provenance_verified": False,
               "native_export_verified": False, "gameplay_merged": False,
               "savegame_compatible": False, "dialogue_links_verified": False,
               "branch_conditions_verified": False, "characters_voice_mapped": False,
               "notes": "Ruleset-dependent JSON shapes are deliberately unconverted until an authentic export is inspected."}
    (target / "receipt.json").write_text(json.dumps(receipt, ensure_ascii=False, indent=2) + "\n",
                                          encoding="utf-8")
    return receipt


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--destination", type=Path, required=True)
    args = parser.parse_args()
    try:
        receipt = audit(args.source, args.destination)
    except (OSError, ValueError, zipfile.BadZipFile, RuntimeError) as error:
        print("ARTICY_INTAKE_BLOCKED: " + type(error).__name__ + ": " + str(error),
              file=sys.stderr)
        return 2
    print("ARTICY_INTAKE_PASS: staged %d unverified JSON packages, native provenance and gameplay unapproved" %
          receipt["package_count"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
