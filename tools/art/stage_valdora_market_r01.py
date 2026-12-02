#!/usr/bin/env python3
"""Stage two pinned R01 GLBs, without extracting arbitrary paths or replacing originals."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import zipfile

EXPECTED = {
    "amphora_storage_lod1.glb": (2424872, "1f79a2505b0709e7ddb8e2fa08f9a6065948f616150beb3aff208e2cfd3f044c"),
    "crate_market_lod1.glb": (1634504, "25dabea1ead9fed5b41156ec153181593343cf33902030d67f30a637290ded96"),
}
DEST = Path("prototype/assets/authoring/valdora_r01_market")
PREFIXES = ("glb/", "IMPERATHEN_Valdora_Props_R01/glb/")


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def stage(archive: Path, repo_root: Path) -> dict:
    root = repo_root.resolve(strict=True)
    if not (root / "prototype/project.godot").is_file():
        raise ValueError("Not an IMPERATHEN checkout (prototype/project.godot missing)")
    data = {}
    with zipfile.ZipFile(archive) as z:
        for name, (size, sha) in EXPECTED.items():
            hits = [i for i in z.infolist() if i.filename in {p + name for p in PREFIXES}]
            if len(hits) != 1 or hits[0].file_size != size:
                raise ValueError(f"Missing, duplicate or wrong-sized archive member: {name}")
            with z.open(hits[0]) as src:
                payload = src.read(size + 1)
            if len(payload) != size or digest(payload) != sha:
                raise ValueError(f"Original asset hash mismatch: {name}")
            data[name] = payload
    dest = root / DEST
    for p in (dest, *dest.parents):
        if p == root:
            break
        if p.is_symlink():
            raise ValueError(f"Symlink in destination: {p}")
    if not dest.resolve().is_relative_to(root):
        raise ValueError("Destination escapes checkout")
    unchanged = []
    for name, payload in data.items():
        p = dest / name
        if p.is_symlink() or (p.exists() and (not p.is_file() or p.stat().st_size != len(payload) or digest(p.read_bytes()) != EXPECTED[name][1])):
            raise FileExistsError(f"Different existing file; refusing overwrite: {p}")
        if p.exists():
            unchanged.append(name)
    dest.mkdir(parents=True, exist_ok=True)
    created = []
    try:
        for name, payload in data.items():
            if name in unchanged:
                continue
            p = dest / name
            with p.open("xb") as out:
                created.append(p)
                out.write(payload)
            if digest(p.read_bytes()) != EXPECTED[name][1]:
                raise OSError(f"Readback failed: {p}")
    except BaseException:
        for p in created:
            p.unlink(missing_ok=True)
        raise
    return {"staged": [p.name for p in created], "already_identical": unchanged,
            "sha256": {name: EXPECTED[name][1] for name in data}, "runtime_ready": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--repo-root", type=Path, default=Path.cwd())
    args = parser.parse_args()
    print(json.dumps(stage(args.archive, args.repo_root), indent=2))
