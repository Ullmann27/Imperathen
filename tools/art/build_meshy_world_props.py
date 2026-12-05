#!/usr/bin/env python3
"""Build metric world props with three detail levels from Meshy sources.

No hosted generation, upload or paid conversion is performed. The sources are
the downloaded GLBs of the generation run (one mesh, one base-colour texture,
normalised to a unit box); they stay private and must match the SHA-256 of the
profile. Each prop gets its real size, its origin under the middle of its base
and the levels `<id>_0.glb`, `<id>_1.glb`, `<id>_2.glb`.

    blender -b -P tools/art/build_meshy_world_props.py -- --source-dir DIR [--only id,id]
    blender -b -P tools/art/build_meshy_world_props.py -- --source-dir DIR --kind buildings

`DIR/<source>/model.glb` is read for every profile entry.
Profiles: prototype/assets/meshy/world_prop_profiles.json
Report:   docs/20_meshy_assets/world-prop-build.json (merged per prop)

`--kind buildings` reads prototype/assets/meshy/world_building_profiles.json,
writes the levels to prototype/assets/meshy/buildings/ (private, not in the
public repository) and merges into docs/20_meshy_assets/world-building-build.json.
"""
from __future__ import annotations

import hashlib
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
MESHY = ROOT / "prototype/assets/meshy"
PROFILES = MESHY / "world_prop_profiles.json"
OUT = MESHY / "props"
REPORT = ROOT / "docs/20_meshy_assets/world-prop-build.json"
# Share of the source triangles and edge of the square texture per level.
LEVELS = ((1.0, 1024), (0.45, 512), (0.16, 256))
AXIS = {"length": 0, "depth": 1, "height": 2}
# kind -> profiles, output folder, report, profile key, report schema
KINDS = {
    "props": (PROFILES, OUT, REPORT, "props", "imperathen.meshy-world-props/v1"),
    "buildings": (MESHY / "world_building_profiles.json", MESHY / "buildings",
                  ROOT / "docs/20_meshy_assets/world-building-build.json", "buildings",
                  "imperathen.meshy-world-buildings/v1"),
}


def digest(path: Path) -> str:
    block = hashlib.sha256()
    with open(path, "rb") as stream:
        for chunk in iter(lambda: stream.read(1 << 20), b""):
            block.update(chunk)
    return block.hexdigest()


def bounds(obj) -> tuple[Vector, Vector]:
    points = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
    low = Vector((min(p.x for p in points), min(p.y for p in points), min(p.z for p in points)))
    high = Vector((max(p.x for p in points), max(p.y for p in points), max(p.z for p in points)))
    return low, high


def load(path: Path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if len(meshes) != 1:
        raise SystemExit(f"{path}: expected one mesh, found {len(meshes)}")
    body = meshes[0]
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    if body.parent is not None:
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    for other in list(bpy.context.scene.objects):
        if other is not body:
            bpy.data.objects.remove(other)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return body


def fit(body, profile: dict) -> None:
    """Real size from the one stated measure, turn about the vertical, base on the ground."""
    low, high = bounds(body)
    measure = next(name for name in AXIS if name in profile)
    factor = float(profile[measure]) / (high - low)[AXIS[measure]]
    body.scale = (factor, factor, factor)
    body.rotation_euler = (0.0, 0.0, math.radians(float(profile.get("yaw", 0.0))))
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    low, high = bounds(body)
    # A few stray vertices below the base must not lift the prop off the ground.
    heights = sorted(vertex.co.z for vertex in body.data.vertices)
    base = heights[min(len(heights) - 1, int(len(heights) * 0.002))]
    body.location = (-(low.x + high.x) * 0.5, -(low.y + high.y) * 0.5, -base - float(profile.get("sink", 0.0)))
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def triangles(body) -> int:
    return sum(len(polygon.vertices) - 2 for polygon in body.data.polygons)


def export(body, name: str, ratio: float, edge: int, path: Path) -> dict:
    copy = body.copy()
    copy.data = body.data.copy()
    bpy.context.scene.collection.objects.link(copy)
    body.hide_set(True)
    body.select_set(False)
    bpy.context.view_layer.objects.active = copy
    copy.select_set(True)
    if ratio < 1.0:
        modifier = copy.modifiers.new("Level", "DECIMATE")
        modifier.ratio = ratio
        bpy.ops.object.modifier_apply(modifier="Level")
    copy.name = name
    copy.data.name = name
    for image in bpy.data.images:
        if image.size[0] > edge:
            image.scale(edge, edge)
    for material in copy.data.materials:
        shader = material.node_tree.nodes.get("Principled BSDF") if material and material.use_nodes else None
        if shader is not None:
            shader.inputs["Roughness"].default_value = 0.88
            shader.inputs["Metallic"].default_value = 0.0
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=True,
                              export_image_format="JPEG", export_jpeg_quality=86, export_yup=True,
                              export_animations=False, export_skins=False, export_morph=False)
    result = {"file": path.name, "triangles": triangles(copy), "texture_px": edge, "bytes": path.stat().st_size,
              "sha256": digest(path)}
    bpy.data.objects.remove(copy)
    body.hide_set(False)
    return result


def main() -> None:
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    source_dir = Path(args[args.index("--source-dir") + 1])
    only = set(args[args.index("--only") + 1].split(",")) if "--only" in args else None
    kind = args[args.index("--kind") + 1] if "--kind" in args else "props"
    if kind not in KINDS:
        raise SystemExit(f"--kind must be one of {sorted(KINDS)}")
    profiles_path, out_dir, report_path, key, schema = KINDS[kind]
    profiles = json.loads(profiles_path.read_text())[key]
    report = json.loads(report_path.read_text()) if report_path.exists() else {"schema": schema, key: {}}
    for name, profile in profiles.items():
        if only is not None and name not in only:
            continue
        source = source_dir / profile["source"] / "model.glb"
        if not source.is_file():
            print(f"WORLD_PROP_MISSING {name}: {source}")
            continue
        found = digest(source)
        if found != profile["sha256"]:
            raise SystemExit(f"{name}: source hash {found} does not match the profile")
        levels = []
        size = None
        # The texture is scaled down in place, so the levels are built in order.
        for level, (ratio, edge) in enumerate(LEVELS):
            body = load(source)
            fit(body, profile)
            low, high = bounds(body)
            size = [round(value, 3) for value in (high.x - low.x, high.z - low.z, high.y - low.y)]
            levels.append(export(body, name, ratio, edge, out_dir / f"{name}_{level}.glb"))
        report[key][name] = {"source_sha256": found, "size_m_xyz_godot": size, "levels": levels}
        print(f"WORLD_PROP_BUILT {name} size={size} triangles={[level['triangles'] for level in levels]}")
    report_path.write_text(json.dumps(report, indent=1, sort_keys=True) + "\n")


main()
