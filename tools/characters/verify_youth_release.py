#!/usr/bin/env python3
"""Check the staged Meshy village boy against the released boy before an APK uses him.

Owner decision of 11.12.2026: the APK workflow may use the boy from archive pin
b79405f4 only if model, rig and detail levels match the released boy, and it
must stop clearly when anything is missing. No other boy may stand in.

The released boy is recorded in story_player_youth_release.json: the archive
pin, the SHA-256 of all 32 files (four GLB levels, their textures and import
settings) and, per level, the mesh and rig the GLB itself declares. This
script reads the staged files only; it never fetches, never writes into the
project and never needs a credential. It fails if

- a file of the release is missing, is a link, or differs by one byte,
- another story_player_youth_* file lies next to them (an unreleased variant),
- a level's mesh (vertices, indices, shape keys, attributes), skin (joint
  names, hierarchy, inverse bind matrices), clips or materials differ from the
  release, or the four levels do not share one rig.

Exit 0 prints YOUTH_RELEASE_PASS; every failure prints YOUTH_RELEASE_FAIL lines
and exits 1.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REFERENCE = Path(__file__).with_name("story_player_youth_release.json")
DIRECTORY = ROOT / "prototype/assets/meshy/characters"
STAGER = Path(__file__).with_name("stage_combat_cast.py")
FAMILY = "story_player_youth"
LEVELS = 4


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    if len(data) < 20:
        raise ValueError(f"{path.name}: not a GLB file")
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2 or length != len(data):
        raise ValueError(f"{path.name}: not a complete glTF 2.0 binary")
    offset, chunks = 12, {}
    while offset + 8 <= len(data):
        size, kind = struct.unpack_from("<I4s", data, offset)
        chunks[kind] = data[offset + 8:offset + 8 + size]
        offset += 8 + size
    if b"JSON" not in chunks:
        raise ValueError(f"{path.name}: GLB has no JSON chunk")
    return json.loads(chunks[b"JSON"]), chunks.get(b"BIN\x00", b"")


def text_digest(value) -> str:
    return hashlib.sha256(json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode()).hexdigest()


def signature(path: Path) -> dict:
    """What a GLB level declares about its mesh and rig."""
    gltf, binary = read_glb(path)
    nodes = gltf.get("nodes", [])
    parents = {child: index for index, node in enumerate(nodes) for child in node.get("children", [])}
    skins = []
    for skin in gltf.get("skins", []):
        joints = skin["joints"]
        names = [nodes[i].get("name", "") for i in joints]
        hierarchy = [[nodes[i].get("name", ""), nodes[parents[i]].get("name", "") if i in parents else None] for i in joints]
        accessor = gltf["accessors"][skin["inverseBindMatrices"]]
        view = gltf["bufferViews"][accessor["bufferView"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        matrices = binary[start:start + accessor["count"] * 64]
        if len(matrices) != accessor["count"] * 64:
            raise ValueError(f"{path.name}: inverse bind matrices are truncated")
        skins.append({"joints": len(joints), "joint_names": names, "joint_names_sha256": text_digest(names),
                      "hierarchy_sha256": text_digest(hierarchy),
                      "inverse_bind_sha256": hashlib.sha256(matrices).hexdigest()})
    meshes = []
    for mesh in gltf.get("meshes", []):
        primitives = []
        for primitive in mesh.get("primitives", []):
            attributes = primitive.get("attributes", {})
            indices = primitive.get("indices")
            primitives.append({"vertices": gltf["accessors"][attributes["POSITION"]]["count"],
                               "indices": gltf["accessors"][indices]["count"] if indices is not None else 0,
                               "attributes": sorted(attributes), "shape_keys": len(primitive.get("targets", []))})
        meshes.append({"primitives": primitives, "shape_key_names": (mesh.get("extras") or {}).get("targetNames", [])})
    return {"skins": skins, "meshes": meshes,
            "animations": [animation.get("name", "") for animation in gltf.get("animations", [])],
            "materials": [material.get("name", "") for material in gltf.get("materials", [])],
            "images": len(gltf.get("images", []))}


def compare_level(level: int, found: dict, released: dict) -> list[str]:
    problems = []
    name = f"{FAMILY}_{level}.glb"
    if len(found["skins"]) != 1 or len(released["skins"]) != 1:
        problems.append(f"{name}: expected exactly one skin, found {len(found['skins'])}")
    else:
        skin, wanted = found["skins"][0], released["skins"][0]
        for key, label in (("joints", "joint count"), ("joint_names_sha256", "joint names"),
                           ("hierarchy_sha256", "joint hierarchy"), ("inverse_bind_sha256", "inverse bind matrices")):
            if skin[key] != wanted[key]:
                problems.append(f"{name}: rig differs from the release ({label})")
    if found["meshes"] != released["meshes"]:
        problems.append(f"{name}: mesh differs from the release (vertices, indices, attributes or shape keys)")
    for key in ("animations", "materials", "images"):
        if found[key] != released[key]:
            problems.append(f"{name}: {key} differ from the release")
    return problems


def approved_pin() -> str:
    match = re.search(r'^APPROVED_COMMIT = "([0-9a-f]{40})"$', STAGER.read_text(encoding="utf-8"), re.M)
    return match.group(1) if match else ""


def verify(reference: dict, directory: Path) -> tuple[list[str], dict]:
    problems: list[str] = []
    if reference.get("family") != FAMILY:
        return [f"reference is not the release of {FAMILY}"], {}
    pin = reference.get("archive", {}).get("commit", "")
    if not re.fullmatch(r"[0-9a-f]{40}", pin) or pin != approved_pin():
        problems.append("reference pin is not the owner-approved archive pin of stage_combat_cast.py")
    files: dict = reference.get("files", {})
    expected_models = [f"{FAMILY}_{level}.glb" for level in range(LEVELS)]
    if sorted(name for name in files if name.endswith(".glb")) != expected_models or len(files) != 32:
        problems.append("reference does not list four model levels with 32 files")
    if not directory.is_dir():
        return problems + [f"staged directory is missing: {directory}"], {}
    for name, sha in sorted(files.items()):
        path = directory / name
        if path.is_symlink() or not path.is_file():
            problems.append(f"{name}: missing or not a regular file")
        elif digest(path) != sha:
            problems.append(f"{name}: bytes differ from the release")
    extra = sorted(path.name for path in directory.glob(f"{FAMILY}_*")
                   if path.name not in files and not path.name.endswith(".uid"))
    for name in extra:
        problems.append(f"{name}: not part of the release (no other boy or variant may lie next to him)")
    levels = []
    released_levels = reference.get("levels", [])
    if len(released_levels) != LEVELS:
        problems.append("reference does not describe four levels")
    for level in range(LEVELS):
        path = directory / f"{FAMILY}_{level}.glb"
        if not path.is_file() or path.is_symlink() or level >= len(released_levels):
            continue
        try:
            found = signature(path)
        except (ValueError, KeyError, IndexError, json.JSONDecodeError, struct.error) as error:
            problems.append(f"{path.name}: unreadable GLB ({error})")
            continue
        problems += compare_level(level, found, released_levels[level])
        levels.append(found)
    if len(levels) == LEVELS:
        rigs = {(level["skins"][0]["joint_names_sha256"], level["skins"][0]["hierarchy_sha256"],
                 level["skins"][0]["inverse_bind_sha256"]) for level in levels if len(level["skins"]) == 1}
        if len(rigs) != 1:
            problems.append("the four levels do not share one rig")
    summary = {"family": FAMILY, "commit": pin, "files": len(files), "levels": len(levels),
               "joints": levels[0]["skins"][0]["joints"] if levels and levels[0]["skins"] else 0,
               "vertices": [level["meshes"][0]["primitives"][0]["vertices"] for level in levels if level["meshes"]]}
    return problems, summary


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--reference", type=Path, default=REFERENCE)
    parser.add_argument("--directory", type=Path, default=DIRECTORY)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    try:
        reference = json.loads(args.reference.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        print(f"YOUTH_RELEASE_FAIL reference unreadable: {error}")
        return 1
    problems, summary = verify(reference, args.directory)
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps({"passed": not problems, "problems": problems, **summary}, indent=2) + "\n",
                               encoding="utf-8")
    for problem in problems:
        print("YOUTH_RELEASE_FAIL " + problem)
    if problems:
        print(f"YOUTH_RELEASE_FAIL {len(problems)} problem(s): the released boy is not staged; stopping")
        return 1
    print(f"YOUTH_RELEASE_PASS commit={summary['commit']} files={summary['files']} levels={summary['levels']} "
          f"joints={summary['joints']} vertices={summary['vertices']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
