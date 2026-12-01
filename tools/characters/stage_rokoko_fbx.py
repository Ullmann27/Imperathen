#!/usr/bin/env python3
"""Stage a binary Rokoko Studio FBX source; never approve runtime animation."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import stat
import struct
import sys

MAGIC = b"Kaydara FBX Binary  \x00\x1a\x00"
MAX_BYTES = 128 * 1024 * 1024
ID_PATTERN = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,127}")


def inspect_header(data: bytes) -> int:
    if len(data) < 40 or not data.startswith(MAGIC):
        raise ValueError("Expected binary FBX, not a preview, URL or ASCII file")
    version, = struct.unpack_from("<I", data, len(MAGIC))
    if not 7100 <= version <= 7700:
        raise ValueError("Unsupported FBX version; export binary FBX 2011-2017")
    offset = len(MAGIC) + 4
    layout = "<QQQB" if version >= 7500 else "<IIIB"
    header_end = offset + struct.calcsize(layout)
    if len(data) < header_end:
        raise ValueError("Truncated FBX node header")
    end, count, size, name_size = struct.unpack_from(layout, data, offset)
    if (name_size == 0 or count > size or end > len(data)
            or end < header_end + name_size + size):
        raise ValueError("Invalid first FBX node bounds")
    return version


def stage(source: Path, destination: Path, expected_sha256: str, clip_id: str) -> dict:
    if not re.fullmatch(r"[0-9a-fA-F]{64}", expected_sha256):
        raise ValueError("Supply the SHA-256 of the original exported file")
    if not ID_PATTERN.fullmatch(clip_id):
        raise ValueError("Supply a non-secret stable clip identifier")
    if source.suffix.lower() != ".fbx" or source.is_symlink():
        raise ValueError("Expected a regular .fbx source, not a symlink")
    info = source.stat()
    if not stat.S_ISREG(info.st_mode) or not 0 < info.st_size <= MAX_BYTES:
        raise ValueError("FBX source outside size or file-type limits")
    with source.open("rb") as stream:
        data = stream.read(MAX_BYTES + 1)
    if len(data) != info.st_size or len(data) > MAX_BYTES:
        raise ValueError("FBX source changed or exceeds size limit")
    digest = hashlib.sha256(data).hexdigest()
    if digest != expected_sha256.lower():
        raise ValueError("Original FBX SHA-256 mismatch")
    version = inspect_header(data)
    runtime = Path(__file__).resolve().parents[2] / "prototype"
    if destination.resolve().is_relative_to(runtime):
        raise ValueError("Staging inside the gameplay project is not permitted")
    destination.mkdir(exist_ok=False)
    receipt = {
        "schema": "imperathen.rokoko.fbx-intake/v1",
        "source_provider_declared": "Rokoko Studio",
        "clip_id": clip_id,
        "source_sha256": digest,
        "bytes": len(data),
        "fbx_version": version,
        "staged_file": "source.fbx",
        "header_checked": True,
        "provider_provenance_verified": False,
        "animation_verified": False,
        "retargeted": False,
        "runtime_approved": False,
    }
    try:
        output = destination / "source.fbx"
        with output.open("xb") as stream:
            stream.write(data)
        with output.open("rb") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
                raise ValueError("FBX readback checksum mismatch")
        with (destination / "receipt.json").open("x", encoding="utf-8") as stream:
            json.dump(receipt, stream, indent=2)
            stream.write("\n")
    except BaseException:
        shutil.rmtree(destination)
        raise
    return receipt


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--destination", type=Path, required=True)
    parser.add_argument("--expected-sha256", required=True)
    parser.add_argument("--clip-id", required=True)
    args = parser.parse_args()
    try:
        stage(args.source, args.destination, args.expected_sha256, args.clip_id)
    except (OSError, ValueError, RuntimeError) as error:
        print(f"ROKOKO_INTAKE_BLOCKED: {error}", file=sys.stderr)
        return 2
    print("ROKOKO_INTAKE_PASS: source staged; skeletal and runtime review still required")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
