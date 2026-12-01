#!/usr/bin/env python3
"""Blender isolated LOD bake for one imported Runway GLB.

Invoke: blender -b --python tools/art/runway_lod_bake.py -- --source A.glb --out B.glb --ratio 0.30 --texture-max 1024 --report B.json
Original GLB is never mutated. Neither collider nor physical scale is inferred.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import sys

def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def bake(source: Path, target: Path, report: Path, ratio: float, texture_max: int):
    import bpy
    if not source.is_file() or source.resolve() == target.resolve():
        raise ValueError("Source must exist and output must be separate")
    if target.exists() or report.exists():
        raise FileExistsError("Refusing to overwrite an existing original or LOD")
    if not (0.03 <= ratio <= 1.0) or texture_max not in (512, 1024, 2048):
        raise ValueError("Unsupported LOD ratio or texture size")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source.resolve()))
    mesh_objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not mesh_objects:
        raise ValueError("No imported meshes")
    original_faces = sum(len(obj.data.polygons) for obj in mesh_objects)
    if original_faces < 1:
        raise ValueError("No imported triangles")
    for obj in mesh_objects:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        if ratio < 0.999 and len(obj.data.polygons) > 24:
            decimate = obj.modifiers.new("RunwayLOD_Decimation", "DECIMATE")
            decimate.decimate_type = "COLLAPSE"
            decimate.ratio = ratio
            bpy.ops.object.modifier_apply(modifier=decimate.name)
        obj.select_set(False)
    seen = set()
    changed_images = []
    for material in bpy.data.materials:
        if not material.use_nodes:
            continue
        for node in material.node_tree.nodes:
            if node.type != "TEX_IMAGE" or node.image is None:
                continue
            image = node.image
            if image.name in seen or image.source != "FILE" or image.size[0] < 1 or image.size[1] < 1:
                continue
            seen.add(image.name)
            width, height = image.size[:2]
            scale = min(1.0, texture_max / max(width, height))
            if scale < 1.0:
                image.scale(max(1, round(width * scale)), max(1, round(height * scale)))
                changed_images.append({"image": image.name, "from": [width, height], "to": list(image.size[:2])})
    faces_after = sum(len(obj.data.polygons) for obj in mesh_objects)
    if faces_after < 1 or faces_after > original_faces:
        raise ValueError("LOD mesh count invalid")
    target.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(target.resolve()), export_format="GLB",
                              export_materials="EXPORT", export_image_format="AUTO")
    if not target.is_file() or target.stat().st_size < 32:
        raise ValueError("Blender export did not create an intact GLB")
    receipt = {"schema": "imperathen.runway3d.lod-bake/v1",
               "original_sha256": digest(source), "lod_sha256": digest(target),
               "original_triangles": original_faces, "lod_triangles": faces_after,
               "requested_ratio": ratio, "texture_max": texture_max,
               "changed_images": changed_images, "physical_scale_reviewed": False,
               "colliders_reviewed": False, "gameplay_reviewed": False,
               "device_graphics_reviewed": False}
    report.parent.mkdir(parents=True, exist_ok=True)
    report.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print("RUNWAY3D_LOD_BAKED " + json.dumps(receipt))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--ratio", type=float, required=True)
    parser.add_argument("--texture-max", type=int, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    try:
        bake(args.source, args.out, args.report, args.ratio, args.texture_max)
    except Exception as error:
        print(f"RUNWAY3D_LOD_BLOCKED: {type(error).__name__}: {error}", file=sys.stderr)
        raise SystemExit(2)

if __name__ == "__main__":
    main()
