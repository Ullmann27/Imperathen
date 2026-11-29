"""Fabrica materials: reuse Taberna's procedural PBR functions, no source edits.

The historical Taberna script has scene-changing top-level statements. Only its
three named pure texture functions are loaded through Python's AST. This avoids
running its 116-assembly production against another building. Source hashes are
recorded by the build. These are original procedural approximations, not scans.
"""
from __future__ import annotations

import ast
import hashlib
from pathlib import Path
import struct
import zlib

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
TABERNA_SOURCE = ROOT / "tools/art/valdora_taberna01/materials.py"

PALETTE = {
    "plaster": ("plaster", (.51, .43, .31), .87, 0.0),
    "plaster_aged": ("plaster", (.34, .285, .215), .91, 0.0),
    "stone": ("stone", (.255, .235, .205), .92, 0.0),
    "stone_damp": ("stone", (.145, .152, .132), .84, 0.0),
    "mortar": ("mortar", (.20, .18, .145), .96, 0.0),
    "oak": ("oak", (.20, .095, .040), .78, 0.0),
    "endgrain": ("endgrain", (.175, .084, .033), .84, 0.0),
    "tile": ("tile", (.33, .095, .037), .83, 0.0),
    "tile_old": ("tile", (.235, .088, .042), .90, 0.0),
    "iron": ("iron", (.073, .069, .060), .53, .86),
    "bronze": ("bronze", (.31, .19, .073), .59, .78),
    "clay": ("clay", (.35, .135, .052), .78, 0.0),
    "leather": ("leather", (.105, .048, .022), .81, 0.0),
    "coal": ("coal", (.018, .017, .015), .94, 0.0),
    "linen": ("linen", (.42, .36, .255), .94, 0.0),
    "water": ("water", (.027, .047, .039), .15, 0.0),
}


def texture_functions() -> dict:
    tree = ast.parse(TABERNA_SOURCE.read_text(encoding="utf-8"), str(TABERNA_SOURCE))
    names = {"noise", "png", "maps"}
    definitions = [node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name in names]
    if {node.name for node in definitions} != names:
        raise RuntimeError("Taberna texture function contract changed")
    namespace = {"np": np, "struct": struct, "zlib": zlib}
    exec(compile(ast.Module(body=definitions, type_ignores=[]), str(TABERNA_SOURCE), "exec"), namespace)
    return namespace


def create_materials(output: Path, resolution: int) -> tuple[dict, list[dict]]:
    shared = texture_functions()
    output.mkdir(exist_ok=False)
    group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    group.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    group.nodes.new("NodeGroupInput")
    result, reports = {}, []
    for index, (name, (kind, base, roughness, metal)) in enumerate(PALETTE.items()):
        size = resolution if name in {"plaster", "stone", "oak", "leather", "tile"} else min(resolution, 512)
        color, normal, orm, metrics = shared["maps"](kind, base, roughness, metal, size, 580102 + index * 1019)
        if kind in {"leather", "water", "coal"}:
            rng = np.random.default_rng(680102 + index)
            q = np.arange(size, dtype=np.float32) / size
            x, y = np.meshgrid(q, q)
            fine = shared["noise"](size, 128, rng)
            medium = shared["noise"](size, 16, rng)
            if kind == "leather":
                crease = np.maximum(0.0, 1.0 - np.abs(np.sin(2 * np.pi * (7 * x + .07 * medium))) * 18)
                height = .00022 * fine - .00065 * crease + .00018 * medium
                orm[:, :, 0] = 1.0 - .12 * crease
                orm[:, :, 1] = np.clip(.81 + .12 * (fine - .5) - .10 * crease, .55, .98)
            elif kind == "water":
                height = .0007 * np.sin(2 * np.pi * (3 * x + 2 * y)) + .0003 * np.sin(2 * np.pi * (5 * y - x))
                orm[:, :, 0] = 1.0
                orm[:, :, 1] = .15
            else:
                height = .0010 * fine + .0015 * medium
                orm[:, :, 0] = .91 + .09 * fine
            dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * size * .5
            dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * size * .5
            vector = np.stack((-dx, dy, np.ones_like(dx)), axis=2)
            vector /= np.linalg.norm(vector, axis=2, keepdims=True)
            normal = vector * .5 + .5
        mat = bpy.data.materials.new("FAB_" + name)
        mat.use_nodes = True
        mat.diffuse_color = (*base, 1)
        mat.use_backface_culling = True
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        bsdf = nodes.get("Principled BSDF")
        bsdf.inputs["Roughness"].default_value = 1.0
        bsdf.inputs["Metallic"].default_value = 1.0
        textures, files = {}, {}
        for channel, array in (("albedo", color), ("normal", normal), ("orm", orm)):
            path = output / f"{name}_{channel}.png"
            shared["png"](path, array)
            image = bpy.data.images.load(str(path), check_existing=False)
            image.name = "FAB_" + name + "_" + channel
            image.colorspace_settings.name = "sRGB" if channel == "albedo" else "Non-Color"
            image.pack()
            if not image.packed_file:
                raise RuntimeError("Texture was not packed: " + image.name)
            node = nodes.new("ShaderNodeTexImage")
            node.image = image
            node.extension = "REPEAT"
            textures[channel] = node
            files[channel] = {"file": str(path.relative_to(output.parent)),
                              "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        links.new(textures["albedo"].outputs["Color"], bsdf.inputs["Base Color"])
        normal_node = nodes.new("ShaderNodeNormalMap")
        normal_node.space = "TANGENT"
        links.new(textures["normal"].outputs["Color"], normal_node.inputs["Color"])
        links.new(normal_node.outputs["Normal"], bsdf.inputs["Normal"])
        separate = nodes.new("ShaderNodeSeparateColor")
        separate.mode = "RGB"
        links.new(textures["orm"].outputs["Color"], separate.inputs["Color"])
        links.new(separate.outputs["Green"], bsdf.inputs["Roughness"])
        links.new(separate.outputs["Blue"], bsdf.inputs["Metallic"])
        occlusion = nodes.new("ShaderNodeGroup")
        occlusion.node_tree = group
        links.new(separate.outputs["Red"], occlusion.inputs["Occlusion"])
        result[name] = mat
        reports.append({"id": "fabrica01_" + name, "resolution": size,
                        "method": "original_procedural_photogrammetry_inspired_not_scanned",
                        "license": "Original IMPERATHEN authoring; project owner rights",
                        "occlusion": "surface approximation, not geometric AO; no albedo AO multiplication",
                        "albedo_space": "sRGB", "data_space": "linear",
                        "orm_channels": ["AO", "roughness", "metallic"],
                        "metrics": metrics, "files": files,
                        "water_model": "opaque surface approximation" if name == "water" else None})
    return result, reports
