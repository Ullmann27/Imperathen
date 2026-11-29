"""Reproduce the Valdora Taberna 01 in a fresh Blender 4.3+ / 5.x process.

  blender --background --factory-startup --python-exit-code 1 \
    --python tools/art/valdora_taberna01/build.py -- --output /absolute/empty/path

Cycles CPU is the default review renderer. --render-engine none produces the
same exported asset without pretending a visual review happened. Eevee is an
explicit option and needs a working graphics context. Originals are never read
or overwritten. Export/import, rendered views and device acceptance are distinct.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
import sys
from typing import Any

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
REVIEW_VIEWS = ("front", "rear", "side", "three_quarter", "cutaway", "rear_cutaway")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def configure_engine(scene: bpy.types.Scene, backend: str, samples: int) -> str:
    if backend == "none":
        return "NOT_REQUESTED"
    if backend == "cycles":
        if not bpy.app.build_options.cycles:
            raise RuntimeError("This Blender build has no Cycles support")
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = samples
        # Some distribution builds provide Cycles without OpenImageDenoise.
        # Keep this optional dependency out of the reproducible CPU path.
        scene.cycles.use_denoising = False
        return "CYCLES_CPU"
    # Blender 4.x uses EEVEE_NEXT; later builds can expose EEVEE again.
    # Assigning a supported RNA enum is a capability check, not a version guess.
    for identifier in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = identifier
            return identifier
        except TypeError:
            continue
    raise RuntimeError("No supported Eevee render engine is available")


class TechnicalReview:
    def __init__(self, output: Path, args: argparse.Namespace) -> None:
        self.output = output
        self.args = args
        self.records: list[dict[str, Any]] = []

    def __call__(self, scene: bpy.types.Scene, stage: str) -> None:
        if self.args.render_engine == "none" or (stage == "blockout" and not self.args.include_blockout):
            self.records.append({"stage": stage, "status": "NOT_REQUESTED"})
            return
        bpy.context.view_layer.update()
        meshes = [obj for obj in scene.objects if obj.type == "MESH"]
        if not meshes:
            raise RuntimeError("Technical review has no geometry")
        corners = [obj.matrix_world @ Vector(corner) for obj in meshes for corner in obj.bound_box]
        lower = Vector(tuple(min(v[i] for v in corners) for i in range(3)))
        upper = Vector(tuple(max(v[i] for v in corners) for i in range(3)))
        centre = (lower + upper) * 0.5
        radius = max((v - centre).length for v in corners)
        old_camera, old_world = scene.camera, scene.world
        hidden = {obj: obj.hide_render for obj in scene.objects}
        collection = bpy.data.collections.new("Technical_Review_Temporary")
        scene.collection.children.link(collection)
        camera_data = bpy.data.cameras.new("Technical_Review_50mm")
        camera = bpy.data.objects.new("Technical_Review_50mm", camera_data)
        collection.objects.link(camera)
        world = bpy.data.worlds.new("Technical_Review_5500K")
        world.use_nodes = True
        blackbody = world.node_tree.nodes.new("ShaderNodeBlackbody")
        blackbody.inputs["Temperature"].default_value = 5500.0
        background = world.node_tree.nodes.get("Background")
        world.node_tree.links.new(blackbody.outputs["Color"], background.inputs["Color"])
        background.inputs["Strength"].default_value = 0.8
        # An environment-lit diffuse studio creates no baked lighting in albedo.
        # A large soft area source supplies readable surface direction.
        light_data = bpy.data.lights.new("Technical_Review_Softbox", "AREA")
        light_data.energy = 1250.0
        light_data.shape = "DISK"
        light_data.size = 9.0
        light_data.use_nodes = True
        emission = light_data.node_tree.nodes.get("Emission")
        if emission is not None:
            lamp_temperature = light_data.node_tree.nodes.new("ShaderNodeBlackbody")
            lamp_temperature.inputs["Temperature"].default_value = 5500.0
            light_data.node_tree.links.new(lamp_temperature.outputs["Color"], emission.inputs["Color"])
        light = bpy.data.objects.new("Technical_Review_Softbox", light_data)
        collection.objects.link(light)
        light.location = centre + Vector((-7.0, -9.0, 12.0))
        light.rotation_euler = (centre - light.location).to_track_quat("-Z", "Y").to_euler()
        directions = {
            "front": Vector((0.0, -1.0, 0.09)),
            "rear": Vector((0.0, 1.0, 0.09)),
            "side": Vector((1.0, 0.0, 0.09)),
            "three_quarter": Vector((1.0, -1.35, 0.75)),
            "cutaway": Vector((0.8, -1.0, 1.2)),
            "rear_cutaway": Vector((0.0, 1.0, 1.35)),
        }
        try:
            for obj in hidden:
                if obj.type == "LIGHT":
                    obj.hide_render = True
            scene.camera = camera
            scene.world = world
            renderer = configure_engine(scene, self.args.render_engine, self.args.samples)
            scene.render.resolution_x = self.args.width
            scene.render.resolution_y = self.args.height
            scene.render.resolution_percentage = 100
            scene.render.threads_mode = "FIXED"
            scene.render.threads = self.args.threads
            scene.render.image_settings.file_format = "PNG"
            scene.render.image_settings.color_mode = "RGB"
            # media_type exists in some later versions, not Blender 4.3.
            if hasattr(scene.render.image_settings, "media_type"):
                scene.render.image_settings.media_type = "IMAGE"
            scene.render.film_transparent = False
            scene.view_settings.view_transform = "AgX"
            camera_data.lens = 50.0
            camera_data.sensor_width = 36.0
            camera_data.clip_start = 0.05
            camera_data.clip_end = 500.0
            camera_data.dof.use_dof = True
            camera_data.dof.aperture_fstop = 11.0
            horizontal = 2.0 * math.atan(camera_data.sensor_width / (2.0 * camera_data.lens))
            vertical = 2.0 * math.atan(math.tan(horizontal * 0.5) * self.args.height / self.args.width)
            distance = radius / math.sin(min(horizontal, vertical) * 0.5) * 1.04
            selected = ("three_quarter",) if stage == "blockout" else self.args.views.split(",")
            for view in selected:
                for obj in meshes:
                    obj.hide_render = hidden[obj]
                cutaway_hidden: list[str] = []
                if view in {"cutaway", "rear_cutaway"}:
                    hidden_collections = {"02_Front", "07_Roof"} if view == "cutaway" else {"03_Back", "07_Roof"}
                    for obj in meshes:
                        if any(col.name in hidden_collections for col in obj.users_collection):
                            obj.hide_render = True
                            cutaway_hidden.append(obj.name)
                camera.location = centre + directions[view].normalized() * distance
                camera.rotation_euler = (centre - camera.location).to_track_quat("-Z", "Y").to_euler()
                camera_data.dof.focus_distance = distance
                path = self.output / f"taberna01_{stage}_{view}.png"
                scene.render.filepath = str(path)
                bpy.ops.render.render(write_still=True)
                if not path.is_file() or path.stat().st_size == 0:
                    raise RuntimeError(f"Missing rendered artifact {path.name}")
                self.records.append({
                    "stage": stage, "view": view, "status": "RENDERED_NOT_VISUALLY_ACCEPTED",
                    "file": path.name, "sha256": sha256(path), "renderer": renderer,
                    "resolution": [self.args.width, self.args.height], "samples": self.args.samples,
                    "camera_lens_mm": 50.0, "f_stop": 11.0, "lighting_kelvin": 5500,
                    "hidden_for_cutaway": cutaway_hidden,
                })
        finally:
            scene.camera, scene.world = old_camera, old_world
            for obj, was_hidden in hidden.items():
                obj.hide_render = was_hidden
            for obj in list(collection.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.collections.remove(collection)
            bpy.data.cameras.remove(camera_data)
            bpy.data.lights.remove(light_data)
            bpy.data.worlds.remove(world)


def validate_glb(path: Path) -> dict[str, Any]:
    # Reuse the repository's real binary validator; retain the stricter Taberna
    # PBR/ORM contract as an additional family-specific gate.
    sys.path.insert(0, str(HERE.parent))
    from inspect_meshy_glb import inspect_glb
    report = inspect_glb(path)
    if not report["static_binary_gate"]:
        raise RuntimeError("Final GLB binary/material gate failed")
    with path.open("rb") as stream:
        header = stream.read(12)
        magic, version, length = struct.unpack("<4sII", header)
        if (magic, version, length) != (b"glTF", 2, path.stat().st_size):
            raise RuntimeError("GLB header failed")
        size, kind = struct.unpack("<I4s", stream.read(8))
        if kind != b"JSON":
            raise RuntimeError("Missing JSON chunk")
        document = json.loads(stream.read(size))
    primitives = [p for mesh in document["meshes"] for p in mesh["primitives"]]
    required = {"POSITION", "NORMAL", "TANGENT", "TEXCOORD_0"}
    if any(not required <= set(primitive["attributes"]) for primitive in primitives):
        raise RuntimeError("Final GLB primitive contract failed")
    if any("uri" in image for image in document["images"]):
        raise RuntimeError("External image reference in GLB")
    for material in document["materials"]:
        pbr = material.get("pbrMetallicRoughness", {})
        mr = pbr.get("metallicRoughnessTexture", {}).get("index")
        ao = material.get("occlusionTexture", {}).get("index")
        if not pbr.get("baseColorTexture") or not material.get("normalTexture") or mr is None or ao is None:
            raise RuntimeError("PBR material contract failed: " + material["name"])
        if document["textures"][mr]["source"] != document["textures"][ao]["source"]:
            raise RuntimeError("ORM is not channel packed: " + material["name"])
    return report


def parse_arguments() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--render-engine", choices=("cycles", "eevee", "none"), default="cycles")
    parser.add_argument("--include-blockout", action="store_true")
    parser.add_argument("--views", default=",".join(REVIEW_VIEWS[:5]))
    parser.add_argument("--width", type=int, default=1100)
    parser.add_argument("--height", type=int, default=820)
    parser.add_argument("--samples", type=int, default=48)
    parser.add_argument("--threads", type=int, default=8)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if not args.views or any(view not in REVIEW_VIEWS for view in args.views.split(",")):
        parser.error("views must be a comma-separated subset of " + ",".join(REVIEW_VIEWS))
    if len(set(args.views.split(","))) != len(args.views.split(",")):
        parser.error("duplicate review views would overwrite an artifact")
    if not 64 <= args.width <= 4096 or not 64 <= args.height <= 4096:
        parser.error("review dimensions must be between 64 and 4096 pixels")
    if not 1 <= args.samples <= 4096 or not 1 <= args.threads <= 256:
        parser.error("invalid sample/thread count")
    return args


def main() -> None:
    args = parse_arguments()
    if not bpy.app.background or bpy.data.filepath or "--factory-startup" not in sys.argv:
        raise RuntimeError("Use --background --factory-startup; working scenes must never be replaced")
    if bpy.app.version < (4, 3, 0) or bpy.app.version >= (6, 0, 0):
        raise RuntimeError("This reproduction requires Blender 4.3+ or 5.x; capabilities are checked at runtime")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        raise RuntimeError("Output directory must be empty; no original or previous output is overwritten")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)
    review = TechnicalReview(out, args)
    namespace: dict[str, Any] = {"__name__": "__main__", "render_stage": review}
    reports: dict[str, Any] = {
        "building_id": "valdora_taberna_01",
        "blender_version": bpy.app.version_string,
        "source_sha256": {name: sha256(HERE / name) for name in ("build.py", "geometry.py", "materials.py")},
    }
    for filename in ("geometry.py", "materials.py"):
        source = (HERE / filename).read_text(encoding="utf-8")
        namespace["SOURCE"] = source
        exec(compile(source, str(HERE / filename), "exec"), namespace)
        reports[filename] = namespace["result"]
    glb = out / "valdora_taberna_01.glb"
    options = dict(filepath=str(glb), export_format="GLB", use_selection=False,
                   export_normals=True, export_tangents=True, export_texcoords=True,
                   export_yup=True, export_apply=False, export_animations=False,
                   export_skins=False, export_cameras=False, export_lights=False,
                   export_extras=True)
    if "FINISHED" not in bpy.ops.export_scene.gltf(**options):
        raise RuntimeError("Final export failed")
    reports["final_export"] = validate_glb(glb)
    reports["review_renders"] = review.records
    reports["godot_acceptance"] = "NOT_PERFORMED"
    reports["android_acceptance"] = "NOT_PERFORMED"
    reports["visual_acceptance"] = "NOT_PERFORMED"
    reports["historical_baseline"] = {
        "source": "hosted_revision2_report.json",
        "assembly_count_matches": reports["geometry.py"]["static_assemblies"] == 116,
        "triangle_count_matches": reports["final_export"]["triangles"] == 75818,
        "materials_match": reports["final_export"]["materials"] == 18,
        "embedded_image_count_matches": len(reports["final_export"]["images"]) == 54,
    }
    if not all(value for key, value in reports["historical_baseline"].items() if key != "source"):
        raise RuntimeError("Export differs from the known geometry/material inventory; inspect before acceptance")
    blend = out / "valdora_taberna_01.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    reports["blend_sha256"] = sha256(blend)
    (out / "build_report.json").write_text(json.dumps(reports, indent=2) + "\n", encoding="utf-8")
    (out / "SHA256SUMS.txt").write_text(
        "".join(f"{sha256(path)}  {path.name}\n" for path in sorted(out.iterdir()) if path.is_file()),
        encoding="utf-8",
    )
    print("TABERNA01_EXPORT_PASS", json.dumps({key: reports["final_export"][key] for key in ("sha256", "triangles", "materials", "primitives")}))


if __name__ == "__main__":
    main()
