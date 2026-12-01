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
    if not 64 <= size <= MAX_BYTES:
        raise ValueError(f"Invalid GLB size: {path.name} ({size})")
    with path.open("rb") as handle:
        header = handle.read(20)
        if len(header) != 20:
            raise ValueError("Truncated GLB header")
        magic, version, declared, length, chunk = struct.unpack("<4sIII4s", header)
        if magic != b"glTF" or version != 2 or declared != size or chunk != b"JSON":
            raise ValueError("Invalid GLB v2 header")
        if length == 0 or length % 4 or length > min(size - 28, 20_000_000):
            raise ValueError("Invalid JSON chunk length")
        model = json.loads(handle.read(length).decode("utf-8"))
        binary_header = handle.read(8)
        if len(binary_header) != 8:
            raise ValueError("Missing embedded geometry buffer")
        binary_length, binary_type = struct.unpack("<I4s", binary_header)
        if binary_type != b"BIN\\x00" or binary_length <= 0 or 28 + length + binary_length != size:
            raise ValueError("Invalid embedded GLB binary chunk")
    if model.get("asset", {}).get("version") != "2.0":
        raise ValueError("Invalid glTF asset version")
    buffers, views = model.get("buffers", []), model.get("bufferViews", [])
    if len(buffers) != 1 or not isinstance(views, list) or "uri" in buffers[0]:
        raise ValueError("GLB must contain one embedded buffer")
    declared_bin = buffers[0].get("byteLength")
    if not isinstance(declared_bin, int) or not declared_bin <= binary_length <= declared_bin + 3:
        raise ValueError("Embedded buffer byte length mismatch")
    for view in views:
        if not isinstance(view, dict) or view.get("buffer") != 0:
            raise ValueError("External or malformed bufferView")
        offset, count = view.get("byteOffset", 0), view.get("byteLength")
        if not isinstance(offset, int) or not isinstance(count, int) or offset < 0 or count <= 0 or offset + count > declared_bin:
            raise ValueError("Out-of-range bufferView")
    meshes, accessors, materials = (model.get(k, []) for k in ("meshes", "accessors", "materials"))
    images = model.get("images", [])
    if not meshes or not materials or not isinstance(accessors, list) or not images:
        raise ValueError("Real textured meshes with embedded images and materials required")
    for accessor in accessors:
        view = accessor.get("bufferView") if isinstance(accessor, dict) else None
        if not isinstance(view, int) or not 0 <= view < len(views):
            raise ValueError("Missing embedded accessor bufferView")
    for image in images:
        index = image.get("bufferView")
        if not isinstance(index, int) or not 0 <= index < len(views) or image.get("uri"):
            raise ValueError("Missing embedded texture or external image")
    triangles = 0
    for mesh in meshes:
        for primitive in mesh.get("primitives", []):
            if primitive.get("mode", 4) != 4:
                raise ValueError("Only GL_TRIANGLES admitted")
            position = primitive.get("attributes", {}).get("POSITION")
            if not isinstance(position, int) or not 0 <= position < len(accessors) or accessors[position].get("type") != "VEC3":
                raise ValueError("Missing VEC3 position accessor")
            index = primitive.get("indices", position)
            if not isinstance(index, int) or not 0 <= index < len(accessors):
                raise ValueError("Missing or invalid index accessor")
            count = accessors[index].get("count")
            if not isinstance(count, int) or count < 3 or count % 3:
                raise ValueError("Invalid triangle count")
            if "material" not in primitive or not 0 <= primitive["material"] < len(materials):
                raise ValueError("Invalid material reference")
            triangles += count // 3
    if triangles <= 0:
        raise ValueError("Empty triangle mesh")
    return {"size_bytes": size, "sha256": sha256(path), "triangles": triangles,
            "meshes": len(meshes), "materials": len(materials), "images": len(images),
            "embedded_bin_bytes": declared_bin}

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
