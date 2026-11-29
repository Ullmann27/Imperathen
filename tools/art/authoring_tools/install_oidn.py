#!/usr/bin/env python3
"""Install or verify the official, pinned OIDN 2.5.1 Linux release locally."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import tarfile
import urllib.request

VERSION = "2.5.1"
NAME = "oidn-2.5.1.x86_64.linux"
URL = "https://github.com/RenderKit/oidn/releases/download/v2.5.1/" + NAME + ".tar.gz"
SHA = "743c3e2aff8c220d5d70fe6cb970fb3d36f2702d2693c61d1d148e404cf37cd6"


def checksum(stream):
    h = hashlib.sha256()
    while data := stream.read(1024 * 1024): h.update(data)
    return h.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    args = parser.parse_args()
    root = args.root.resolve()
    root.mkdir(parents=True, exist_ok=True)
    archive = root / (NAME + ".tar.gz")
    if not archive.exists():
        partial = archive.with_suffix(".gz.part")
        try:
            with urllib.request.urlopen(URL, timeout=90) as source, partial.open("wb") as target:
                total = 0
                while data := source.read(1024 * 1024):
                    total += len(data)
                    if total > 100 * 1024 * 1024: raise RuntimeError("100 MiB download limit exceeded")
                    target.write(data)
            with partial.open("rb") as source:
                if checksum(source) != SHA: raise RuntimeError("Official release digest mismatch")
            partial.replace(archive)
        finally:
            partial.unlink(missing_ok=True)
    with archive.open("rb") as source:
        if checksum(source) != SHA: raise RuntimeError("Official release digest mismatch")
    files = []
    with tarfile.open(archive, "r:gz") as package:
        members = package.getmembers()
        if sum(member.size for member in members) > 300 * 1024 * 1024:
            raise RuntimeError("300 MiB extraction limit exceeded")
        for member in members:
            relative = PurePosixPath(member.name)
            if relative.is_absolute() or ".." in relative.parts or relative.parts[0] != NAME:
                raise RuntimeError("Unexpected package path")
        if not (root / NAME).exists(): package.extractall(root, filter="data")
        for member in members:
            if not member.isfile(): continue
            target = root / member.name
            if not target.resolve().is_relative_to(root): raise RuntimeError("External installed file")
            with package.extractfile(member) as source: expected = checksum(source)
            with target.open("rb") as source: actual = checksum(source)
            if actual != expected: raise RuntimeError("Installed file differs: " + member.name)
            files.append({"path": member.name, "sha256": actual, "bytes": member.size})
    receipt = {"version": VERSION, "source_url": URL, "source_sha256": SHA,
        "source_bytes": archive.stat().st_size, "license": "Apache-2.0; bundled third-party notices retained",
        "verified_files": files, "binary": str(root / NAME / "bin/oidnDenoise")}
    (root / "verified_install.json").write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps({"version": VERSION, "verified_files": len(files), "binary": receipt["binary"]}))


if __name__ == "__main__": main()
