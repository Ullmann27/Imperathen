"""Localized, original procedural wear for the standalone Fabrica01.

This module edits only freshly generated meshes in the current build. The
weather is a real linear CORNER color attribute, exported as glTF COLOR_0;
there are no dark coplanar decal planes or baked illumination. Small working
pieces remain separate meshes outside the authored CharacterCore routes.
"""
from __future__ import annotations

import hashlib
import math
from pathlib import Path
import random

import bmesh
import bpy
from mathutils import Vector
import numpy as np

from materials import PALETTE, texture_functions


COLOR_ATTRIBUTE = "FabricaWeather"
WEATHERED_MESHES = (
    "fabrica01_working_floor",
    "fabrica01_front", "fabrica01_front_socle",
    "fabrica01_back", "fabrica01_back_socle",
    "fabrica01_left", "fabrica01_left_socle",
    "fabrica01_right", "fabrica01_right_socle",
    "fabrica01_hearth_and_hood", "fabrica01_workbench",
)


def _gaussian(value: float, radius: float) -> float:
    return math.exp(-((value / radius) ** 2))


def _variation(p: Vector) -> float:
    # Deterministic low-frequency variation in metres, not an AO term.
    return .5 + .25 * math.sin(5.31 * p.x + 2.17 * p.y + .7 * p.z) + .25 * math.sin(
        11.4 * p.x - 3.83 * p.y + 7.13 * p.z
    )


def _derivative_material(workshop, output: Path, base: str, name: str,
                         multiplier: tuple[float, float, float]) -> dict:
    """Derive sRGB pixels through an explicit linear-light color transform."""
    original = workshop.materials[base]
    material = original.copy()
    material.name = "FAB_" + name
    nodes = material.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    original_texture = bsdf.inputs["Base Color"].links[0].from_node
    resolution = original_texture.image.size[0]
    kind, color, roughness, metallic = PALETTE[base]
    functions = texture_functions()
    pixels, _, _, _ = functions["maps"](
        kind, color, roughness, metallic, resolution,
        580102 + list(PALETTE).index(base) * 1019,
    )
    linear = np.where(pixels <= .04045, pixels / 12.92, ((pixels + .055) / 1.055) ** 2.4)
    linear = np.clip(linear * np.array(multiplier, dtype=np.float32), 0.0, 1.0)
    encoded = np.where(linear <= .0031308, linear * 12.92, 1.055 * linear ** (1.0 / 2.4) - .055)
    path = output / (name + "_albedo.png")
    if path.exists():
        raise RuntimeError("Refusing to replace an existing derived material")
    functions["png"](path, encoded)
    image = bpy.data.images.load(str(path), check_existing=False)
    image.name = "FAB_" + name + "_albedo"
    image.colorspace_settings.name = "sRGB"
    image.pack()
    if not image.packed_file:
        raise RuntimeError("Derived material image was not embedded")
    original_texture.image = image
    workshop.materials[name] = material
    return {
        "id": "fabrica01_" + name, "derived_from": "fabrica01_" + base,
        "method": "original_procedural_photogrammetry_inspired_not_scanned",
        "license": "Original IMPERATHEN authoring; project owner rights",
        "albedo_space": "sRGB", "data_space": "linear",
        "orm_channels": ["AO", "roughness", "metallic"],
        "linear_color_multiplier": list(multiplier),
        "normal_and_orm": "unchanged existing source textures",
        "files": {"albedo": {"file": str(path.relative_to(output.parent)),
                              "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}},
    }


def _color_material(original, cache: dict):
    if original.name in cache:
        return cache[original.name]
    material = original.copy()
    material.name = original.name + "_SurfaceWear"
    nodes, links = material.node_tree.nodes, material.node_tree.links
    base = nodes.get("Principled BSDF").inputs["Base Color"]
    if len(base.links) != 1 or base.links[0].from_node.type != "TEX_IMAGE":
        raise RuntimeError("Surface wear requires the existing PBR albedo texture")
    texture = base.links[0].from_socket
    links.remove(base.links[0])
    color = nodes.new("ShaderNodeVertexColor")
    color.layer_name = COLOR_ATTRIBUTE
    color.label = "Original procedural linear surface wear; not AO"
    # The modern Mix node is recognized by Blender's glTF exporter. The old
    # MixRGB path can export a white COLOR_0 and put the useful mask in COLOR_1.
    multiply = nodes.new("ShaderNodeMix")
    multiply.data_type = "RGBA"
    multiply.blend_type = "MULTIPLY"
    multiply.inputs[0].default_value = 1.0
    links.new(texture, multiply.inputs[6])
    links.new(color.outputs["Color"], multiply.inputs[7])
    links.new(multiply.outputs[2], base)
    material["surface_color_attribute"] = COLOR_ATTRIBUTE
    material["surface_color_encoding"] = "linear"
    cache[original.name] = material
    return material


def _subdivide(mesh) -> None:
    if mesh.shape_keys:
        raise RuntimeError("Polish subdivision must never alter a deformable mesh")
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        bm.edges.ensure_lookup_table()
        # Long planar edges gain local color resolution. Edge index ordering
        # avoids nondeterministic BMesh operation input from a Python set.
        edges = [edge for edge in bm.edges if edge.calc_length() > .55
                 and any(face.calc_area() > .12 for face in edge.link_faces)]
        edges.sort(key=lambda edge: edge.index)
        if edges:
            bmesh.ops.subdivide_edges(bm, edges=edges, cuts=3, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=list(bm.faces), quad_method="BEAUTY", ngon_method="BEAUTY")
        # Subdivision and triangulation retain the corrected authored winding.
        # The face accumulator has split vertices/UV seams: a global recalc
        # would independently flip those open islands and recreate roof-style
        # backface holes in furniture and masonry.
        bm.normal_update()
        bm.to_mesh(mesh)
    finally:
        bm.free()
    mesh.update()


def _mask(name: str, p: Vector, normal: Vector) -> tuple[float, float, float, float]:
    variation = _variation(p)
    if name == "fabrica01_working_floor":
        if normal.z < .55 or p.z < -.04:
            return (1.0, 1.0, 1.0, 1.0)
        hot = _gaussian(p.x + 2.85, 1.03) * _gaussian(p.y - 1.70, 1.55)
        bin_dust = _gaussian(p.x + 3.80, .65) * _gaussian(p.y, .66)
        ash = min(.32, (.23 * hot + .16 * bin_dust) * (.73 + .27 * variation))
        return (1.0 - ash, 1.0 - ash * .97, 1.0 - ash * .91, 1.0)
    if name == "fabrica01_hearth_and_hood":
        core = _gaussian(p.x + 2.75, .88) * _gaussian(p.y - 2.55, .85)
        plume = core * _gaussian(p.z - 1.55, 1.45)
        soot = .50 * plume * (.80 + .20 * variation)
        heat = .07 * core * _gaussian(p.z - .80, .40)
        return (1.0 - soot + heat * .20, 1.0 - soot - heat * .15,
                1.0 - soot - heat * .30, 1.0)
    if name == "fabrica01_workbench":
        if p.z > .83:
            edge = min(abs(p.x - 3.142), abs(p.x - 3.958),
                       abs(p.y + 1.44), abs(p.y - 1.04))
            wear = _gaussian(edge, .095) * (.65 + .35 * variation)
            working = _gaussian(p.x - 3.38, .28) * _gaussian(p.y + .55, .62)
            factor = 1.0 / 1.35 + .19 * min(1.0, wear + .25 * working)
        else:
            damp = .13 * _gaussian(p.z, .22) * (.7 + .3 * variation)
            factor = (1.0 - damp) / 1.35
        return (factor, factor, factor, 1.0)
    is_socle = name.endswith("_socle")
    damp = (.34 if is_socle else .24) * _gaussian(max(0.0, p.z), .64) * (.68 + .32 * variation)
    patches = .055 * (1.0 - variation)
    soot = 0.0
    if name in {"fabrica01_back", "fabrica01_back_socle"}:
        soot = .34 * _gaussian(p.x + 2.75, .77 + .12 * p.z) * _gaussian(p.z - 2.15, 1.25)
    elif name in {"fabrica01_left", "fabrica01_left_socle"}:
        soot = .12 * _gaussian(p.y - 2.55, .90) * _gaussian(p.z - 1.8, 1.1)
    value = max(.38, 1.0 - damp - patches - soot * (.85 + .15 * variation))
    return (value * (1.0 - damp * .03), value, min(1.0, value * (1.0 + damp * .035)), 1.0)


def _paint(obj, material_cache: dict) -> dict:
    mesh = obj.data
    _subdivide(mesh)
    if mesh.color_attributes.get(COLOR_ATTRIBUTE):
        raise RuntimeError("Surface wear may only be applied once")
    attribute = mesh.color_attributes.new(name=COLOR_ATTRIBUTE, type="FLOAT_COLOR", domain="CORNER")
    index = list(mesh.color_attributes).index(attribute)
    mesh.color_attributes.active_color_index = index
    mesh.color_attributes.render_color_index = index
    values = []
    normal_matrix = obj.matrix_world.to_3x3().inverted().transposed()
    for face in mesh.polygons:
        normal = (normal_matrix @ face.normal).normalized()
        for li in face.loop_indices:
            vertex = mesh.vertices[mesh.loops[li].vertex_index]
            value = _mask(obj.name, obj.matrix_world @ vertex.co, normal)
            if any(not math.isfinite(v) or v < 0.0 or v > 1.0 for v in value):
                raise RuntimeError("Invalid linear surface color on " + obj.name)
            attribute.data[li].color = value
            values.extend(value[:3])
    for i, material in enumerate(list(mesh.materials)):
        mesh.materials[i] = _color_material(material, material_cache)
    obj["surface_weathering"] = "original_procedural_linear_vertex_color_not_scanned_not_ao"
    obj["surface_color_attribute"] = COLOR_ATTRIBUTE
    if max(values) - min(values) < .025:
        raise RuntimeError("Weathering has no useful variation: " + obj.name)
    return {"mesh": obj.name, "color_attribute": COLOR_ATTRIBUTE,
            "corners": len(attribute.data), "minimum": min(values), "maximum": max(values),
            "domain": "CORNER", "encoding": "linear"}


def _bench_grain(obj) -> dict:
    """Correct the actual kit/material axis mismatch and measure tangents."""
    mesh = obj.data
    if obj.get("fabrica_grain_uv_swapped"):
        raise RuntimeError("Workbench grain correction may only run once")
    for value in mesh.uv_layers.active.data:
        value.uv = (value.uv.y, value.uv.x)
    obj["fabrica_grain_uv_swapped"] = True
    mesh.calc_loop_triangles()
    mesh.calc_tangents(uvmap=mesh.uv_layers.active.name)
    groups = {"vertical_legs": [], "long_table_planks": [], "long_brace": []}
    for face in mesh.polygons:
        p = obj.matrix_world @ face.center
        n = (obj.matrix_world.to_3x3() @ face.normal).normalized()
        group, axis = None, None
        if .38 < p.z < .77 and abs(n.z) < .01 and any(
            abs(p.x - x) < .075 and abs(p.y - y) < .075
            for x in (3.21, 3.89) for y in (-1.26, .86)
        ):
            group, axis = "vertical_legs", Vector((0, 0, 1))
        elif p.z > .94 and n.z > .99:
            group, axis = "long_table_planks", Vector((0, 1, 0))
        elif abs(p.x - 3.55) < .06 and abs(p.z - .29) < .061 and -.95 < p.y < .55 and abs(n.y) < .01:
            group, axis = "long_brace", Vector((0, 1, 0))
        if group:
            for li in face.loop_indices:
                tangent = (obj.matrix_world.to_3x3() @ mesh.loops[li].tangent).normalized()
                groups[group].append(abs(tangent.dot(axis)))
    mesh.free_tangents()
    for group, values in groups.items():
        if not values or min(values) < .97:
            raise RuntimeError("Measured workbench fiber axis failed: " + group + " " + str(values[:8]))
    return {"mesh": obj.name, "correction": "swap_UV_U_V_to_match_existing_oak_U_fibers",
            "measured_groups": {name: {"tested_corners": len(values), "minimum_axis_alignment": min(values)}
                                for name, values in groups.items()}}


def _working_contents(workshop) -> list[str]:
    rng = random.Random(580103)
    names = []
    for i, (x, y, sx, sy) in enumerate(((3.78, -.93, .11, .28), (3.80, .47, .18, .075), (3.84, .93, .10, .16))):
        item = workshop.mesh("fabrica01_workpiece_" + str(i))
        workshop.box(item, (x, y, .958), (sx, sy, .026), "iron", .006)
        obj = workshop.emit(item, "09_Cold_Work", pivot=(x, y, .945))
        names.append(obj.name)
    tray = workshop.mesh("fabrica01_offcut_tray")
    workshop.box(tray, (2.62, 3.73, .035), (.86, .44, .07), "oak_grey", .007, grain=0)
    for y in (3.51, 3.95):
        workshop.box(tray, (2.62, y, .13), (.88, .035, .19), "oak_grey", .006, grain=0)
    for x in (2.18, 3.06):
        workshop.box(tray, (x, 3.73, .13), (.035, .42, .19), "oak_grey", .006, grain=1)
    names.append(workshop.emit(tray, "10_Storage", pivot=(2.62, 3.73, 0)).name)
    offcuts = workshop.mesh("fabrica01_metal_offcuts")
    for i in range(13):
        x, y = rng.uniform(2.25, 2.98), rng.uniform(3.57, 3.89)
        workshop.box(offcuts, (x, y, .085 + .018 * (i % 3)),
                     (rng.uniform(.035, .075), rng.uniform(.05, .12), .027), "iron", .006)
    names.append(workshop.emit(offcuts, "10_Storage", pivot=(2.62, 3.73, .07)).name)
    for kind, material, count in (("coal", "coal", 15), ("ash", "cool_ash", 19)):
        fragments = workshop.mesh("fabrica01_" + kind + "_fragments")
        for _ in range(count):
            x, y = rng.uniform(-3.68, -3.40), rng.uniform(1.85, 2.55)
            height = rng.uniform(.008, .022)
            workshop.box(fragments, (x, y, height * .5 + .001),
                         (rng.uniform(.018, .045), rng.uniform(.018, .045), height), "iron", height * .24)
        names.append(workshop.emit(fragments, "08_Hot_Work", override=material, pivot=(-3.54, 2.2, 0)).name)
    return names


def apply(workshop, output: Path) -> dict:
    material_reports = [
        _derivative_material(workshop, output, "oak", "oak_contact_wear", (1.35, 1.35, 1.35)),
        _derivative_material(workshop, output, "mortar", "cool_ash", (1.65, 1.75, 1.91)),
    ]
    bench = bpy.data.objects["fabrica01_workbench"]
    grain = _bench_grain(bench)
    for i, material in enumerate(list(bench.data.materials)):
        if material == workshop.materials["oak"]:
            bench.data.materials[i] = workshop.materials["oak_contact_wear"]
    stump = bpy.data.objects["fabrica01_anvil_stump"]
    stump.data.materials.append(workshop.materials["endgrain"])
    endgrain_index = len(stump.data.materials) - 1
    for face in stump.data.polygons:
        if face.normal.z > .9:
            face.material_index = endgrain_index
    cache = {}
    records = [_paint(bpy.data.objects[name], cache) for name in WEATHERED_MESHES]
    additions = _working_contents(workshop)
    bpy.context.view_layer.update()
    return {
        "revision": 2, "reconstruction_run": "r5_after_lost_uncommitted_r4",
        "method": "original_procedural_linear_vertex_masks_and_separate_working_props",
        "not_photogrammetry": True, "coplanar_decal_planes": False,
        "masks": records, "required_vertex_color_meshes": list(WEATHERED_MESHES),
        "workbench_grain": grain, "new_separate_meshes": additions,
        "materials": material_reports,
        "routes_and_equipment_frames": "unchanged; new real engine gate required",
    }
