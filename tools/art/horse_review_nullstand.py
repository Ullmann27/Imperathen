#!/usr/bin/env python3
"""Reproducible Cycles review of the existing textured IMPERATHEN horse.

Run in Blender 4.3.2:
  blender --background --factory-startup --threads 4 --python-exit-code 1 \
    --python tools/art/horse_review_nullstand.py -- \
    --source prototype/assets/meshy/mounts/mount_legacy_bay_horse_0.glb \
    --output /absolute/new-output-directory --threads 4 --samples 160 \
    --preview-width 1600 --width 2880 --height 2160 --save-blend \
    --oidn-root /tmp/imperathen-horse-nullstand/oidn

The input is an existing textured project LOD0 derivative of the registered
Meshy horse. It is not a newly downloaded canonical Meshy export. Render
geometry, original PBR images and material connections remain unchanged.
The collision helper is hidden in this temporary studio only.
These outputs are source-asset renders, not game screenshots or device tests.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import struct
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import bpy
import _cycles
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector


SOURCE_SHA256 = "42c1ce14fa361c645a5422c575d811176bb05e01fd2094d7dcd861c436c748a7"
RIGGED_DERIVATIVE_SHA256 = "843ad18683a8e5ee95eae765b61f402d943a724d0cae79c49bbe5189d5f0b361"
MESHY_TASK_ID = "01a208ff-057d-73d6-8f70-1c3636ccaf6f"
SEED = 20261129
OIDN_ARCHIVE_SHA256 = "743c3e2aff8c220d5d70fe6cb970fb3d36f2702d2693c61d1d148e404cf37cd6"


def sha256(path: Path) -> str:
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(chunk)
    return result.hexdigest()


def arguments() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--width", type=int, default=2880)
    parser.add_argument("--height", type=int, default=2160)
    parser.add_argument("--preview-width", type=int, default=1600)
    parser.add_argument("--samples", type=int, default=160)
    parser.add_argument("--preview-samples", type=int, default=24)
    parser.add_argument("--threads", type=int, default=4)
    parser.add_argument("--save-blend", action="store_true")
    parser.add_argument("--oidn-root", type=Path, help="Root verified by authoring_tools/install_oidn.py")
    parser.add_argument("--tile-rows", type=int, default=256, help="Render strip height for every capture; 0 opts into a full-frame buffer")
    parser.add_argument("--tile-overlap", type=int, default=64, help="Extra context pixels on each strip edge for OIDN")
    parser.add_argument("--scratch-directory", type=Path, help="New disk-backed directory for disposable float intermediates")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    args = parser.parse_args(argv)
    if not 480 <= args.width <= 7680 or not 360 <= args.height <= 7680:
        parser.error("Final dimensions must be 480..7680 by 360..7680.")
    if not 480 <= args.preview_width <= args.width:
        parser.error("Preview width must be 480..final width.")
    if not 8 <= args.preview_samples <= args.samples <= 2048:
        parser.error("Samples must satisfy 8 <= preview samples <= final samples <= 2048.")
    if not 1 <= args.threads <= 32:
        parser.error("Threads must be 1..32.")
    if args.tile_rows != 0 and not 64 <= args.tile_rows <= args.height:
        parser.error("Tile rows must be 0 or 64..final height.")
    if not 16 <= args.tile_overlap <= 256:
        parser.error("Tile overlap must be 16..256.")
    if args.tile_rows and args.oidn_root is None:
        parser.error("The memory-bounded final-strip pipeline requires --oidn-root.")
    return args


def read_gltf(source: Path) -> dict[str, Any]:
    raw = source.read_bytes()
    if len(raw) < 20 or raw[:4] != b"glTF":
        raise ValueError("Input must be a real GLB, not a pointer or placeholder.")
    magic, version, total_length = struct.unpack_from("<4sII", raw, 0)
    if magic != b"glTF" or version != 2 or total_length != len(raw):
        raise ValueError("Invalid GLB version or declared byte length.")
    length, chunk_type = struct.unpack_from("<I4s", raw, 12)
    if chunk_type != b"JSON" or 20 + length > len(raw):
        raise ValueError("Missing or invalid GLB JSON chunk.")
    doc = json.loads(raw[20:20 + length])
    images = doc.get("images", [])
    if len(images) != 3 or any("uri" in image or "bufferView" not in image for image in images):
        raise ValueError("Expected the three existing embedded PBR images.")
    return {
        "asset": doc.get("asset", {}),
        "materials": doc.get("materials", []),
        "images": images,
        "animation_names": [entry.get("name", "") for entry in doc.get("animations", [])],
        "mesh_names": [entry.get("name", "") for entry in doc.get("meshes", [])],
    }


def serialize(value: Any) -> Any:
    if isinstance(value, (str, int, float, bool)) or value is None:
        if isinstance(value, float) and not math.isfinite(value):
            raise ValueError("Non-finite material input.")
        return value
    if hasattr(value, "name_full"):
        return {"datablock": value.name_full}
    if hasattr(value, "__iter__"):
        return [serialize(item) for item in value]
    raise TypeError("Unsupported material input: " + type(value).__name__)


def mesh_fingerprint(meshes: list[bpy.types.Object]) -> str:
    result = hashlib.sha256()
    for obj in sorted(meshes, key=lambda item: item.name):
        result.update(obj.name.encode("utf-8"))
        result.update(struct.pack("<16d", *(component for row in obj.matrix_world for component in row)))
        result.update(struct.pack("<III", len(obj.data.vertices), len(obj.data.polygons), len(obj.data.uv_layers)))
        for vertex in obj.data.vertices:
            result.update(struct.pack("<3f", *vertex.co))
        for face in obj.data.polygons:
            result.update(struct.pack("<I?I", len(face.vertices), face.use_smooth, face.material_index))
            result.update(struct.pack("<" + "I" * len(face.vertices), *face.vertices))
        for layer in obj.data.uv_layers:
            result.update(layer.name.encode("utf-8"))
            for loop in layer.data:
                result.update(struct.pack("<2f", *loop.uv))
        for slot in obj.material_slots:
            result.update((slot.material.name if slot.material else "<none>").encode("utf-8"))
    return result.hexdigest()


def material_snapshot(meshes: list[bpy.types.Object]) -> list[dict[str, Any]]:
    selected = {slot.material.name: slot.material for obj in meshes for slot in obj.material_slots if slot.material}
    rows: list[dict[str, Any]] = []
    for material_name, material in sorted(selected.items()):
        if not material.use_nodes:
            raise ValueError("Expected the existing imported node-based PBR material.")
        nodes: list[dict[str, Any]] = []
        for node in sorted(material.node_tree.nodes, key=lambda item: item.name):
            inputs: dict[str, Any] = {}
            for socket in node.inputs:
                if hasattr(socket, "default_value"):
                    inputs[socket.identifier] = serialize(socket.default_value)
            entry: dict[str, Any] = {"name": node.name, "type": node.bl_idname, "inputs": inputs}
            for attribute in ("operation", "blend_type", "uv_map", "space", "interpolation", "extension", "projection"):
                if hasattr(node, attribute):
                    entry[attribute] = serialize(getattr(node, attribute))
            if node.type == "TEX_IMAGE" and node.image:
                packed = node.image.packed_file
                if packed is None:
                    raise ValueError("Imported source texture unexpectedly lacks packed bytes.")
                entry["image"] = {
                    "name": node.image.name,
                    "size": list(node.image.size),
                    "colorspace": node.image.colorspace_settings.name,
                    "packed_sha256": hashlib.sha256(packed.data).hexdigest(),
                }
            nodes.append(entry)
        links = sorted(
            (link.from_node.name, link.from_socket.identifier, link.to_node.name, link.to_socket.identifier)
            for link in material.node_tree.links
        )
        rows.append({"name": material_name, "nodes": nodes, "links": links})
    return rows


def assert_pbr_links(meshes: list[bpy.types.Object]) -> None:
    material_set = {slot.material for obj in meshes for slot in obj.material_slots if slot.material}
    if len(material_set) != 1:
        raise ValueError("This source is expected to use one horse material.")
    for material in material_set:
        shader = next((node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED"), None)
        if shader is None:
            raise ValueError("Missing imported Principled BSDF.")
        for channel in ("Base Color", "Metallic", "Roughness", "Normal"):
            if not shader.inputs[channel].is_linked:
                raise ValueError("Missing original imported PBR link: " + channel)
        images = {node.image.name: node.image for node in material.node_tree.nodes
                  if node.type == "TEX_IMAGE" and node.image}
        if len(images) != 3 or sorted(tuple(image.size) for image in images.values()) != [
            (1024, 1024), (1024, 1024), (2048, 2048)
        ]:
            raise ValueError("Unexpected source PBR dimensions or image count.")


def point_at(obj: bpy.types.Object, target: Vector) -> None:
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


def add_area(name: str, position: Vector, target: Vector, watts: float, diameter: float, kelvin: float) -> dict[str, Any]:
    bpy.ops.object.light_add(type="AREA", location=position)
    light = bpy.context.object
    light.name = name
    light.data.shape = "DISK"
    light.data.size = diameter
    light.data.use_nodes = True
    emission = next((node for node in light.data.node_tree.nodes if node.type == "EMISSION"), None)
    if emission is None:
        raise ValueError("Expected Blender area-light emission node.")
    blackbody = light.data.node_tree.nodes.new("ShaderNodeBlackbody")
    blackbody.inputs["Temperature"].default_value = kelvin
    light.data.node_tree.links.new(blackbody.outputs["Color"], emission.inputs["Color"])
    light.data.energy = watts
    point_at(light, target)
    return {"name": name, "position": list(position), "watts": light.data.energy,
            "diameter_m": diameter, "blackbody_kelvin": kelvin}


def create_studio(center: Vector, floor_z: float, args: argparse.Namespace) -> dict[str, Any]:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.008
    scene.cycles.seed = SEED
    scene.cycles.use_denoising = bool(getattr(_cycles, "with_openimagedenoise", False)) and args.oidn_root is None
    if scene.cycles.use_denoising:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
        scene.cycles.denoising_input_passes = "RGB_ALBEDO_NORMAL"
        scene.cycles.denoising_prefilter = "ACCURATE"
    scene.cycles.max_bounces = 10
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 6
    scene.cycles.transparent_max_bounces = 8
    scene.render.threads_mode = "FIXED"
    scene.render.threads = args.threads
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.color_depth = "16"
    scene.render.image_settings.compression = 30
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0
    scene.world = bpy.data.worlds.new("REVIEW_ONLY_neutral_studio_fill")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (0.18, 0.18, 0.18, 1.0)
    background.inputs["Strength"].default_value = 0.65
    # A real curved studio backdrop removes the visible plane/world horizon.
    # It is review staging only and does not touch the imported animal.
    profile = [(-15.0, floor_z), (3.0, floor_z)]
    for step in range(1, 33):
        theta = step / 32.0 * math.pi * 0.5
        profile.append((3.0 + 3.0 * math.sin(theta), floor_z + 3.0 * (1.0 - math.cos(theta))))
    profile.append((6.0, floor_z + 14.0))
    vertices = [(x, y, z) for y, z in profile for x in (-100.0, 100.0)]
    faces = [(2 * row, 2 * row + 1, 2 * row + 3, 2 * row + 2) for row in range(len(profile) - 1)]
    floor_mesh = bpy.data.meshes.new("REVIEW_ONLY_cyclorama_mesh")
    floor_mesh.from_pydata(vertices, [], faces)
    floor_mesh.update()
    for face in floor_mesh.polygons:
        face.use_smooth = True
    floor = bpy.data.objects.new("REVIEW_ONLY_neutral_cyclorama", floor_mesh)
    scene.collection.objects.link(floor)
    # Align the sweep with the full-body camera. The previous perpendicular
    # sweep exposed a distant side edge in the upper-left corner.
    floor.rotation_euler.z = math.atan2(1.0, 0.70)
    floor_material = bpy.data.materials.new("REVIEW_ONLY_neutral_matte")
    floor_material.use_nodes = True
    shader = floor_material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (0.24, 0.24, 0.24, 1.0)
    shader.inputs["Roughness"].default_value = 0.82
    floor.data.materials.append(floor_material)
    lights = [
        add_area("REVIEW_ONLY_soft_key", center + Vector((3.0, -3.4, 3.9)), center, 1050.0, 3.7, 5500.0),
        add_area("REVIEW_ONLY_soft_fill", center + Vector((-3.2, -1.0, 2.0)), center, 580.0, 4.0, 6000.0),
        add_area("REVIEW_ONLY_edge_light", center + Vector((1.0, 3.0, 3.0)), center, 950.0, 3.0, 5500.0),
    ]
    bpy.ops.object.camera_add()
    camera = bpy.context.object
    camera.name = "REVIEW_ONLY_camera"
    camera.data.type = "PERSP"
    camera.data.lens = 50.0
    camera.data.sensor_width = 36.0
    camera.data.sensor_fit = "HORIZONTAL"
    camera.data.dof.use_dof = False
    camera.data.clip_start = 0.01
    camera.data.clip_end = 300.0
    scene.camera = camera
    return {"lights": lights, "camera_lens_mm": 50.0, "depth_of_field": False,
            "floor_z_m": floor_z, "environment_strength": 0.65,
            "backdrop": "real curved matte studio sweep",
            "backdrop_rotation_z_rad": floor.rotation_euler.z,
            "denoiser": "external OIDN 2.5.1" if args.oidn_root else ("OPENIMAGEDENOISE" if scene.cycles.use_denoising else "disabled")}


def verified_oidn(root: Path) -> dict[str, Any]:
    root = root.resolve()
    receipt_path = root / "verified_install.json"
    receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
    if receipt.get("version") != "2.5.1" or receipt.get("source_sha256") != OIDN_ARCHIVE_SHA256:
        raise ValueError("Unexpected OIDN version or release checksum.")
    files = receipt.get("verified_files", [])
    if len(files) < 10:
        raise ValueError("Incomplete OIDN installation receipt.")
    for entry in files:
        path = (root / entry["path"]).resolve()
        if not path.is_relative_to(root) or not path.is_file() or sha256(path) != entry["sha256"]:
            raise ValueError("OIDN installed file differs from pinned release: " + entry["path"])
    binary = (root / "oidn-2.5.1.x86_64.linux/bin/oidnDenoise").resolve()
    return {"binary": str(binary), "binary_sha256": sha256(binary),
            "version": "2.5.1", "verified_files": len(files),
            "source_sha256": OIDN_ARCHIVE_SHA256, "receipt_sha256": sha256(receipt_path),
            "license": "Apache-2.0; original third-party notices retained in installation"}


def pass_outputs(output: Path) -> dict[str, bpy.types.Node]:
    scene = bpy.context.scene
    scene.view_layers[0].cycles.denoising_store_passes = True
    scene.use_nodes = True
    tree = scene.node_tree
    tree.nodes.clear()
    layer = tree.nodes.new("CompositorNodeRLayers")
    composite = tree.nodes.new("CompositorNodeComposite")
    tree.links.new(layer.outputs["Image"], composite.inputs["Image"])
    result: dict[str, bpy.types.Node] = {}
    for key, socket_name in (("color", "Image"), ("albedo", "Denoising Albedo"), ("normal", "Denoising Normal")):
        if socket_name not in layer.outputs:
            raise ValueError("Missing real Cycles denoising pass: " + socket_name)
        node = tree.nodes.new("CompositorNodeOutputFile")
        node.base_path = str(output / "linear_passes")
        node.format.file_format = "OPEN_EXR"
        node.format.color_mode = "RGB"
        node.format.color_depth = "32"
        node.format.exr_codec = "ZIP"
        tree.links.new(layer.outputs[socket_name], node.inputs[0])
        result[key] = node
    return result


def exr_to_pfm(source: Path, destination: Path) -> tuple[int, int]:
    image = bpy.data.images.load(str(source), check_existing=False)
    try:
        image.colorspace_settings.name = "Non-Color"
        width, height = image.size
        pixels = np.empty(width * height * 4, dtype=np.float32)
        image.pixels.foreach_get(pixels)
        rgb = pixels.reshape(height, width, 4)[:, :, :3].copy()
        if width < 1 or height < 1 or not np.isfinite(rgb).all():
            raise ValueError("Invalid real EXR pass pixels: " + source.name)
        # Blender pixels and PFM both store the bottom row first.
        with destination.open("wb") as stream:
            stream.write(f"PF\n{width} {height}\n-1.0\n".encode("ascii"))
            stream.write(rgb.astype("<f4", copy=False).tobytes())
        return width, height
    finally:
        bpy.data.images.remove(image)


def pfm_pixels(source: Path, width: int, height: int) -> np.ndarray:
    with source.open("rb") as stream:
        if stream.readline().strip() != b"PF":
            raise ValueError("Expected RGB PFM from OIDN.")
        actual_width, actual_height = [int(value) for value in stream.readline().split()]
        scale = float(stream.readline().strip())
        if (actual_width, actual_height) != (width, height) or scale == 0.0:
            raise ValueError("OIDN output dimensions or scale differ.")
        raw = stream.read()
    if len(raw) != width * height * 3 * 4:
        raise ValueError("Incomplete OIDN output pixel buffer.")
    rgb = np.frombuffer(raw, dtype="<f4" if scale < 0 else ">f4").reshape(height, width, 3)
    if not np.isfinite(rgb).all():
        raise ValueError("Non-finite OIDN output.")
    return rgb * abs(scale)


def linear_rgba_to_png(rgba: np.ndarray, destination: Path) -> None:
    height, width, channels = rgba.shape
    if channels != 4 or not np.isfinite(rgba).all():
        raise ValueError("Invalid assembled linear RGBA buffer.")
    image = bpy.data.images.new("REVIEW_ONLY_denoised_linear", width=width, height=height, alpha=True, float_buffer=True)
    try:
        image.colorspace_settings.name = "Linear Rec.709"
        image.pixels.foreach_set(rgba.ravel())
        image.update()
        image.save_render(str(destination), scene=bpy.context.scene)
    finally:
        bpy.data.images.remove(image)


def pfm_to_png(source: Path, destination: Path, width: int, height: int) -> None:
    rgb = pfm_pixels(source, width, height)
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[:, :, :3] = rgb
    # save_render applies the same scene AgX transform as the raw PNG.
    linear_rgba_to_png(rgba, destination)


def denoise_capture(name: str, output: Path, destination: Path, oidn: dict[str, Any], threads: int,
                    retain_linear: bool = False) -> dict[str, Any]:
    work = output / "temporary_pfm"
    work.mkdir(exist_ok=True)
    raw_files = {key: output / "linear_passes" / f"{name}_{key}_0001.exr" for key in ("color", "albedo", "normal")}
    pfms = {key: work / f"{name}_{key}.pfm" for key in raw_files}
    width, height = 0, 0
    for key, path in raw_files.items():
        if not path.is_file():
            raise ValueError("Missing Cycles EXR pass: " + path.name)
        dimensions = exr_to_pfm(path, pfms[key])
        if width and dimensions != (width, height):
            raise ValueError("Cycles denoising pass dimensions differ.")
        width, height = dimensions
    clean_albedo = work / f"{name}_albedo_clean.pfm"
    clean_normal = work / f"{name}_normal_clean.pfm"
    clean_color = work / f"{name}_color_clean.pfm"
    common = [oidn["binary"], "--device", "cpu", "--filter", "RT", "--threads", str(threads), "--maxmem", "128", "--quality", "high"]
    commands = [common + ["--alb", str(pfms["albedo"]), "--output", str(clean_albedo)],
                common + ["--nrm", str(pfms["normal"]), "--output", str(clean_normal)],
                common + ["--hdr", str(pfms["color"]), "--alb", str(clean_albedo), "--nrm", str(clean_normal),
                          "--clean_aux", "--output", str(clean_color)]]
    log = output / f"{name}_oidn.log"
    started = time.monotonic()
    with log.open("w", encoding="utf-8") as stream:
        for command in commands:
            stream.write(json.dumps(command) + "\n")
            stream.flush()
            subprocess.run(command, check=True, stdout=stream, stderr=subprocess.STDOUT, timeout=300)
    pfm_to_png(clean_color, destination, width, height)
    result = {"version": oidn["version"], "seconds": round(time.monotonic() - started, 3),
              "linear_color_pfm_sha256": sha256(clean_color), "log": log.name, "log_sha256": sha256(log),
              "raw_passes": [{"file": str(path.relative_to(output)), "sha256": sha256(path), "bytes": path.stat().st_size}
                             for path in raw_files.values()],
              "temporary_pfm_policy": "Reproducible intermediates removed; original EXR passes retained unchanged."}
    retained = {pfms["color"], clean_color} if retain_linear else set()
    if retain_linear:
        result["temporary_linear_files"] = {"raw": str(pfms["color"]), "clean": str(clean_color)}
    for path in [*pfms.values(), clean_albedo, clean_normal, clean_color]:
        if path not in retained:
            path.unlink()
    return result


def render_strips(name: str, output: Path, image_path: Path, outputs: dict[str, bpy.types.Node],
                  oidn: dict[str, Any], args: argparse.Namespace) -> dict[str, Any]:
    """Render real camera crops with context; no lower-resolution rendering.

    Cycles' internal tiles still assemble a full-size multilayer buffer before
    the compositor. Explicit cropped strips avoid that memory spike. PFM arrays
    are assembled in linear light before the single final AgX transform.
    """
    scene = bpy.context.scene
    width, height = scene.render.resolution_x, scene.render.resolution_y
    work = output / "temporary_pfm"
    work.mkdir(exist_ok=True)
    tile_dir = output / "tiles"
    tile_dir.mkdir(exist_ok=True)
    paths = {kind: work / f"{name}_{kind}_assembled.f32" for kind in ("raw", "clean")}
    arrays = {kind: np.memmap(path, dtype="<f4", mode="w+", shape=(height, width, 4))
              for kind, path in paths.items()}
    coverage = np.zeros(height, dtype=np.uint8)
    tiles: list[dict[str, Any]] = []
    original_border = (scene.render.use_border, scene.render.use_crop_to_border,
                       scene.render.border_min_x, scene.render.border_max_x,
                       scene.render.border_min_y, scene.render.border_max_y)
    scene.render.use_border = True
    scene.render.use_crop_to_border = True
    scene.render.border_min_x, scene.render.border_max_x = 0.0, 1.0
    try:
        for index, core_start in enumerate(range(0, height, args.tile_rows)):
            core_end = min(height, core_start + args.tile_rows)
            start = max(0, core_start - args.tile_overlap)
            end = min(height, core_end + args.tile_overlap)
            tile_height = end - start
            # 0.1 pixel guards float32 border-rounding while retaining the
            # intended integer pixel rows under floor or nearest conversion.
            scene.render.border_min_y = 0.0 if start == 0 else (start + 0.1) / height
            scene.render.border_max_y = 1.0 if end == height else (end + 0.1) / height
            prefix = f"{name}_strip_{index:02d}"
            for key, node in outputs.items():
                node.file_slots[0].path = f"{prefix}_{key}_"
            raw_png = tile_dir / f"{prefix}_unfiltered.png"
            tile_png = tile_dir / f"{prefix}.png"
            scene.render.filepath = str(raw_png)
            started = time.monotonic()
            bpy.ops.render.render(write_still=True)
            denoising = denoise_capture(prefix, output, tile_png, oidn, args.threads, retain_linear=True)
            linear_paths = {key: Path(value) for key, value in denoising.pop("temporary_linear_files").items()}
            for kind, path in linear_paths.items():
                rgb = pfm_pixels(path, width, tile_height)
                local_start, local_end = core_start - start, core_end - start
                arrays[kind][core_start:core_end, :, :3] = rgb[local_start:local_end]
                arrays[kind][core_start:core_end, :, 3] = 1.0
                arrays[kind].flush()
                del rgb
                path.unlink()
            coverage[core_start:core_end] += 1
            tiles.append({"index": index, "core_rows_bottom_up": [core_start, core_end],
                          "render_rows_bottom_up": [start, end], "resolution": [width, tile_height],
                          "seconds": round(time.monotonic() - started, 3), "denoising": denoising,
                          "png": str(tile_png.relative_to(output)), "png_sha256": sha256(tile_png),
                          "unfiltered_png": str(raw_png.relative_to(output)), "unfiltered_sha256": sha256(raw_png)})
            print("HORSE_STRIP_COMPLETE", prefix, core_start, core_end, flush=True)
        if not np.all(coverage == 1):
            raise RuntimeError("Final assembly does not cover every output row exactly once.")
        raw_path = output / f"{name}_unfiltered.png"
        linear_rgba_to_png(arrays["raw"], raw_path)
        linear_rgba_to_png(arrays["clean"], image_path)
        result = {"method": "full-resolution Cycles crops; original pixel rows assembled in linear light",
                  "no_upscaling": True, "camera_resolution": [width, height],
                  "tile_core_rows": args.tile_rows, "context_rows_each_side": args.tile_overlap,
                  "each_output_row_written_once": True, "version": oidn["version"], "tiles": tiles}
        return result
    finally:
        (scene.render.use_border, scene.render.use_crop_to_border,
         scene.render.border_min_x, scene.render.border_max_x,
         scene.render.border_min_y, scene.render.border_max_y) = original_border
        for data in arrays.values():
            data.flush()
            data._mmap.close()
        arrays.clear()
        for path in paths.values():
            path.unlink(missing_ok=True)


def bounds(points: list[Vector]) -> tuple[Vector, Vector]:
    if not points:
        raise ValueError("Cannot bound empty geometry.")
    return (Vector(tuple(min(point[axis] for point in points) for axis in range(3))),
            Vector(tuple(max(point[axis] for point in points) for axis in range(3))))


def projected_bounds(points: list[Vector]) -> tuple[list[float], bool]:
    scene, camera = bpy.context.scene, bpy.context.scene.camera
    projected = [world_to_camera_view(scene, camera, point) for point in points]
    return ([min(p.x for p in projected), min(p.y for p in projected),
             max(p.x for p in projected), max(p.y for p in projected)],
            all(p.z > 0.0 and all(math.isfinite(value) for value in p) for p in projected))


def fit_camera(points: list[Vector], target: Vector, direction: Vector, width: int, height: int, padding: float) -> dict[str, Any]:
    scene, camera = bpy.context.scene, bpy.context.scene.camera
    scene.render.resolution_x, scene.render.resolution_y = width, height
    direction = direction.normalized()
    low, high = bounds(points)
    corners = [Vector((x, y, z)) for x in (low.x, high.x) for y in (low.y, high.y) for z in (low.z, high.z)]
    distance = max((point - target).length for point in corners) * 1.5
    for _ in range(120):
        camera.location = target + direction * distance
        point_at(camera, target)
        bpy.context.view_layer.update()
        occupied, in_front = projected_bounds(corners)
        if in_front and occupied[0] >= padding and occupied[1] >= padding and occupied[2] <= 1 - padding and occupied[3] <= 1 - padding:
            actual, actual_in_front = projected_bounds(points)
            if not actual_in_front or actual[0] < padding or actual[1] < padding or actual[2] > 1 - padding or actual[3] > 1 - padding:
                raise RuntimeError("Actual source vertices do not pass the fitted framing check.")
            return {"position": list(camera.location), "target": list(target),
                    "resolution": [width, height], "subject_padding": padding,
                    "actual_subject_bounds": actual, "lens_mm": camera.data.lens}
        distance *= 1.035
    raise ValueError("Unable to fit the source geometry into the real camera.")


def write_report(output: Path, report: dict[str, Any]) -> None:
    (output / "render_manifest.json").write_text(
        json.dumps(report, indent=2, ensure_ascii=False, allow_nan=False) + "\n", encoding="utf-8"
    )


def main() -> None:
    args = arguments()
    source, output = args.source.resolve(), args.output.resolve()
    source_hash = sha256(source)
    if source_hash != SOURCE_SHA256:
        raise ValueError("Unexpected input source hash; refusing an unreviewed substitute.")
    if output.exists() and any(output.iterdir()):
        raise FileExistsError("Output must be new or empty; existing evidence is not overwritten.")
    output.mkdir(parents=True, exist_ok=True)
    if args.scratch_directory:
        scratch = args.scratch_directory.resolve()
        if scratch.exists():
            raise FileExistsError("Scratch directory must be new; no existing contents are reused.")
        scratch.mkdir(parents=True)
        (output / "temporary_pfm").symlink_to(scratch, target_is_directory=True)
    started = time.monotonic()
    gltf = read_gltf(source)
    oidn = verified_oidn(args.oidn_root) if args.oidn_root else None
    report: dict[str, Any] = {
        "status": "started",
        "scope": "Actual existing Meshy LOD0 horse rendered in Blender Cycles. Not a Godot screenshot or Android acceptance.",
        "started_utc": datetime.now(timezone.utc).isoformat(),
        "source_name": source.name, "source_sha256": source_hash, "source_bytes": source.stat().st_size,
        "source_kind": "existing_textured_meshy_lod0_project_derivative",
        "related_rigged_derivative_sha256_not_rendered": RIGGED_DERIVATIVE_SHA256,
        "meshy_task_id_from_repository": MESHY_TASK_ID,
        "provenance_record": "prototype/assets/horse/README.md",
        "gltf": gltf, "script_sha256": sha256(Path(__file__)),
        "blender_version": bpy.app.version_string, "engine": "CYCLES", "device": "CPU",
        "threads": args.threads, "seed": SEED, "samples_max": args.samples,
        "adaptive_noise_threshold": 0.008, "view_transform": "AgX / None / exposure 0",
        "external_oidn": oidn,
        "captures": [], "limits": [
            "No altered source anatomy, retopology, smoothing or invented detail",
            "No replacement or repainting of original PBR textures",
            "No animation, rig, clothing or contact acceptance",
            "No Godot renderer, Android frame-rate or thermal acceptance",
            "Visual review must inspect the resulting files separately",
        ],
    }
    write_report(output, report)
    try:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(source))
        imported_meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
        helpers = [obj for obj in imported_meshes if "collision" in obj.name.lower() or "convcol" in obj.name.lower()]
        meshes = [obj for obj in imported_meshes if obj not in helpers]
        if len(meshes) != 1 or not helpers:
            raise ValueError("Expected one visual horse mesh and its known collision helper.")
        if any(obj.type == "ARMATURE" for obj in bpy.context.scene.objects):
            raise ValueError("LOD0 source unexpectedly contains a rig; source assumptions no longer hold.")
        for helper in helpers:
            helper.hide_render = True
        bpy.context.scene.frame_set(1)
        bpy.context.view_layer.update()
        assert_pbr_links(meshes)
        original_geometry = mesh_fingerprint(meshes)
        original_materials = material_snapshot(meshes)
        points = [obj.matrix_world @ vertex.co for obj in meshes for vertex in obj.data.vertices]
        low, high = bounds(points)
        height_m = high.z - low.z
        if not 0.8 <= height_m <= 3.0:
            raise ValueError("Unexpected source height; refusing silent rescaling.")
        center = (low + high) * 0.5
        head_points = [point for point in points if center.y - point.y > 0.22 * (high.y - low.y)
                       and point.z > low.z + height_m * 0.61]
        if len(head_points) < 100:
            raise ValueError("Insufficient original head geometry for detail framing.")
        head_low, head_high = bounds(head_points)
        head_center = (head_low + head_high) * 0.5
        studio = create_studio(center, low.z, args)
        outputs = pass_outputs(output) if oidn else {}
        inventory = []
        for obj in meshes:
            obj.data.calc_loop_triangles()
            inventory.append({"name": obj.name, "vertices": len(obj.data.vertices),
                              "triangles": len(obj.data.loop_triangles)})
        report.update(
            status="rendering",
            source_bounds_m={"min": list(low), "max": list(high)},
            source_mesh_fingerprint=original_geometry,
            source_material_snapshot=original_materials,
            hidden_collision_helpers=[obj.name for obj in helpers],
            mesh_inventory=inventory,
            studio=studio,
        )
        write_report(output, report)
        preview_height = round(args.preview_width * args.height / args.width)
        shots = [
            ("IMPERATHEN_Pferd_Vorschau", points, center, Vector((1.0, -0.70, 0.25)),
             args.preview_width, preview_height, args.preview_samples, 0.09, "preview"),
            ("IMPERATHEN_Pferd_Ganzkoerper", points, center, Vector((1.0, -0.70, 0.25)),
             args.width, args.height, args.samples, 0.09, "final"),
            ("IMPERATHEN_Pferd_Kopfdetail", head_points, head_center, Vector((1.0, -1.25, 0.11)),
             args.width, args.height, args.samples, 0.10, "final"),
        ]
        for name, subject, target, direction, width, height, samples, padding, purpose in shots:
            camera = fit_camera(subject, target, direction, width, height, padding)
            scene = bpy.context.scene
            scene.cycles.samples = samples
            scene.cycles.adaptive_min_samples = min(32, samples)
            image_path = output / (name + ".png")
            raw_path = output / (name + "_unfiltered.png") if oidn else image_path
            for key, node in outputs.items():
                node.file_slots[0].path = f"{name}_{key}_"
            scene.render.filepath = str(raw_path)
            render_started = time.monotonic()
            if args.tile_rows:
                denoising = render_strips(name, output, image_path, outputs, oidn, args)
            else:
                bpy.ops.render.render(write_still=True)
                denoising = denoise_capture(name, output, image_path, oidn, args.threads) if oidn else None
            if not image_path.is_file() or image_path.stat().st_size < 10000:
                raise RuntimeError("Expected rendered image is missing or implausibly small.")
            if image_path.read_bytes()[:8] != b"\x89PNG\r\n\x1a\n":
                raise RuntimeError("Rendered output lacks a PNG signature.")
            report["captures"].append({
                "file": image_path.name, "purpose": purpose, "sha256": sha256(image_path),
                "bytes": image_path.stat().st_size, "camera": camera, "samples_max": samples,
                "seconds": round(time.monotonic() - render_started, 3),
                "denoising": denoising,
                "unfiltered_png": {"file": raw_path.name, "sha256": sha256(raw_path), "bytes": raw_path.stat().st_size},
            })
            write_report(output, report)
            print("HORSE_RENDER_COMPLETE", image_path.name, flush=True)
        if mesh_fingerprint(meshes) != original_geometry:
            raise RuntimeError("Source positions, transforms, polygons, UVs or material assignments changed.")
        if material_snapshot(meshes) != original_materials:
            raise RuntimeError("Source material graph or embedded texture bytes changed.")
        assert_pbr_links(meshes)
        if sha256(source) != source_hash:
            raise RuntimeError("Input GLB bytes changed during review.")
        report["source_bytes_unchanged"] = True
        report["source_geometry_transforms_uv_unchanged"] = True
        report["source_pbr_graph_and_texture_bytes_unchanged"] = True
        if args.save_blend:
            blend_path = output / "IMPERATHEN_Pferd_Review.blend"
            bpy.ops.file.pack_all()
            bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
            report["blend"] = {"file": blend_path.name, "sha256": sha256(blend_path),
                               "bytes": blend_path.stat().st_size}
        report.update(status="rendered_source_verified",
                      total_seconds=round(time.monotonic() - started, 3),
                      completed_utc=datetime.now(timezone.utc).isoformat())
        write_report(output, report)
        print("HORSE_REVIEW_PASS", json.dumps({"captures": len(report["captures"]),
                                             "source_unchanged": True,
                                             "seconds": report["total_seconds"]}), flush=True)
    except BaseException as error:
        report.update(status="failed", error_type=type(error).__name__, error=str(error),
                      elapsed_seconds=round(time.monotonic() - started, 3))
        write_report(output, report)
        raise


if __name__ == "__main__":
    main()
