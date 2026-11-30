"""Blender CPU diagnostic cutaway of a real GLB and its measured door probes.

Use a fresh process, e.g. blender --background --factory-startup
--python-exit-code 1 --python this_file.py -- --asset asset.glb
--engine-report godot_report.json --output overview.png.
Roof assemblies are hidden for this view only. The GLB is never rewritten.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

ROOF_NAMES = ("TAB_Gable_plaster", "TAB_Imbrices", "TAB_Rafters", "TAB_Ridge_beam",
              "TAB_Ridge_tiles", "TAB_Roof_underlay", "TAB_Tegulae", "TAB_Tie_beams",
              "TAB_Porch_tiles", "TAB_Porch_header")


def indicator_material(name: str, color: tuple[float, float, float, float]) -> bpy.types.Material:
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = color
    emission.inputs["Strength"].default_value = 0.8
    material.node_tree.links.new(emission.outputs["Emission"], output.inputs["Surface"])
    return material


def line(name: str, points: list[tuple[float, float, float]], material: bpy.types.Material, closed: bool = False) -> None:
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = 0.016
    curve.bevel_resolution = 2
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for target, point in zip(spline.points, points):
        target.co = (*point, 1.0)
    spline.use_cyclic_u = closed
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    curve.materials.append(material)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset", type=Path, required=True)
    parser.add_argument("--engine-report", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if bpy.data.filepath or args.output.exists():
        raise RuntimeError("Use a fresh process and a new output file")
    original_sha = hashlib.sha256(args.asset.read_bytes()).hexdigest()
    engine = json.loads(args.engine_report.read_text(encoding="utf-8"))
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    if "FINISHED" not in bpy.ops.import_scene.gltf(filepath=str(args.asset.resolve())):
        raise RuntimeError("GLB import failed")
    hidden = []
    for obj in bpy.context.scene.objects:
        if obj.name.startswith(ROOF_NAMES):
            obj.hide_render = True
            hidden.append(obj.name)
    colors = {
        "clear": indicator_material("Measured clear", (0.03, 0.8, 0.26, 1)),
        "blocked": indicator_material("Measured obstruction", (1, 0.025, 0.015, 1)),
    }
    grouped: dict[str, list[dict]] = {}
    for probe in engine.get("capsule_probes", []):
        if probe["expected_clear"]:
            grouped.setdefault(probe["name"].split("_lane_")[0], []).append(probe)
    for name, probes in grouped.items():
        center = next(probe for probe in probes if probe["name"].endswith("+0.00"))
        material = colors["clear" if all(probe["passed"] for probe in probes) else "blocked"]
        # Blender import converts glTF (x,y,z) to Blender (x,-z,y).
        start = (center["from"][0], -center["from"][2], 1.30)
        end = (center["to"][0], -center["to"][2], 1.30)
        line(name + "_sweep", [start, end], material)
        for index, point in enumerate((start, end)):
            radius = center["radius"]
            points = [(point[0] + radius * math.cos(i * math.tau / 48),
                       point[1] + radius * math.sin(i * math.tau / 48), point[2]) for i in range(48)]
            line(f"{name}_capsule_{index}", points, material, True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    # CPU rendering also works on Blender builds without OpenImageDenoise.
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 1200
    scene.render.resolution_y = 1000
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.45, 0.48, 0.52, 1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.65
    light = bpy.data.lights.new("Diagnostic softbox", "AREA")
    light.energy = 1800
    light.shape = "DISK"
    light.size = 10
    obj = bpy.data.objects.new(light.name, light)
    scene.collection.objects.link(obj)
    obj.location = (-3, -2, 10)
    camera = bpy.data.cameras.new("Diagnostic top view")
    camera.type = "ORTHO"
    camera.ortho_scale = 13.2
    obj = bpy.data.objects.new(camera.name, camera)
    scene.collection.objects.link(obj)
    obj.location = (0, -0.5, 20)
    obj.rotation_euler = (Vector((0, -0.5, 0)) - obj.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = obj
    args.output.parent.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(args.output.resolve())
    bpy.ops.render.render(write_still=True)
    if not args.output.is_file() or hashlib.sha256(args.asset.read_bytes()).hexdigest() != original_sha:
        raise RuntimeError("Render missing or source asset changed")
    print("ASSET_DIAGNOSTIC_RENDER_PASS " + json.dumps({"output": args.output.name,
          "source_sha256": original_sha, "hidden_for_cutaway": hidden, "probe_groups": len(grouped),
          "note": "Diagnostic roof-hidden Blender render, not gameplay or Android acceptance"}))


if __name__ == "__main__":
    main()
