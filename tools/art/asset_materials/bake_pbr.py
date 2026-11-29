"""Bake a static opaque high/low asset pair with real Cycles projection checks.

Run in a fresh Blender 4.3+ or 5.x process. This extends prepare_pbr.py rather
than introducing a second channel-packing or image-processing implementation.
Only unique, nonoverlapping UV atlases and direct Principled materials are
accepted. Skinned meshes, shape keys and mixed/transparent shaders are rejected
explicitly; their original files are never rewritten or silently flattened.

blender --background --factory-startup --python-exit-code 1 --python \
  tools/art/asset_materials/bake_pbr.py -- --input asset.blend \
  --low Low --high High --asset-id asset_01 --output /new/asset_01 \
  --source "Original IMPERATHEN authoring" --license "Project owner rights"
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import sys
import tempfile
from typing import Any

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent))
from prepare_pbr import digest, pack_orm, write_png
from uv_audit import audit_uv_triangles, audit_uv_texel_coverage
from inspect_meshy_glb import inspect_glb, _parse_glb
from cleanup_imperial_asset import material_images

_PRINCIPLED_DEFAULTS: dict[str, tuple[float, ...]] = {}


def _socket_value(socket: Any) -> tuple[float, ...]:
    value = socket.default_value
    return (float(value),) if isinstance(value, (int, float)) else tuple(float(v) for v in value)


def parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--input", type=Path, required=True)
    p.add_argument("--low", required=True)
    p.add_argument("--high", action="append", required=True)
    p.add_argument("--asset-id", required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--source", required=True)
    p.add_argument("--license", required=True)
    p.add_argument("--size", type=int, choices=(128, 256, 512, 1024, 2048), default=1024)
    p.add_argument("--samples", type=int, default=32)
    p.add_argument("--threads", type=int, default=4)
    p.add_argument("--margin", type=int, default=12)
    p.add_argument("--ray-distance", type=float, default=.20)
    p.add_argument("--ray-extrusion", type=float, default=.08)
    p.add_argument("--uv", default="")
    return p


def _mesh(name: str) -> bpy.types.Object:
    obj = bpy.context.scene.objects.get(name)
    if obj is None or obj.type != "MESH" or not obj.data.polygons:
        raise ValueError(f"{name}: expected a nonempty mesh in the source scene")
    if obj.library is not None or obj.data.library is not None:
        raise ValueError(f"{name}: linked libraries must be made local on a production copy first")
    if not all(math.isfinite(v) for row in obj.matrix_world for v in row):
        raise ValueError(f"{name}: nonfinite transform")
    return obj


def _principled(mat: bpy.types.Material) -> tuple[Any, Any]:
    if mat is None or not mat.use_nodes:
        raise ValueError("Every source surface needs an explicit Principled material")
    outputs = [n for n in mat.node_tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output]
    if len(outputs) != 1 or not outputs[0].inputs["Surface"].is_linked:
        raise ValueError(f"{mat.name}: material output is absent or ambiguous")
    node = outputs[0].inputs["Surface"].links[0].from_node
    if node.type != "BSDF_PRINCIPLED":
        raise ValueError(f"{mat.name}: only direct Principled materials are supported")
    if node.inputs["Alpha"].is_linked or abs(node.inputs["Alpha"].default_value - 1.0) > 1e-6:
        raise ValueError(f"{mat.name}: opaque bake cannot flatten transparency")
    if outputs[0].inputs["Volume"].is_linked or outputs[0].inputs["Displacement"].is_linked:
        raise ValueError(f"{mat.name}: material displacement/volume must be resolved explicitly")
    if not _PRINCIPLED_DEFAULTS:
        reference = bpy.data.materials.new("BAKE_CONTRACT_REFERENCE")
        reference.use_nodes = True
        for socket in reference.node_tree.nodes.get("Principled BSDF").inputs:
            _PRINCIPLED_DEFAULTS[socket.name] = _socket_value(socket)
        bpy.data.materials.remove(reference)
    # This metal/rough export does not carry glTF transmission, coat, emission,
    # anisotropy or specular extensions. Never silently flatten those inputs.
    for socket in node.inputs:
        if socket.name in {"Base Color", "Roughness", "Metallic", "Normal"}:
            continue
        actual, baseline = _socket_value(socket), _PRINCIPLED_DEFAULTS.get(socket.name)
        if (socket.is_linked or baseline is None or len(actual) != len(baseline)
                or any(not math.isfinite(a) or abs(a - b) > 1e-6 for a, b in zip(actual, baseline))):
            raise ValueError(f"{mat.name}: unsupported Principled input {socket.name!r}; "
                             "this baker preserves base color, normal and metal/rough PBR only")
    return node, outputs[0]


def _channel_material(original: bpy.types.Material, channel: str) -> bpy.types.Material:
    mat = original.copy()
    mat.name = "BAKE_TEMP_" + channel
    bsdf, output = _principled(mat)
    emission = mat.node_tree.nodes.new("ShaderNodeEmission")
    emission.inputs["Strength"].default_value = 1.0
    if channel == "coverage":
        emission.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    else:
        socket = bsdf.inputs[{"albedo": "Base Color", "roughness": "Roughness",
                              "metallic": "Metallic"}[channel]]
        if socket.is_linked:
            mat.node_tree.links.new(socket.links[0].from_socket, emission.inputs["Color"])
        else:
            value = socket.default_value
            emission.inputs["Color"].default_value = ((float(value),) * 3 + (1.0,)
                                                       if isinstance(value, (int, float)) else tuple(value))
    mat.node_tree.links.new(emission.outputs["Emission"], output.inputs["Surface"])
    return mat


def _uv_report(low: bpy.types.Object, requested: str, resolution: int) -> dict:
    uv = low.data.uv_layers.get(requested) if requested else low.data.uv_layers.active
    if uv is None:
        raise ValueError("The low mesh needs an existing unique UV atlas")
    low.data.uv_layers.active_index = low.data.uv_layers.find(uv.name)
    uv.active_render = True
    low.data.calc_loop_triangles()
    triangles = [tuple(tuple(uv.data[i].uv) for i in triangle.loops)
                 for triangle in low.data.loop_triangles]
    result = audit_uv_triangles(triangles)
    result["uv_layer"] = uv.name
    if not result["ok"]:
        raise ValueError("Bake UV atlas rejected: " + json.dumps(result, allow_nan=False))
    result["texel_coverage"] = audit_uv_texel_coverage(triangles, resolution)
    if not result["texel_coverage"]["ok"]:
        raise ValueError("Bake UV texel coverage rejected: low triangles have no interior pixel centre; "
                         "increase the bake size or repack the atlas: "
                         + json.dumps(result["texel_coverage"], allow_nan=False))
    low.data.calc_tangents(uvmap=uv.name)
    if any(not all(math.isfinite(v) for v in loop.tangent) for loop in low.data.loops):
        raise ValueError("The low mesh has nonfinite tangent frames")
    low.data.free_tangents()
    return result


def _bind_pbr(low: bpy.types.Object, folder: Path, asset_id: str) -> None:
    mat = bpy.data.materials.new(asset_id + "_BakedPBR")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 1.0
    bsdf.inputs["Roughness"].default_value = 1.0
    textures = {}
    for name in ("albedo", "normal", "orm"):
        im = bpy.data.images.load(str(folder / (name + ".png")), check_existing=False)
        im.colorspace_settings.name = "sRGB" if name == "albedo" else "Non-Color"
        im.pack()
        texture = nt.nodes.new("ShaderNodeTexImage")
        texture.image = im
        texture.extension = "EXTEND"
        textures[name] = texture
    nt.links.new(textures["albedo"].outputs["Color"], bsdf.inputs["Base Color"])
    normal = nt.nodes.new("ShaderNodeNormalMap")
    normal.space = "TANGENT"
    nt.links.new(textures["normal"].outputs["Color"], normal.inputs["Color"])
    nt.links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
    split = nt.nodes.new("ShaderNodeSeparateColor")
    split.mode = "RGB"
    nt.links.new(textures["orm"].outputs["Color"], split.inputs["Color"])
    nt.links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(split.outputs["Blue"], bsdf.inputs["Metallic"])
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
        group.nodes.new("NodeGroupInput")
    occlusion = nt.nodes.new("ShaderNodeGroup")
    occlusion.node_tree = group
    if "Occlusion" not in occlusion.inputs:
        raise ValueError("Existing glTF Material Output group has no Occlusion socket")
    nt.links.new(split.outputs["Red"], occlusion.inputs["Occlusion"])
    low.data.materials.clear()
    low.data.materials.append(mat)
    for face in low.data.polygons:
        face.material_index = 0


def _verify_export(path: Path) -> dict:
    report = inspect_glb(path)
    doc, _ = _parse_glb(path)
    if not report["static_binary_gate"] or not report["self_contained"]:
        raise RuntimeError("Baked GLB did not satisfy the existing static binary gate")
    if report["primitives_with_tangents"] != report["primitives"]:
        raise RuntimeError("Baked GLB is missing tangent frames")
    for mat in doc["materials"]:
        pbr = mat.get("pbrMetallicRoughness", {})
        if not all((pbr.get("baseColorTexture"), pbr.get("metallicRoughnessTexture"),
                    mat.get("normalTexture"), mat.get("occlusionTexture"))):
            raise RuntimeError("Baked GLB is missing a PBR channel")
        mr = doc["textures"][pbr["metallicRoughnessTexture"]["index"]]["source"]
        ao = doc["textures"][mat["occlusionTexture"]["index"]]["source"]
        if mr != ao:
            raise RuntimeError("Baked GLB did not preserve shared ORM packing")
    report["path"] = path.name
    report["orm_shared_image"] = True
    return report


def bake(args: argparse.Namespace) -> dict:
    source = args.input.resolve(strict=True)
    output = args.output.resolve()
    if source.suffix.lower() != ".blend" or output.exists():
        raise ValueError("Input must be .blend and output must be a new directory")
    if not re.fullmatch(r"[a-z][a-z0-9_]{2,79}", args.asset_id):
        raise ValueError("Use a stable lowercase asset ID")
    if not args.source.strip() or not args.license.strip():
        raise ValueError("Source and licence attribution are mandatory")
    if not 1 <= args.samples <= 4096 or not 1 <= args.threads <= 128:
        raise ValueError("Invalid sample or thread budget")
    if not 0 <= args.margin <= args.size // 8:
        raise ValueError("Bake margin exceeds the supported texture budget")
    if not all(math.isfinite(v) and 0 < v <= 10 for v in (args.ray_distance, args.ray_extrusion)):
        raise ValueError("Projection distances must be finite, positive metres")
    if bpy.app.version < (4, 3, 0) or not bpy.app.build_options.cycles:
        raise RuntimeError("This pipeline requires Blender 4.3+ with Cycles")
    original_hash = digest(source)
    bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False, use_scripts=False)
    scene = bpy.context.scene
    if abs(scene.unit_settings.scale_length - 1.0) > 1e-6:
        raise ValueError("Source coordinates must already be metres; run the checked cleanup stage")
    low = _mesh(args.low)
    high = [_mesh(name) for name in args.high]
    if len(set(high)) != len(high) or low in high:
        raise ValueError("High sources must be unique and distinct from the low target")
    if low.data.shape_keys or low.vertex_groups or low.find_armature() or any(mod.type == "ARMATURE" for mod in low.modifiers):
        raise ValueError("This static baker must not flatten a skinned or shape-key character")
    if low.animation_data or low.constraints:
        raise ValueError("Static baking must not flatten animated or constrained low objects")
    markers = list(low.children_recursive)
    for marker in markers:
        if marker.type != "EMPTY" or marker.animation_data or marker.constraints:
            raise ValueError("Low-mesh descendants must be unanimated authored Empty markers")
        if not all(math.isfinite(v) for row in marker.matrix_world for v in row):
            raise ValueError("Authored marker has a nonfinite transform")
    if low.modifiers:
        raise ValueError("Evaluate low-mesh modifiers on a checked production copy before UV baking")
    if low.matrix_world.determinant() <= 0.0:
        raise ValueError("Mirror/zero transforms must be resolved before tangent-space baking")
    uv_report = _uv_report(low, args.uv, args.size)
    for obj in high:
        if obj.data.shape_keys or obj.find_armature():
            raise ValueError("Resolve the intended static high-source pose on an explicit production copy")
        if not obj.material_slots:
            raise ValueError(f"{obj.name}: missing source materials")
        for slot in obj.material_slots:
            _principled(slot.material)
    dependency_hashes = {}
    source_images = {im for obj in high for slot in obj.material_slots for im in material_images(slot.material)}
    for im in source_images:
        if im.source == "FILE" and not im.packed_file:
            dependency = Path(bpy.path.abspath(im.filepath)).resolve(strict=True)
            dependency_hashes[dependency] = digest(dependency)
    # These are in-memory copies loaded in a disposable Blender process.
    low.data = low.data.copy()
    # The baked output has exactly its selected atlas. Leaving another active
    # export UV could sample a different coordinate set than the baked pixels.
    for layer in list(low.data.uv_layers):
        if layer.name != uv_report["uv_layer"]:
            low.data.uv_layers.remove(layer)
    low.data.uv_layers.active_index = 0
    low.data.uv_layers[0].active_render = True
    originals = {}
    for obj in high:
        effective_materials = [slot.material for slot in obj.material_slots]
        material_indices = [face.material_index for face in obj.data.polygons]
        obj.data = obj.data.copy()
        # Normalize effective OBJECT-linked slots on the disposable copy.
        # Channel overrides must affect the same materials Cycles actually uses.
        for slot in obj.material_slots:
            slot.link = "DATA"
        obj.data.materials.clear()
        for material in effective_materials:
            obj.data.materials.append(material)
        for face, index in zip(obj.data.polygons, material_indices):
            if index >= len(effective_materials):
                raise ValueError(f"{obj.name}: face references a missing material slot")
            face.material_index = index
        originals[obj] = effective_materials
    for obj in scene.objects:
        obj.hide_render = obj not in high and obj != low
    for obj in [low, *high]:
        obj.hide_set(False)
        obj.hide_viewport = False
    target_material = bpy.data.materials.new("BAKE_TARGET")
    target_material.use_nodes = True
    for slot in low.material_slots:
        slot.link = "DATA"
    low.data.materials.clear()
    low.data.materials.append(target_material)
    for face in low.data.polygons:
        face.material_index = 0
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = args.samples
    scene.cycles.seed = 5801
    scene.cycles.use_denoising = False
    scene.render.threads_mode = "FIXED"
    scene.render.threads = args.threads
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.use_clear = True
    scene.render.bake.target = "IMAGE_TEXTURES"
    scene.render.bake.margin_type = "EXTEND"
    scene.render.bake.use_cage = False
    scene.render.bake.max_ray_distance = args.ray_distance
    scene.render.bake.cage_extrusion = args.ray_extrusion
    scene.render.bake.normal_space = "TANGENT"
    scene.render.bake.normal_r = "POS_X"
    scene.render.bake.normal_g = "POS_Y"
    scene.render.bake.normal_b = "POS_Z"

    def run_pass(channel: str, *, target_only: bool = False, margin: int = 0) -> np.ndarray:
        copied_materials = []
        if channel in {"coverage", "albedo", "roughness", "metallic"}:
            for obj, materials in originals.items():
                for index, original in enumerate(materials):
                    copy = _channel_material(original, channel)
                    copied_materials.append(copy)
                    obj.data.materials[index] = copy
        # A low-only white pass measures the actual UV texels rasterized by
        # Cycles. The selected-source white pass must cover exactly those texels.
        if target_only:
            target_bsdf = target_material.node_tree.nodes.get("Principled BSDF")
            target_output = target_material.node_tree.nodes.get("Material Output")
            white = target_material.node_tree.nodes.new("ShaderNodeEmission")
            white.inputs["Color"].default_value = (1, 1, 1, 1)
            target_material.node_tree.links.new(white.outputs["Emission"], target_output.inputs["Surface"])
        image = bpy.data.images.new("BAKE_" + channel, width=args.size, height=args.size,
                                    alpha=True, float_buffer=True)
        image.colorspace_settings.name = "sRGB" if channel == "albedo" else "Non-Color"
        image.generated_color = (0, 0, 0, 0)
        node = target_material.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        target_material.node_tree.nodes.active = node
        bpy.ops.object.select_all(action="DESELECT")
        low.select_set(True)
        if not target_only:
            for obj in high:
                obj.select_set(True)
        bpy.context.view_layer.objects.active = low
        scene.render.bake.use_selected_to_active = not target_only
        scene.render.bake.margin = margin
        pass_type = {"normal": "NORMAL", "ao": "AO"}.get(channel, "EMIT")
        try:
            result = bpy.ops.object.bake(type=pass_type)
            if "FINISHED" not in result:
                raise RuntimeError(f"Cycles {channel} bake did not finish")
            pixels = np.empty(args.size * args.size * 4, dtype=np.float32)
            image.pixels.foreach_get(pixels)
            # Blender image pixels start at the lower left; PNG rows at the top.
            pixels = pixels.reshape(args.size, args.size, 4)[::-1, :, :3].copy()
            if not np.all(np.isfinite(pixels)):
                raise RuntimeError(f"Cycles {channel} produced nonfinite texels")
            return np.clip(pixels, 0.0, 1.0)
        finally:
            target_material.node_tree.nodes.remove(node)
            bpy.data.images.remove(image)
            if target_only:
                target_material.node_tree.links.new(target_bsdf.outputs["BSDF"], target_output.inputs["Surface"])
                target_material.node_tree.nodes.remove(white)
            for obj, materials in originals.items():
                for index, original in enumerate(materials):
                    obj.data.materials[index] = original
            for copy in copied_materials:
                bpy.data.materials.remove(copy)

    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = Path(tempfile.mkdtemp(prefix=".bake-", dir=output.parent))
    try:
        expected = run_pass("coverage", target_only=True)[:, :, 0] > .99
        projected = run_pass("coverage")[:, :, 0] > .99
        covered = int(expected.sum())
        missed = int((expected & ~projected).sum())
        if not covered or missed:
            raise RuntimeError(f"Projection rejected: {missed} missed of {covered} target texels")
        linear_albedo = run_pass("albedo", margin=args.margin)
        normal = run_pass("normal", margin=args.margin)
        ao = run_pass("ao", margin=args.margin)[:, :, 0]
        roughness = run_pass("roughness", margin=args.margin)[:, :, 0]
        metallic = run_pass("metallic", margin=args.margin)[:, :, 0]
        vector = normal * 2.0 - 1.0
        lengths = np.linalg.norm(vector, axis=2)
        if np.any(abs(lengths[expected] - 1.0) > .02):
            raise RuntimeError("Projected normal vectors are not normalized")
        # Outside both UVs and bake padding there is no surface to shade.
        empty_normal = np.all(normal == 0, axis=2)
        normal[empty_normal] = (.5, .5, 1.0)
        albedo = np.where(linear_albedo <= .0031308, linear_albedo * 12.92,
                          1.055 * linear_albedo ** (1.0 / 2.4) - .055)
        maps = {"albedo": albedo, "normal": normal, "ao": ao,
                "roughness": roughness, "metallic": metallic,
                "orm": pack_orm(ao, roughness, metallic)}
        for name, data in maps.items():
            write_png(temporary / (name + ".png"), data)
        _bind_pbr(low, temporary, args.asset_id)
        # Write only the baked low target and its authored markers. Saving the
        # whole loaded source scene would leak unrelated/private source objects.
        # The high source remains in the untouched input file, pinned by hash.
        blend = temporary / (args.asset_id + ".blend")
        baked_scene = bpy.data.scenes.new(args.asset_id + "_Production")
        baked_scene.unit_settings.system = "METRIC"
        baked_scene.unit_settings.scale_length = 1.0
        expected_transforms = {original.name: original.matrix_world.copy() for original in [low, *markers]}
        copies = {}
        for original in [low, *markers]:
            copied = bpy.data.objects.new(original.name + "_Baked", original.data.copy() if original.data else None)
            baked_scene.collection.objects.link(copied)
            copies[original] = copied
        for original, copied in copies.items():
            copied.parent = copies.get(original.parent)
            if copied.parent is None:
                copied.matrix_world = original.matrix_world.copy()
            else:
                copied.matrix_parent_inverse = original.matrix_parent_inverse.copy()
                copied.matrix_basis = original.matrix_basis.copy()
        # Canonical names are assigned in a second isolated file-open step. No
        # original in-memory source name is modified to avoid hidden references.
        for original, copied in copies.items():
            copied["imperathen_canonical_name"] = original.name
        bpy.data.libraries.write(str(blend), {baked_scene}, path_remap="RELATIVE", fake_user=True, compress=True)
        bpy.ops.wm.open_mainfile(filepath=str(blend), load_ui=False, use_scripts=False)
        if len(bpy.data.objects) != len(copies):
            raise RuntimeError("Baked production copy contains an unexpected object dependency")
        for copied in bpy.data.objects:
            canonical = copied.get("imperathen_canonical_name")
            if not isinstance(canonical, str) or not canonical:
                raise RuntimeError("Baked production copy lost its canonical object name")
            copied.name = canonical
            if copied.name != canonical:
                raise RuntimeError("Baked production copy has a name collision")
            del copied["imperathen_canonical_name"]
        bpy.context.view_layer.update()
        if set(bpy.data.objects.keys()) != set(expected_transforms):
            raise RuntimeError("Baked production copy changed its explicit object set")
        for name, expected_transform in expected_transforms.items():
            actual = bpy.data.objects[name].matrix_world
            if max(abs(actual[r][c] - expected_transform[r][c]) for r in range(4) for c in range(4)) > 1e-5:
                raise RuntimeError(f"Baked production copy moved {name}")
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(blend), compress=True)
        # Export only after isolating the target and markers. Source parents,
        # hidden objects and unrelated source material data cannot join the GLB.
        bpy.ops.object.select_all(action="SELECT")
        bpy.context.view_layer.objects.active = bpy.data.objects[args.low]
        glb = temporary / (args.asset_id + ".glb")
        bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True,
                                  export_yup=True, export_texcoords=True, export_normals=True,
                                  export_tangents=True, export_apply=False, export_animations=False,
                                  export_skins=False, export_cameras=False, export_lights=False)
        exported = _verify_export(glb)
        exported_doc, _ = _parse_glb(glb)
        if {node.get("name") for node in exported_doc["nodes"]} != set(expected_transforms):
            raise RuntimeError("Baked GLB did not preserve exactly the target and authored markers")
        if digest(source) != original_hash or any(digest(p) != h for p, h in dependency_hashes.items()):
            raise RuntimeError("An original source changed during baking")
        files = {path.name: {"sha256": digest(path), "bytes": path.stat().st_size}
                 for path in sorted(temporary.iterdir()) if path.is_file()}
        report = {"schema": "imperathen-cycles-bake-1", "asset_id": args.asset_id,
                  "source": args.source, "license": args.license,
                  "original_blend_sha256": original_hash, "original_unchanged": True,
                  "image_dependencies": [{"file": p.name, "sha256": h} for p, h in dependency_hashes.items()],
                  "blender_version": bpy.app.version_string, "renderer": "CYCLES_CPU",
                  "low_object": args.low, "high_objects": args.high, "resolution": [args.size, args.size],
                  "samples": args.samples, "margin_pixels": args.margin,
                  "ray_distance_m": args.ray_distance, "ray_extrusion_m": args.ray_extrusion,
                  "uv": uv_report, "projection": {"target_texels": covered, "missed_texels": missed},
                  "normal_convention": "OpenGL +Y", "albedo_color_space": "sRGB",
                  "data_color_space": "linear", "orm_channels": ["AO", "roughness", "metallic"],
                  "ao_source": "Cycles geometric AO; not multiplied into albedo",
                  "albedo_source": "Principled base color via unlit emission projection",
                  "normal_source": "Cycles high-to-low tangent normal projection",
                  "preserved_markers": [marker.name for marker in bpy.data.objects if marker.type == "EMPTY"],
                  "material_source": "Actual high-mesh Principled roughness/metallic inputs",
                  "glb": exported, "files": files,
                  "acceptance": {"uv": "PASS", "projection": "PASS", "glb_channels": "PASS",
                                 "godot": "NOT_TESTED", "visual": "NOT_ACCEPTED", "android": "NOT_TESTED"}}
        (temporary / "bake_report.json").write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
        if output.exists():
            raise FileExistsError(output)
        temporary.rename(output)
        return report
    finally:
        if temporary.exists():
            shutil.rmtree(temporary)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    result = bake(parser().parse_args(arguments))
    print("CYCLES_PBR_BAKE_PASS " + json.dumps({"asset_id": result["asset_id"],
                                                "projection": result["projection"],
                                                "glb_sha256": result["glb"]["sha256"]}))
