#!/usr/bin/env python3
"""Fail-closed intake of real Runway 3D GLB files, without mutating Godot runtime."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import struct
import sys

MAX_BYTES = 300_000_000

def sha256(path: Path) -> str:
    with path.open("rb") as handle:
        return hashlib.file_digest(handle, "sha256").hexdigest()

def inspect(path: Path) -> dict:
    size = path.stat().st_size
    if not 32 <= size <= MAX_BYTES:
        raise ValueError(f"Invalid GLB size: {path.name} ({size})")
    with path.open("rb") as handle:
        magic, version, declared, length, chunk = struct.unpack("<4sIII4s", handle.read(20))
        if magic != b"glTF" or version != 2 or declared != size or chunk != b"JSON":
            raise ValueError("Invalid GLB v2 header")
        if length > min(size - 20, 20_000_000):
            raise ValueError("Invalid JSON chunk length")
        model = json.loads(handle.read(length).decode("utf-8"))
    if model.get("asset", {}).get("version") != "2.0":
        raise ValueError("Invalid glTF asset version")
    meshes, accessors, materials = (model.get(k, []) for k in ("meshes", "accessors", "materials"))
    if not meshes or not materials or not isinstance(accessors, list):
        raise ValueError("Textured meshes with materials required")
    triangles = 0
    for mesh in meshes:
        for primitive in mesh.get("primitives", []):
            if primitive.get("mode", 4) != 4:
                raise ValueError("Only GL_TRIANGLES admitted")
            index = primitive.get("indices", primitive.get("attributes", {}).get("POSITION"))
            if not isinstance(index, int) or not 0 <= index < len(accessors):
                raise ValueError("Missing or invalid accessor")
            count = accessors[index].get("count")
            if not isinstance(count, int) or count < 3 or count % 3:
                raise ValueError("Invalid triangle count")
            if "material" not in primitive or not 0 <= primitive["material"] < len(materials):
                raise ValueError("Invalid material reference")
            triangles += count // 3
    if triangles <= 0:
        raise ValueError("Empty mesh")
    for image in model.get("images", []):
        if "uri" in image and not str(image["uri"]).startswith("data:"):
            raise ValueError("GLB contains an external texture URL")
    return {"size_bytes": size, "sha256": sha256(path), "triangles": triangles,
            "meshes": len(meshes), "materials": len(materials), "images": len(model.get("images", []))}

def stage(manifest: Path, source: Path, output: Path) -> dict:
    catalog = json.loads(manifest.read_text(encoding="utf-8"))
    entries = catalog.get("assets", [])
    if len(entries) != 9 or len(set(a.get("id") for a in entries)) != 9:
        raise ValueError("All nine distinct Runway assets must be present")
    if source.resolve() == output.resolve() or output.exists():
        raise ValueError("Output must be new and separate from originals")
    checked = []
    for entry in entries:
        slug = entry["id"]
        if not slug.isascii() or not slug.replace("_", "").isalnum():
            raise ValueError("Unsafe asset id")
        original = source / (slug + ".glb")
        if not original.is_file() or original.is_symlink():
            raise FileNotFoundError(f"Missing original GLB: {original}")
        checked.append({"id": slug, "runway_task_id": entry["task_id"],
                        **inspect(original), "status": "needs_lod_collision_visual_and_android_qa"})
    output.mkdir(parents=True)
    for result in checked:
        name = result["id"] + ".glb"
        destination = output / name
        shutil.copyfile(source / name, destination)
        if sha256(destination) != result["sha256"]:
            raise ValueError("Copied original failed hash readback")
    receipt = {"schema": "imperathen.runway3d.intake/v1",
               "assets": checked, "game_integration_verified": False,
               "android_apk_verified": False, "original_character_rigs_modified": False}
    (output / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    return receipt

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--source-dir", type=Path, required=True)
    parser.add_argument("--stage-dir", type=Path, required=True)
    args = parser.parse_args()
    try:
        result = stage(args.manifest, args.source_dir, args.stage_dir)
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"RUNWAY3D_INTAKE_BLOCKED: {type(error).__name__}: {error}", file=sys.stderr)
        return 2
    print(f"RUNWAY3D_INTAKE_PASS: {len(result['assets'])} sources staged, game QA pending")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
