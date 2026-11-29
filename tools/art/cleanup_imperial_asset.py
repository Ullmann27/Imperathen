#!/usr/bin/env python3
"""Non-destructive, explicit asset preparation for Blender 4.1+ and 5.x.

Run in a fresh Blender process, never in a user's working editor:
  blender -b --factory-startup --python-exit-code 1 --python \
    tools/art/cleanup_imperial_asset.py -- --manifest job.json --output new_directory

Original files are read only. Each asset is isolated into a separate temporary
blend before any cleanup. Armatures, morphs, actions and socket names survive;
automatic topology/LOD edits on deformable meshes are deliberately rejected.
The existing inspect_meshy_glb binary inspector remains the export authority.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import sys
import tempfile
from typing import Any, Iterable

import bpy
import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

SCRIPT_DIRECTORY = Path(__file__).resolve().parent
if str(SCRIPT_DIRECTORY) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIRECTORY))
from inspect_meshy_glb import inspect_glb, _parse_glb
from validate_visual_assets import Inspection
from asset_materials.uv_audit import audit_uv_triangles

SCHEMA_VERSION = 1
MAX_SKIN_INFLUENCES = 4
# The inspected Blender 4.3 glTF extractor discards weights <= this value
# before export_all_influences is considered. There is no RNA threshold option.
GLTF_MIN_SKIN_INFLUENCE = 0.0001
SKIN_SUM_TOLERANCE = 0.00001
SOCKET_CONTRACT = (
    "SOCKET_RIGHT_HAND", "SOCKET_LEFT_HAND", "SOCKET_HIP", "SOCKET_BACK"
)
KINDS = {"prop", "building", "weapon", "character"}
DEFAULT_POLICY: dict[str, Any] = {
    "merge_distance_m": 0.0,
    "remove_loose_vertices": False,
    "remove_degenerate_faces": False,
    "degenerate_area_m2": 1.0e-12,
    "recalculate_normals": True,
    "preserve_custom_normals": True,
    "smooth_angle_degrees": 35.0,
    "apply_transforms": False,
    "bevel_m": 0.0,
    "bevel_segments": 2,
    "weighted_normals": False,
}


class AssetPreparationError(ValueError):
    """A failed production contract; never downgraded to a passing receipt."""

    def __init__(self, message: str, *, details: dict[str, Any] | None = None) -> None:
        super().__init__(message)
        self.details = details


def require(condition: bool, message: str) -> None:
    if not condition:
        raise AssetPreparationError(message)


def digest(path: Path) -> str:
    hasher = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            hasher.update(block)
    return hasher.hexdigest()


def finite_number(value: Any, name: str, low: float, high: float) -> float:
    require(not isinstance(value, bool) and isinstance(value, (int, float)), f"{name}: expected number")
    result = float(value)
    require(math.isfinite(result) and low <= result <= high, f"{name}: expected {low}..{high}")
    return result


def matrix_values(matrix: Matrix) -> list[list[float]]:
    return [[float(value) for value in row] for row in matrix]


def world_points(obj: bpy.types.Object) -> list[Vector]:
    return [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]


def bounds(objects: Iterable[bpy.types.Object]) -> tuple[Vector, Vector]:
    points = [point for obj in objects if obj.type == "MESH" for point in world_points(obj)]
    require(bool(points), "Asset has no mesh vertices")
    return (Vector(tuple(min(point[i] for point in points) for i in range(3))),
            Vector(tuple(max(point[i] for point in points) for i in range(3))))


def is_deformable(obj: bpy.types.Object) -> bool:
    return bool(obj.type == "MESH" and (
        obj.data.shape_keys or obj.vertex_groups or obj.animation_data or
        any(modifier.type == "ARMATURE" for modifier in obj.modifiers)
    ))


def skin_weight_audit(obj: bpy.types.Object) -> dict[str, Any]:
    """Measure actual deform-bone weights; never repair or renormalize them."""
    require(obj.type == "MESH", "Weight audit requires a mesh")
    modifiers = [modifier for modifier in obj.modifiers if modifier.type == "ARMATURE"]
    problems: list[str] = []
    if len(modifiers) > 1:
        problems.append("Multiple armature modifiers have no supported single-skin export contract")
    rig = modifiers[0].object if len(modifiers) == 1 else None
    if modifiers and (rig is None or rig.type != "ARMATURE"):
        problems.append("Armature modifier has no unique valid rig")
        rig = None
    if len(modifiers) == 1:
        modifier = modifiers[0]
        if not modifier.use_vertex_groups or modifier.use_bone_envelopes:
            problems.append("Envelope/disabled vertex-group deformation requires an explicitly authored weight source")
        if obj.parent_type == "BONE" and obj.parent == rig:
            problems.append("Bone-parented mesh with armature modifier loses its skin in the glTF exporter")
    bones = {bone.name: bone for bone in rig.data.bones} if rig else {}
    groups = {group.index: group.name for group in obj.vertex_groups}
    histogram: Counter[int] = Counter()
    invalid: list[dict[str, Any]] = []
    low_weights: list[dict[str, Any]] = []
    invalid_count = low_count = nondeform_count = unweighted_count = unnormalized_count = 0
    min_weight: float | None = None
    max_weight: float | None = None
    min_sum: float | None = None
    max_sum: float | None = None
    for vertex in obj.data.vertices:
        positive: list[float] = []
        for entry in vertex.groups:
            weight = float(entry.weight)
            group_name = groups.get(entry.group)
            if group_name is None or not math.isfinite(weight) or weight < 0.0:
                invalid_count += 1
                if len(invalid) < 32:
                    invalid.append({"vertex":vertex.index, "group":group_name,
                                    "group_index":entry.group, "value":repr(weight)})
                continue
            bone = bones.get(group_name)
            if bone is None or weight == 0.0:
                continue
            if not bone.use_deform:
                nondeform_count += 1
                continue
            positive.append(weight)
            min_weight = weight if min_weight is None else min(min_weight, weight)
            max_weight = weight if max_weight is None else max(max_weight, weight)
            if weight <= GLTF_MIN_SKIN_INFLUENCE:
                low_count += 1
                if len(low_weights) < 32:
                    low_weights.append({"vertex":vertex.index, "bone":group_name, "weight":weight})
        if rig:
            histogram[len(positive)] += 1
            total = sum(positive)
            min_sum = total if min_sum is None else min(min_sum, total)
            max_sum = total if max_sum is None else max(max_sum, total)
            if not positive:
                unweighted_count += 1
            elif abs(total - 1.0) > SKIN_SUM_TOLERANCE:
                unnormalized_count += 1
    maximum = max(histogram, default=0)
    if invalid_count:
        problems.append(f"{invalid_count} invalid, nonfinite or negative vertex-group weights")
    if maximum > MAX_SKIN_INFLUENCES:
        problems.append(f"{maximum} positive deform-bone influences exceed the verified {MAX_SKIN_INFLUENCES}-weight contract")
    if low_count:
        problems.append(f"{low_count} positive bone weights <= {GLTF_MIN_SKIN_INFLUENCE} would be discarded by the glTF extractor")
    if nondeform_count:
        problems.append(f"{nondeform_count} positive weights target non-deforming control bones; exporter semantics differ")
    if unweighted_count:
        problems.append(f"{unweighted_count} unweighted skin vertices would receive an exporter-generated neutral bone")
    if unnormalized_count:
        problems.append(f"{unnormalized_count} skin vertices require weight normalization beyond numeric tolerance")
    return {"mesh":obj.name, "applicable":bool(modifiers), "rig":rig.name if rig else None,
            "vertices":len(obj.data.vertices), "max_supported_influences":MAX_SKIN_INFLUENCES,
            "positive_deform_influences_max":maximum,
            "positive_deform_influence_histogram":dict(sorted(histogram.items())),
            "all_group_weights_finite_nonnegative":invalid_count == 0,
            "invalid_weight_count":invalid_count, "invalid_weight_examples":invalid,
            "minimum_positive_deform_weight":min_weight, "maximum_positive_deform_weight":max_weight,
            "deform_weight_sum_min":min_sum, "deform_weight_sum_max":max_sum,
            "weight_sum_tolerance":SKIN_SUM_TOLERANCE,
            "exporter_discard_threshold":GLTF_MIN_SKIN_INFLUENCE,
            "positive_weights_at_or_below_exporter_threshold":low_count,
            "discarded_weight_examples":low_weights,
            "positive_weights_on_non_deforming_bones":nondeform_count,
            "unweighted_skin_vertices":unweighted_count, "unnormalized_skin_vertices":unnormalized_count,
            "automatic_reweighting":False, "problems":problems, "ok":not problems}


def enforce_skin_weight_contract(report: dict[str, Any]) -> None:
    if not report["ok"]:
        raise AssetPreparationError(f"{report['mesh']}: skin weight contract rejected: " + "; ".join(report["problems"]),
                                    details={"skin_weights":report})


def inspect_glb_skin_weights(path: Path) -> list[dict[str, Any]]:
    """Read real accessor bytes before Blender can clamp imported weights.

    The existing structural inspector supplies finite, bounds-checked accessor
    decoding, including sparse accessors. This adds the explicit skin contract.
    """
    document, binary = _parse_glb(path)
    inspection = Inspection(document, binary, [])
    inspection.inspect_buffers()
    records: list[dict[str, Any]] = []
    for node in document.get("nodes", []):
        if "skin" not in node or "mesh" not in node:
            continue
        skin = inspection.at("skins", node["skin"], "skinned node")
        joint_count = len(skin.get("joints", []))
        require(joint_count > 0, "GLB skin has no joints")
        mesh = inspection.at("meshes", node["mesh"], "skinned node mesh")
        for primitive_index, primitive in enumerate(mesh.get("primitives", [])):
            attributes = primitive.get("attributes", {})
            weight_names = sorted(name for name in attributes if re.fullmatch(r"WEIGHTS_\d+", name))
            joint_names = {name for name in attributes if re.fullmatch(r"JOINTS_\d+", name)}
            require(bool(weight_names) and joint_names == {name.replace("WEIGHTS_", "JOINTS_") for name in weight_names},
                    "Skinned GLB primitive has missing/mismatched JOINTS/WEIGHTS sets")
            sets = sorted(int(name.split("_")[1]) for name in weight_names)
            require(sets == list(range(len(sets))), "GLB influence sets are not contiguous")
            vertex_count = inspection.at("accessors", attributes.get("POSITION"), "skin positions")["count"]
            sums = [0.0] * vertex_count
            counts = [0] * vertex_count
            seen_joints: list[set[int]] = [set() for _ in range(vertex_count)]
            low_examples: list[dict[str, Any]] = []
            low_count = 0
            minimum: float | None = None
            for number in sets:
                weight_index, joint_index = attributes["WEIGHTS_"+str(number)], attributes["JOINTS_"+str(number)]
                weight_accessor = inspection.at("accessors", weight_index, "skin weights")
                joint_accessor = inspection.at("accessors", joint_index, "skin joints")
                require(weight_accessor.get("type") == joint_accessor.get("type") == "VEC4",
                        "GLB JOINTS/WEIGHTS must be VEC4")
                require(weight_accessor.get("count") == joint_accessor.get("count") == vertex_count,
                        "GLB JOINTS/WEIGHTS vertex counts differ")
                component = weight_accessor.get("componentType")
                require(component in {5121, 5123, 5126}, "Unsupported GLB weight encoding")
                require(component == 5126 or weight_accessor.get("normalized") is True,
                        "Integer GLB weights must use normalized encoding")
                require(joint_accessor.get("componentType") in {5121, 5123} and not joint_accessor.get("normalized", False),
                        "GLB joints must use unsigned unnormalized indices")
                divisor = {5121:255.0, 5123:65535.0, 5126:1.0}[component]
                weight_rows, joint_rows = inspection.decode(weight_index), inspection.decode(joint_index)
                for vertex_index, (weight_row, joint_row) in enumerate(zip(weight_rows, joint_rows)):
                    for raw_weight, joint in zip(weight_row, joint_row):
                        weight = float(raw_weight) / divisor
                        require(math.isfinite(weight) and weight >= 0.0,
                                f"{node.get('name')}: GLB vertex {vertex_index} has nonfinite/negative skin weight")
                        require(0 <= joint < joint_count, "GLB skin weight references a missing joint")
                        if weight == 0.0:
                            continue
                        require(joint not in seen_joints[vertex_index], "GLB vertex repeats a positive joint")
                        seen_joints[vertex_index].add(joint)
                        counts[vertex_index] += 1
                        sums[vertex_index] += weight
                        minimum = weight if minimum is None else min(minimum, weight)
                        if weight <= GLTF_MIN_SKIN_INFLUENCE:
                            low_count += 1
                            if len(low_examples) < 32:
                                low_examples.append({"vertex":vertex_index, "joint":joint, "weight":weight})
            problems: list[str] = []
            maximum = max(counts, default=0)
            if maximum > MAX_SKIN_INFLUENCES:
                problems.append(f"{maximum} positive joint influences exceed the verified {MAX_SKIN_INFLUENCES}-weight contract")
            if low_count:
                problems.append(f"{low_count} positive joint weights <= {GLTF_MIN_SKIN_INFLUENCE} would be discarded on Blender export")
            if any(count == 0 for count in counts):
                problems.append("Unweighted GLB skin vertices would receive an exporter-generated neutral bone")
            if any(abs(total - 1.0) > SKIN_SUM_TOLERANCE for total in sums):
                problems.append("GLB skin weights require normalization beyond numeric tolerance")
            record = {"mesh":node.get("name", str(node["mesh"])), "primitive":primitive_index,
                      "vertices":vertex_count, "positive_deform_influences_max":maximum,
                      "positive_deform_influence_histogram":dict(sorted(Counter(counts).items())),
                      "all_group_weights_finite_nonnegative":True,
                      "minimum_positive_deform_weight":minimum,
                      "deform_weight_sum_min":min(sums, default=0.0), "deform_weight_sum_max":max(sums, default=0.0),
                      "positive_weights_at_or_below_exporter_threshold":low_count,
                      "discarded_weight_examples":low_examples, "automatic_reweighting":False,
                      "source":"actual GLB accessor bytes", "problems":problems, "ok":not problems}
            enforce_skin_weight_contract(record)
            records.append(record)
    return records


def validate_policy(values: dict[str, Any]) -> dict[str, Any]:
    require(isinstance(values, dict), "mesh policy must be an object")
    require(not set(values) - set(DEFAULT_POLICY), f"Unknown mesh policy keys: {set(values) - set(DEFAULT_POLICY)}")
    policy = {**DEFAULT_POLICY, **values}
    for key in ("remove_loose_vertices", "remove_degenerate_faces", "recalculate_normals",
                "apply_transforms", "weighted_normals", "preserve_custom_normals"):
        require(isinstance(policy[key], bool), f"{key}: expected bool")
    policy["merge_distance_m"] = finite_number(policy["merge_distance_m"], "merge_distance_m", 0.0, 0.001)
    policy["degenerate_area_m2"] = finite_number(policy["degenerate_area_m2"], "degenerate_area_m2", 0.0, 1.0e-6)
    policy["smooth_angle_degrees"] = finite_number(policy["smooth_angle_degrees"], "smooth_angle_degrees", 0.0, 180.0)
    policy["bevel_m"] = finite_number(policy["bevel_m"], "bevel_m", 0.0, 0.1)
    require(type(policy["bevel_segments"]) is int and 1 <= policy["bevel_segments"] <= 4,
            "bevel_segments: expected integer 1..4")
    return policy


def validate_spec(spec: dict[str, Any]) -> dict[str, Any]:
    require(isinstance(spec, dict), "asset specification must be an object")
    known = {"asset_id", "kind", "objects", "collection", "pivot", "grip_marker",
             "secondary_grip_marker", "two_handed", "localize", "policy", "mesh_policies",
             "lods", "uv_mode", "require_textures", "required_markers", "actions"}
    require(not set(spec) - known, f"Unknown asset keys: {set(spec) - known}")
    result = dict(spec)
    asset_id = result.get("asset_id", "")
    require(isinstance(asset_id, str) and re.fullmatch(r"[a-z][a-z0-9_]{2,79}", asset_id) is not None,
            "asset_id must be a stable lowercase identifier (3..80 characters)")
    require(result.get("kind") in KINDS, f"{asset_id}: unknown asset kind")
    require(bool(result.get("objects")) != bool(result.get("collection")),
            f"{asset_id}: select exact objects OR one exact collection")
    if "objects" in result:
        require(isinstance(result["objects"], list) and all(isinstance(name, str) and name for name in result["objects"]),
                f"{asset_id}: objects must be a nonempty list of names")
        require(len(set(result["objects"])) == len(result["objects"]), "Duplicate object selector")
    if "collection" in result:
        require(isinstance(result["collection"], str), "collection must be an exact name")
    result.setdefault("pivot", "preserve" if result["kind"] == "character" else "ground")
    require(result["pivot"] in {"preserve", "ground", "grip"}, "Unknown pivot mode")
    result.setdefault("localize", False)
    result.setdefault("two_handed", False)
    result.setdefault("require_textures", True)
    for flag in ("localize", "two_handed", "require_textures"):
        require(isinstance(result[flag], bool), f"{flag}: expected bool")
    require(not result["localize"] or result["pivot"] != "preserve", "localize requires an explicit ground/grip pivot")
    if result["kind"] == "character":
        require(result["pivot"] == "preserve" and not result["localize"],
                "Character bind/root transforms are preserved; ground the authored rig in its own validated adapter")
    if result["pivot"] == "grip":
        require(isinstance(result.get("grip_marker"), str) and bool(result["grip_marker"]),
                "Grip pivot requires an exact authored grip_marker")
    if result["two_handed"]:
        require(isinstance(result.get("secondary_grip_marker"), str) and bool(result["secondary_grip_marker"]),
                "Two-handed asset requires an exact secondary_grip_marker")
    result.setdefault("uv_mode", "repeat")
    require(result["uv_mode"] in {"repeat", "unique"}, "uv_mode must be repeat or unique")
    result["policy"] = validate_policy(result.get("policy", {}))
    overrides = result.get("mesh_policies", {})
    require(isinstance(overrides, dict), "mesh_policies must map exact mesh names to policies")
    result["mesh_policies"] = {name: validate_policy({**result["policy"], **value}) for name, value in overrides.items()}
    result.setdefault("required_markers", [])
    require(isinstance(result["required_markers"], list) and all(isinstance(x, str) and x for x in result["required_markers"]),
            "required_markers must be a list of exact marker names")
    result.setdefault("actions", [])
    require(isinstance(result["actions"], list) and all(isinstance(x, str) and x for x in result["actions"]),
            "actions must explicitly list any unassigned clips to retain")
    require(len(set(result["actions"])) == len(result["actions"]), "Duplicate action whitelist")
    result.setdefault("lods", [])
    require(isinstance(result["lods"], list), "lods must be a list")
    names: set[str] = set()
    for level in result["lods"]:
        require(isinstance(level, dict) and set(level) == {"level", "meshes"}, "LOD needs level and per-mesh settings")
        require(level["level"] in {"lod1", "lod2", "lod3"} and level["level"] not in names, "Duplicate/invalid LOD level")
        names.add(level["level"])
        require(isinstance(level["meshes"], dict) and bool(level["meshes"]), "LOD needs explicit per-mesh settings")
        for name, setting in level["meshes"].items():
            require(isinstance(name, str) and isinstance(setting, dict) and set(setting) == {"ratio", "max_surface_error_m"},
                    "LOD mesh needs ratio and max_surface_error_m")
            finite_number(setting["ratio"], "LOD ratio", 0.01, 1.0)
            finite_number(setting["max_surface_error_m"], "LOD max_surface_error_m", 0.0, 0.2)
    return result


def selected_family(spec: dict[str, Any]) -> list[bpy.types.Object]:
    if spec.get("collection"):
        collection = bpy.data.collections.get(spec["collection"])
        require(collection is not None, f"Missing collection {spec['collection']}")
        selected = set(collection.all_objects)
    else:
        selected = set()
        for name in spec["objects"]:
            obj = bpy.data.objects.get(name)
            require(obj is not None, f"Missing object {name}")
            selected.add(obj)
            selected.update(obj.children_recursive)
    require(all(obj.type in {"MESH", "ARMATURE", "EMPTY"} for obj in selected),
            "Asset selection contains cameras, lights, curves or other unsupported objects; convert/select explicitly")
    # Retain only hierarchy/rig dependencies, never siblings or unrelated meshes.
    pending = list(selected)
    while pending:
        obj = pending.pop()
        dependencies = [obj.parent] if obj.parent is not None else []
        dependencies.extend(modifier.object for modifier in obj.modifiers
                            if modifier.type == "ARMATURE" and modifier.object is not None)
        for dependency in dependencies:
            require(dependency.type in {"MESH", "ARMATURE", "EMPTY"}, "Unsupported hierarchy dependency")
            if dependency not in selected:
                require(dependency.type != "MESH",
                        f"{obj.name}: implicit mesh ancestor {dependency.name} must be explicitly selected; body geometry is never inherited silently")
                selected.add(dependency)
                pending.append(dependency)
    require(any(obj.type == "MESH" for obj in selected), "Asset selection contains no mesh")
    for obj in selected:
        require(not (obj.animation_data and obj.animation_data.drivers), f"{obj.name}: bake/validate object drivers before cleanup")
        if obj.type == "MESH" and obj.data.shape_keys:
            animation = obj.data.shape_keys.animation_data
            require(not (animation and animation.drivers), f"{obj.name}: bake/validate morph drivers before cleanup")
        for constraint in obj.constraints:
            target = getattr(constraint, "target", None)
            require(target is None or target in selected, f"{obj.name}: constraint has an external object target")
        if obj.type == "ARMATURE":
            for bone in obj.pose.bones:
                for constraint in bone.constraints:
                    target = getattr(constraint, "target", None)
                    require(target is None or target in selected, f"{bone.name}: pose constraint target outside asset")
        require(not any(modifier.type == "NODES" for modifier in obj.modifiers),
                f"{obj.name}: Geometry Nodes dependencies require an explicit baked production source")
    return sorted(selected, key=lambda obj: obj.name)


def assert_dependency_isolation(objects: list[bpy.types.Object], extra_ids: Iterable[bpy.types.ID] = ()) -> None:
    """Inspect Blender's real ID graph, including nodes and custom properties.

    A material Texture Coordinate target, collection instance, custom shape or
    arbitrary ID property can make libraries.write include an object that was
    never linked to the new scene. Reject undeclared object/scene dependencies
    before writing the temporary library, then check it again after reload.
    """
    allowed = set(objects)
    outgoing: dict[bpy.types.ID, set[bpy.types.ID]] = {}
    for dependency, owners in bpy.data.user_map().items():
        for owner in owners:
            outgoing.setdefault(owner, set()).add(dependency)
    visited: set[bpy.types.ID] = set()
    pending: list[bpy.types.ID] = [*objects, *extra_ids]
    while pending:
        current = pending.pop()
        if current in visited:
            continue
        visited.add(current)
        if isinstance(current, bpy.types.Object):
            require(current in allowed, f"Undeclared object dependency: {current.name}")
        require(not isinstance(current, bpy.types.Scene), f"Asset dependency reaches another scene: {current.name}")
        pending.extend(outgoing.get(current, ()))


def uv_audit(mesh: bpy.types.Mesh) -> dict[str, Any]:
    if not mesh.uv_layers:
        return {"present": False, "finite": False, "zero_area_triangles": None, "outside_unit_loops": None}
    uv = mesh.uv_layers.active.data
    mesh.calc_loop_triangles()
    finite = all(math.isfinite(value) for item in uv for value in item.uv)
    zeros = 0
    for triangle in mesh.loop_triangles:
        a, b, c = (uv[index].uv for index in triangle.loops)
        area2 = (b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x)
        if abs(area2) <= 1.0e-12:
            zeros += 1
    return {"present": True, "finite": finite, "zero_area_triangles": zeros,
            "outside_unit_loops": sum(any(value < -1.0e-6 or value > 1.0+1.0e-6 for value in item.uv) for item in uv),
            "overlap_acceptance": "NOT_ESTABLISHED"}


def unique_uv_audit(mesh: bpy.types.Mesh) -> dict[str, Any]:
    require(bool(mesh.uv_layers), "Unique UV audit requires an authored UV map")
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.data
    result = audit_uv_triangles([[tuple(uv[index].uv) for index in triangle.loops]
                                 for triangle in mesh.loop_triangles])
    require(result["ok"], f"Unique atlas rejected: {result['overlap_pair_count']} overlaps, "
            f"{len(result['degenerate_triangles'])} degenerate triangles, "
            f"{len(result['outside_triangles'])} outside triangles")
    return result


def mesh_audit(obj: bpy.types.Object, unit_scale: float = 1.0) -> dict[str, Any]:
    mesh = obj.data
    mesh.calc_loop_triangles()
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        bm.transform(obj.matrix_world)
        bm.verts.ensure_lookup_table()
        remaining = set(bm.verts)
        islands: list[dict[str, Any]] = []
        while remaining:
            start = remaining.pop()
            stack, component = [start], [start]
            while stack:
                vertex = stack.pop()
                for edge in vertex.link_edges:
                    other = edge.other_vert(vertex)
                    if other in remaining:
                        remaining.remove(other)
                        component.append(other)
                        stack.append(other)
            islands.append({"vertices": len(component),
                            "extent_m": [float(max(v.co[i] for v in component)-min(v.co[i] for v in component))*unit_scale for i in range(3)]})
        topology = {"loose_vertices": sum(not vertex.link_edges and not vertex.link_faces for vertex in bm.verts),
                    "loose_edges": sum(not edge.link_faces for edge in bm.edges),
                    "zero_area_faces": sum(face.calc_area()*unit_scale*unit_scale <= 1.0e-12 for face in bm.faces),
                    "boundary_edges": sum(edge.is_boundary for edge in bm.edges),
                    "nonmanifold_edges": sum(len(edge.link_faces)>2 for edge in bm.edges),
                    "islands": sorted(islands, key=lambda item: item["vertices"])}
    finally:
        bm.free()
    uv = uv_audit(mesh)
    tangent = {"tested": False, "finite": False, "error": None}
    if uv["present"] and uv["finite"]:
        try:
            mesh.calc_tangents(uvmap=mesh.uv_layers.active.name)
            tangent = {"tested": True, "finite": all(math.isfinite(v) for loop in mesh.loops for v in loop.tangent), "error": None}
        except RuntimeError as exc:
            tangent["error"] = str(exc)
        finally:
            mesh.free_tangents()
    return {"name": obj.name, "vertices": len(mesh.vertices), "triangles": len(mesh.loop_triangles),
            "matrix_world": matrix_values(obj.matrix_world), "negative_determinant": obj.matrix_world.determinant()<0,
            "deformable": is_deformable(obj), "shape_keys": list(mesh.shape_keys.key_blocks.keys()) if mesh.shape_keys else [],
            "vertex_groups": list(obj.vertex_groups.keys()), "skin_weights":skin_weight_audit(obj),
            "topology": topology, "uv": uv, "tangents": tangent,
            "materials": [slot.material.name if slot.material else None for slot in obj.material_slots]}


def material_images(material: bpy.types.Material) -> set[bpy.types.Image]:
    images: set[bpy.types.Image] = set()
    visited: set[int] = set()
    def visit(tree: bpy.types.NodeTree | None) -> None:
        if tree is None or tree.as_pointer() in visited:
            return
        visited.add(tree.as_pointer())
        for node in tree.nodes:
            if node.type == "TEX_IMAGE" and node.image:
                images.add(node.image)
            elif node.type == "GROUP":
                visit(node.node_tree)
    visit(material.node_tree)
    return images


def audit_family(objects: list[bpy.types.Object]) -> dict[str, Any]:
    scale = float(bpy.context.scene.unit_settings.scale_length)
    lower, upper = bounds(objects)
    materials = {slot.material for obj in objects if obj.type == "MESH" for slot in obj.material_slots if slot.material}
    images = {image for material in materials for image in material_images(material)}
    return {"blender": bpy.app.version_string, "unit_scale": scale,
            "bounds_m": [list(lower*scale), list(upper*scale)],
            "objects": dict(Counter(obj.type for obj in objects)),
            "meshes": [mesh_audit(obj, scale) for obj in objects if obj.type == "MESH"],
            "rigs": [{"name": obj.name, "bones": [bone.name for bone in obj.data.bones],
                      "rest": {bone.name: matrix_values(bone.matrix_local) for bone in obj.data.bones}}
                     for obj in objects if obj.type == "ARMATURE"],
            "images": [{"name": image.name, "size": list(image.size),
                        "packed": bool(image.packed_file or image.packed_files),
                        "source": image.source, "colorspace": image.colorspace_settings.name}
                       for image in sorted(images, key=lambda item: item.name)]}


def _remap_targets(obj: bpy.types.Object, mapping: dict[bpy.types.Object, bpy.types.Object]) -> None:
    for modifier in obj.modifiers:
        for prop in modifier.bl_rna.properties:
            if prop.type == "POINTER" and not prop.is_readonly:
                value = getattr(modifier, prop.identifier, None)
                if isinstance(value, bpy.types.Object):
                    require(value in mapping, f"{obj.name}: external modifier target {value.name}")
                    setattr(modifier, prop.identifier, mapping[value])
    constraints = list(obj.constraints)
    if obj.type == "ARMATURE":
        constraints += [constraint for bone in obj.pose.bones for constraint in bone.constraints]
    for constraint in constraints:
        for prop in constraint.bl_rna.properties:
            if prop.type == "POINTER" and not prop.is_readonly:
                value = getattr(constraint, prop.identifier, None)
                if isinstance(value, bpy.types.Object):
                    require(value in mapping, f"{obj.name}: external constraint target {value.name}")
                    setattr(constraint, prop.identifier, mapping[value])


def associated_actions(objects: list[bpy.types.Object]) -> set[bpy.types.Action]:
    actions: set[bpy.types.Action] = set()
    for obj in objects:
        owners = [obj, obj.data]
        if obj.type == "MESH" and obj.data.shape_keys:
            owners.append(obj.data.shape_keys)
        for owner in owners:
            animation = getattr(owner, "animation_data", None)
            if animation is None:
                continue
            if animation.action is not None:
                actions.add(animation.action)
            for track in animation.nla_tracks:
                for strip in track.strips:
                    if strip.action is not None:
                        actions.add(strip.action)
    return actions


def animation_clip_contract(objects: list[bpy.types.Object], actions: Iterable[bpy.types.Action]) -> dict[str, str]:
    """Preserve authored NLA clip labels, distinct from Action datablock names.

    Blender's glTF ACTIONS mode merges a named, single-strip NLA track under
    the track name. Default NlaTrack/Action Stash names retain the action name.
    Multi-strip and ambiguous aliases require an authored bake, not guessing.
    """
    labels = {action.name: action.name for action in actions}
    aliases: dict[str, str] = {}
    for obj in objects:
        owners = [obj]
        if obj.type == "MESH" and obj.data.shape_keys:
            owners.append(obj.data.shape_keys)
        for owner in owners:
            animation = owner.animation_data
            if animation is None:
                continue
            for track in animation.nla_tracks:
                strips = [strip for strip in track.strips if strip.action is not None and not strip.mute]
                require(len(strips) <= 1, f"{track.name}: multi-strip NLA requires an explicit baked clip")
                for strip in strips:
                    action_name = strip.action.name
                    label = action_name if track.name.startswith(("NlaTrack", "[Action Stash]")) else track.name
                    require(action_name not in aliases or aliases[action_name] == label,
                            f"{action_name}: ambiguous NLA export labels")
                    aliases[action_name] = label
                    labels[action_name] = label
    return labels


def isolated_copy(objects: list[bpy.types.Object], temporary_path: Path, asset_id: str,
                  extra_actions: Iterable[bpy.types.Action] = ()) -> list[bpy.types.Object]:
    """Write only this asset's closure, reload it, then restore canonical names.

    Reloading removes namespace collisions without ever renaming or deleting
    objects in the original source file. Unselected source objects cannot leak.
    """
    extra_actions = tuple(extra_actions)
    assert_dependency_isolation(objects, extra_actions)
    scene = bpy.data.scenes.new("IMPERATHEN_"+asset_id)
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = float(bpy.context.scene.unit_settings.scale_length)
    mapping: dict[bpy.types.Object, bpy.types.Object] = {}
    for source in objects:
        target = source.copy()
        if source.data is not None:
            target.data = source.data.copy()
        target["imperathen_source_object"] = source.name
        scene.collection.objects.link(target)
        mapping[source] = target
    for source, target in mapping.items():
        target.parent = mapping.get(source.parent)
        target.matrix_parent_inverse = source.matrix_parent_inverse.copy()
        target.matrix_basis = source.matrix_basis.copy()
        _remap_targets(target, mapping)
    bpy.data.libraries.write(str(temporary_path), {scene, *extra_actions}, path_remap="ABSOLUTE", fake_user=True, compress=True)
    require(temporary_path.is_file(), "Isolated source copy was not written")
    bpy.ops.wm.open_mainfile(filepath=str(temporary_path), load_ui=False, use_scripts=False)
    target_scene = bpy.data.scenes.get("IMPERATHEN_"+asset_id)
    require(target_scene is not None, "Isolated scene was lost")
    bpy.context.window.scene = target_scene
    targets = list(target_scene.objects)
    require(len(targets) == len(objects), "Isolated asset object count mismatch")
    require(set(bpy.data.objects) == set(targets),
            "Isolated library contains undeclared object datablocks outside the exported scene")
    for obj in targets:
        name = str(obj.get("imperathen_source_object", ""))
        require(bool(name), "Canonical source name is missing")
        obj.name = name
        require(obj.name == name, f"Canonical name collision: {name}")
        del obj["imperathen_source_object"]
    bpy.context.view_layer.update()
    return sorted(targets, key=lambda obj: obj.name)


def make_active(obj: bpy.types.Object) -> None:
    for other in bpy.context.view_layer.objects:
        other.select_set(False)
    obj.hide_set(False)
    obj.hide_viewport = False
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply_static_transform(obj: bpy.types.Object) -> float:
    require(not is_deformable(obj), f"{obj.name}: cannot apply transforms to a deformable object")
    require(not obj.constraints and not obj.modifiers, f"{obj.name}: apply_transforms requires an unmodified static mesh")
    before = world_points(obj)
    descendants = {child: child.matrix_world.copy() for child in obj.children_recursive}
    old = obj.matrix_world.copy()
    new = Matrix.Translation(old.translation)
    obj.data.transform(new.inverted() @ old)
    obj.matrix_world = new
    bpy.context.view_layer.update()
    for child, matrix in descendants.items():
        child.matrix_world = matrix
    bpy.context.view_layer.update()
    error = max(((a-b).length for a, b in zip(before, world_points(obj))), default=0.0)
    require(error <= 1.0e-5, f"{obj.name}: applying transforms changed world geometry ({error})")
    return error


def clean_mesh(obj: bpy.types.Object, policy: dict[str, Any]) -> dict[str, Any]:
    protected = is_deformable(obj)
    topology_requested = (policy["merge_distance_m"]>0 or policy["remove_loose_vertices"] or
                          policy["remove_degenerate_faces"] or policy["apply_transforms"] or
                          policy["bevel_m"]>0 or policy["weighted_normals"])
    require(not (protected and topology_requested),
            f"{obj.name}: topology/transforms/modifiers on skins, weights, actions or morphs require a separately authored deformable LOD")
    record: dict[str, Any] = {"name": obj.name, "protected": protected, "policy": policy, "changes": []}
    if protected:
        record["changes"].append("Rig/morph mesh preserved without topology, normal or transform edits")
        return record
    preserve_normals = obj.data.has_custom_normals and policy["preserve_custom_normals"]
    require(not (preserve_normals and topology_requested),
            f"{obj.name}: authored custom normals are protected; topology changes require explicit preserve_custom_normals=false and normal-map revalidation")
    record["custom_normals_preserved"] = bool(preserve_normals)
    record["tangent_basis_revalidation_required"] = not preserve_normals
    if policy["apply_transforms"]:
        record["transform_world_error_m"] = apply_static_transform(obj)
    if not preserve_normals and (topology_requested or policy["recalculate_normals"]):
        bm = bmesh.new()
        try:
            bm.from_mesh(obj.data)
            # Work in world metres so nonuniform scale never changes the tolerance.
            matrix = obj.matrix_world.copy()
            require(abs(matrix.determinant()) > 1.0e-12, f"{obj.name}: singular transform")
            bm.transform(matrix)
            counts = (len(bm.verts), len(bm.faces))
            if policy["merge_distance_m"]>0:
                bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=policy["merge_distance_m"])
            if policy["remove_degenerate_faces"]:
                faces = [face for face in bm.faces if face.calc_area() <= policy["degenerate_area_m2"]]
                if faces:
                    bmesh.ops.delete(bm, geom=faces, context="FACES_ONLY")
            if policy["remove_loose_vertices"]:
                vertices = [vertex for vertex in bm.verts if not vertex.link_edges and not vertex.link_faces]
                if vertices:
                    bmesh.ops.delete(bm, geom=vertices, context="VERTS")
            if policy["recalculate_normals"]:
                bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
            bm.transform(matrix.inverted())
            bm.to_mesh(obj.data)
            record["removed_vertices"] = counts[0]-len(bm.verts)
            record["removed_faces"] = counts[1]-len(bm.faces)
        finally:
            bm.free()
    if not preserve_normals:
        for polygon in obj.data.polygons:
            polygon.use_smooth = True
        obj.data.set_sharp_from_angle(angle=math.radians(policy["smooth_angle_degrees"]))
        obj.data.update()
    if policy["bevel_m"]>0:
        scale = obj.matrix_world.to_scale()
        require(max(scale)-min(scale)<1.0e-5 and min(scale)>0, f"{obj.name}: bevel requires uniform positive scale")
        width = policy["bevel_m"] / scale.x
        dimensions = [value for value in obj.dimensions if value>1.0e-8]
        require(bool(dimensions) and policy["bevel_m"] <= min(dimensions)*0.1,
                f"{obj.name}: bevel exceeds one tenth of the thinnest dimension")
        modifier = obj.modifiers.new("Imperathen_AuthoredBevel", "BEVEL")
        modifier.width = width
        modifier.segments = policy["bevel_segments"]
        modifier.limit_method = "ANGLE"
        modifier.angle_limit = math.radians(policy["smooth_angle_degrees"])
        modifier.use_clamp_overlap = True
        record["changes"].append("Object-specific bevel")
    if policy["weighted_normals"]:
        require(obj.data.shape_keys is None, f"{obj.name}: weighted normals cannot alter morph topology")
        modifier = obj.modifiers.new("Imperathen_WeightedNormals", "WEIGHTED_NORMAL")
        modifier.keep_sharp = True
        modifier.weight = 50
        record["changes"].append("Weighted normals for explicitly opted-in static mesh")
    # Export_apply=False protects morphs/skins. Static modifiers are evaluated here.
    make_active(obj)
    for modifier in list(obj.modifiers):
        require(modifier.type not in {"ARMATURE", "NODES"}, f"Unexpected protected modifier on {obj.name}")
        require("FINISHED" in bpy.ops.object.modifier_apply(modifier=modifier.name), f"Modifier failed: {obj.name}/{modifier.name}")
    return record


def set_asset_pivot(objects: list[bpy.types.Object], spec: dict[str, Any]) -> dict[str, Any]:
    if spec["pivot"] == "preserve":
        return {"mode": "preserve", "geometry_error_m": 0.0, "localization": [0.0,0.0,0.0]}
    require(not any(is_deformable(obj) or obj.animation_data or obj.constraints for obj in objects),
            "Automatic grounding/grip relocation is restricted to unanimated static asset families")
    before = {obj: world_points(obj) for obj in objects if obj.type == "MESH"}
    before_matrices = {obj: obj.matrix_world.copy() for obj in objects}
    lower, upper = bounds(objects)
    matrix = Matrix.Translation(Vector(((lower.x+upper.x)*0.5,(lower.y+upper.y)*0.5,lower.z)))
    if spec["pivot"] == "grip":
        matches = [obj for obj in objects if obj.name == spec["grip_marker"]]
        require(len(matches)==1 and matches[0].type=="EMPTY", "Grip marker must be one exact Empty")
        marker = matches[0].matrix_world
        require(marker.determinant()>0 and max(abs(value-1.0) for value in marker.to_scale())<1.0e-4,
                "Grip marker must have positive unit scale")
        matrix = marker.copy()
    name = "ASSET_"+spec["asset_id"]
    require(bpy.data.objects.get(name) is None, f"Asset root already exists: {name}")
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    root.matrix_world = matrix
    for obj in list(objects):
        if obj.parent not in objects:
            old_world = obj.matrix_world.copy()
            obj.parent = root
            obj.matrix_world = old_world
    bpy.context.view_layer.update()
    error = max(((point-after).length for obj, points in before.items() for point, after in zip(points,world_points(obj))), default=0.0)
    matrix_error = max((abs(before_matrices[obj][i][j]-obj.matrix_world[i][j]) for obj in before_matrices for i in range(4) for j in range(4)),default=0.0)
    require(error<1.0e-5 and matrix_error<1.0e-5, "Origin relocation changed geometry or a marker's world transform")
    objects.append(root)
    localization = Vector((0.0,0.0,0.0))
    if spec["localize"]:
        localization = -root.location.copy()
        root.location = (0.0,0.0,0.0)
        bpy.context.view_layer.update()
    return {"mode":spec["pivot"],"root":name,"authored_root_matrix":matrix_values(matrix),
            "geometry_error_m":error,"marker_matrix_error":matrix_error,"localization":list(localization),
            "note":"Origin-only relocation preserves world geometry; explicit localization translates the complete asset once."}


def enforce_markers(objects: list[bpy.types.Object], spec: dict[str, Any]) -> dict[str, Any]:
    required = list(spec["required_markers"])
    if spec["pivot"] == "grip":
        required.append(spec["grip_marker"])
    if spec["two_handed"]:
        required.append(spec["secondary_grip_marker"])
    records = {}
    for name in sorted(set(required) | {obj.name for obj in objects if obj.name in SOCKET_CONTRACT}):
        found = [obj for obj in objects if obj.name==name]
        require(len(found)==1 and found[0].type=="EMPTY", f"Missing/ambiguous authored Empty marker: {name}")
        matrix = found[0].matrix_world
        require(all(math.isfinite(v) for row in matrix for v in row) and abs(matrix.determinant())>1.0e-10,
                f"Invalid marker transform: {name}")
        records[name] = matrix_values(matrix)
    return records


def export_asset(objects: list[bpy.types.Object], path: Path, require_textures: bool,
                 required_actions: Iterable[str] = ()) -> dict[str, Any]:
    weight_reports = [skin_weight_audit(obj) for obj in objects if obj.type == "MESH"]
    for weight_report in weight_reports:
        enforce_skin_weight_contract(weight_report)
    for obj in bpy.context.view_layer.objects:
        obj.select_set(False)
    for obj in objects:
        obj.hide_set(False)
        obj.hide_viewport = False
        obj.select_set(True)
    options = dict(filepath=str(path), export_format="GLB", use_selection=True, use_active_scene=True,
                   export_yup=True, export_apply=False, export_texcoords=True, export_normals=True,
                   export_tangents=True, export_animations=True, export_animation_mode="ACTIONS",
                   export_skins=True, export_morph=True,
                   export_cameras=False, export_lights=False, export_draco_mesh_compression_enable=False)
    exporter_properties = bpy.ops.export_scene.gltf.get_rna_type().properties
    if any(record["applicable"] for record in weight_reports):
        require(all(name in exporter_properties for name in ("export_all_influences", "export_influence_nb")),
                "glTF exporter has no verified explicit skin-influence options")
        options["export_all_influences"] = False
        options["export_influence_nb"] = MAX_SKIN_INFLUENCES
    if "export_anim_single_armature" in exporter_properties:
        options["export_anim_single_armature"] = True
    require("FINISHED" in bpy.ops.export_scene.gltf(**options), "GLB export did not finish")
    report = inspect_glb(path)
    require(report["triangles"]>0 and report["primitives"]>0, "GLB export has no triangle geometry")
    require(report["self_contained"], "GLB has external data references")
    require(report["primitives_with_normals"]==report["primitives"], "GLB has primitives without normals")
    require(report["primitives_with_uv0"]==report["primitives"], "GLB has primitives without UV0")
    require(report["primitives_with_tangents"]==report["primitives"], "GLB has primitives without tangents")
    require(report["materials"]>0 and report["pbr_materials"]==report["materials"], "GLB has non-PBR/missing materials")
    require(all(image["embedded"] for image in report["images"]), "GLB has missing embedded textures")
    if require_textures:
        require(bool(report["images"]), "Textured production asset has no embedded textures")
    expected_rigs = sum(obj.type=="ARMATURE" for obj in objects)
    if expected_rigs:
        require(report["skins"]>0, "GLB dropped the authored armature skin")
    document, _ = _parse_glb(path)
    nodes_by_name = {node.get("name"): node for node in document.get("nodes", [])}
    for obj in objects:
        if obj.type == "MESH" and obj.data.shape_keys:
            node = nodes_by_name.get(obj.name, {})
            require("mesh" in node, f"GLB dropped morph mesh {obj.name}")
            mesh = document["meshes"][node["mesh"]]
            expected = [key.name for key in obj.data.shape_keys.key_blocks][1:]
            require(mesh.get("extras", {}).get("targetNames", []) == expected,
                    f"GLB changed or dropped the morph names for {obj.name}")
    exported_actions = [action.get("name", "") for action in document.get("animations", [])]
    require(set(required_actions) <= set(exported_actions),
            f"GLB dropped named clips: {sorted(set(required_actions)-set(exported_actions))}; actual: {exported_actions}")
    report["exported_actions"] = exported_actions
    report["skin_weights"] = weight_reports
    report["glb_skin_weights"] = inspect_glb_skin_weights(path)
    report["path"] = path.name
    return report


def verify_materials(objects: list[bpy.types.Object]) -> list[dict[str, Any]]:
    materials = {slot.material for obj in objects if obj.type=="MESH" for slot in obj.material_slots if slot.material}
    require(bool(materials), "No materials assigned")
    for obj in objects:
        if obj.type=="MESH":
            require(bool(obj.material_slots) and all(slot.material for slot in obj.material_slots), f"{obj.name}: empty material slot")
            require(all(face.material_index<len(obj.material_slots) for face in obj.data.polygons), f"{obj.name}: invalid face material index")
    records=[]
    for material in sorted(materials,key=lambda value:value.name):
        require(material.use_nodes and material.node_tree is not None, f"{material.name}: requires node-based PBR material")
        images=material_images(material)
        image_records=[]
        for image in sorted(images,key=lambda value:value.name):
            require(image.source in {"FILE","GENERATED"}, f"{image.name}: unsupported UDIM/movie/sequence source")
            require(image.size[0]>0 and image.size[1]>0 and image.has_data, f"{image.name}: missing pixel data")
            # Repacking an already packed, fileless image in Blender 4.3 can
            # discard its payload. Only unpacked images need preparation.
            if not (image.packed_file or image.packed_files):
                if image.source == "GENERATED":
                    # Blender 4.x pack() is a no-op for a GENERATED image.
                    # Save raw pixels without a view transform before packing.
                    with tempfile.TemporaryDirectory(prefix="imperathen-image-") as temporary:
                        image.filepath_raw = str(Path(temporary)/"texture.png")
                        image.file_format = "PNG"
                        image.save()
                        image.pack()
                    image.filepath_raw = "//packed/"+re.sub(r"[^A-Za-z0-9_.-]","_",image.name)+".png"
                else:
                    image.pack()
            require(bool(image.packed_file or image.packed_files), f"{image.name}: texture packing failed")
            image_records.append({"name":image.name,"dimensions":list(image.size),"colorspace":image.colorspace_settings.name,"packed":True})
        records.append({"material":material.name,"images":image_records})
    return records


def surface_error(source: bpy.types.Mesh, target: bpy.types.Mesh, matrix: Matrix) -> float:
    """Bidirectional vertex-to-surface bound; not a rendered silhouette approval."""
    source.calc_loop_triangles()
    target.calc_loop_triangles()
    source_points=[matrix @ vertex.co for vertex in source.vertices]
    target_points=[matrix @ vertex.co for vertex in target.vertices]
    source_faces=[tuple(triangle.vertices) for triangle in source.loop_triangles]
    target_faces=[tuple(triangle.vertices) for triangle in target.loop_triangles]
    require(bool(source_faces) and bool(target_faces), "LOD has no triangle surface")
    source_tree=BVHTree.FromPolygons(source_points, source_faces, all_triangles=True)
    target_tree=BVHTree.FromPolygons(target_points, target_faces, all_triangles=True)
    largest=0.0
    for points,tree in ((source_points,target_tree),(target_points,source_tree)):
        for point in points:
            nearest=tree.find_nearest(point)
            require(nearest is not None and nearest[0] is not None, "LOD surface distance query failed")
            largest=max(largest,float(nearest[3]))
    return largest


def create_lod(objects: list[bpy.types.Object], level: dict[str, Any]) -> list[dict[str, Any]]:
    records=[]
    for name,setting in level["meshes"].items():
        matches=[obj for obj in objects if obj.name==name and obj.type=="MESH"]
        require(len(matches)==1,f"LOD mesh does not exist: {name}")
        obj=matches[0]
        require(not is_deformable(obj),f"{name}: automatic skinned/morph LOD is prohibited")
        source=obj.data.copy()
        try:
            source.calc_loop_triangles()
            before=len(source.loop_triangles)
            modifier=obj.modifiers.new("Imperathen_"+level["level"],"DECIMATE")
            modifier.ratio=float(setting["ratio"])
            modifier.use_collapse_triangulate=True
            make_active(obj)
            require("FINISHED" in bpy.ops.object.modifier_apply(modifier=modifier.name),f"LOD modifier failed: {name}")
            error=surface_error(source,obj.data,obj.matrix_world)
            require(error<=float(setting["max_surface_error_m"]),f"{name}: LOD exceeds explicit surface bound ({error:.6f} m)")
            obj.data.calc_loop_triangles()
            records.append({"name":name,"source_triangles":before,"triangles":len(obj.data.loop_triangles),
                            "ratio_requested":setting["ratio"],"vertex_surface_error_m":error,
                            "max_surface_error_m":setting["max_surface_error_m"],"visual_silhouette":"NOT_TESTED"})
        finally:
            bpy.data.meshes.remove(source)
    return records


def load_source(path: Path) -> None:
    if path.suffix.lower()==".blend":
        bpy.ops.wm.open_mainfile(filepath=str(path),load_ui=False,use_scripts=False)
    elif path.suffix.lower()==".glb":
        require(inspect_glb(path)["self_contained"],"Only self-contained GLB inputs are accepted")
        inspect_glb_skin_weights(path)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        options: dict[str, Any] = {"filepath":str(path)}
        # The importer otherwise invents an Icosphere used by every pose bone
        # as an editor control. It is not part of the input GLB and must not
        # expand this asset's dependency closure. Authored .blend controls are
        # still subject to the normal explicit-dependency check.
        if "disable_bone_shape" in bpy.ops.import_scene.gltf.get_rna_type().properties:
            options["disable_bone_shape"] = True
        require("FINISHED" in bpy.ops.import_scene.gltf(**options),"GLB import failed")
        bpy.context.scene.unit_settings.system="METRIC"
        bpy.context.scene.unit_settings.scale_length=1.0
    else:
        raise AssetPreparationError("Source must be a .blend or self-contained .glb")


def process_asset(source: Path, spec: dict[str, Any], output: Path) -> dict[str, Any]:
    load_source(source)
    require(abs(float(bpy.context.scene.unit_settings.scale_length)-1.0)<1.0e-8,
            "Source units are not one metre per Blender unit; normalize an authored copy explicitly before cleanup")
    objects=selected_family(spec)
    actions=associated_actions(objects)
    for name in spec["actions"]:
        action=bpy.data.actions.get(name)
        require(action is not None,f"Whitelisted animation does not exist: {name}")
        actions.add(action)
    if spec["kind"]=="character":
        require(set(bpy.data.actions) <= actions,
                "Unassigned character clips require an explicit actions whitelist; they are never silently discarded")
    action_names=sorted(action.name for action in actions)
    clip_contract=animation_clip_contract(objects,actions)
    source_audit=audit_family(objects)
    for mesh_record in source_audit["meshes"]:
        enforce_skin_weight_contract(mesh_record["skin_weights"])
    source_audit["preserved_actions"] = action_names
    source_audit["animation_clip_contract"] = clip_contract
    output.mkdir(exist_ok=False)
    isolated=output/"isolated_source.blend"
    objects=isolated_copy(objects,isolated,spec["asset_id"],actions)
    policies=spec["mesh_policies"]
    require(not set(policies)-{obj.name for obj in objects if obj.type=="MESH"},"mesh_policies references an unselected mesh")
    changes=[]
    for obj in objects:
        if obj.type=="MESH":
            changes.append(clean_mesh(obj,policies.get(obj.name,spec["policy"])))
    bpy.context.view_layer.update()
    pivot=set_asset_pivot(objects,spec)
    markers=enforce_markers(objects,spec)
    materials=verify_materials(objects)
    prepared_audit=audit_family(objects)
    for record in prepared_audit["meshes"]:
        require(record["uv"]["present"] and record["uv"]["finite"],f"{record['name']}: missing/nonfinite UVs")
        require(record["uv"]["zero_area_triangles"]==0,f"{record['name']}: degenerate UV triangles")
        require(record["tangents"]["tested"] and record["tangents"]["finite"],f"{record['name']}: invalid tangent computation")
        if spec["uv_mode"]=="unique":
            require(record["uv"]["outside_unit_loops"]==0,f"{record['name']}: unique UV atlas extends outside [0,1]")
            record["uv"]["unique_atlas"] = unique_uv_audit(bpy.data.objects[record["name"]].data)
    blend=output/(spec["asset_id"]+".blend")
    bpy.context.preferences.filepaths.save_version=0
    require("FINISHED" in bpy.ops.wm.save_as_mainfile(filepath=str(blend),compress=True),"Prepared source save failed")
    exported=export_asset(objects,output/(spec["asset_id"]+".glb"),spec["require_textures"],clip_contract.values())
    levels=[]
    for level in spec["lods"]:
        load_source(blend)
        current=list(bpy.context.scene.objects)
        lod_records=create_lod(current,level)
        enforce_markers(current,spec)
        lod_path=output/(spec["asset_id"]+"_"+level["level"]+".glb")
        levels.append({"level":level["level"],"meshes":lod_records,"export":export_asset(current,lod_path,spec["require_textures"])})
    isolated.unlink()
    report={"asset_id":spec["asset_id"],"source_audit":source_audit,"prepared_audit":prepared_audit,
            "changes":changes,"pivot":pivot,"markers_blender_z_up":markers,"materials":materials,
            "source_copy":{"file":blend.name,"sha256":digest(blend)},"export":exported,"lods":levels,
            "axis_contract":{"blender_up":"+Z","gltf_up":"+Y","conversion":"standard glTF export_yup",
                             "authored_front":"preserved; existing art front -Y maps to Godot +Z",
                             "equipment_markers":"existing SOCKET_RIGHT_HAND/LEFT_HAND/HIP/BACK retained"},
            "gates":{"source_isolation":"PASS","geometry_export":"PASS","uv_finite":"PASS",
                     "unique_uv_overlap":"PASS_PER_MESH_ATLAS" if spec["uv_mode"]=="unique" else "NOT_APPLICABLE_REPEAT_UV",
                     "normal_tangent_export":"PASS","texture_embedding":"PASS",
                     "deformation":"NOT_TESTED","collision":"NOT_TESTED","godot_import":"NOT_TESTED",
                     "android_runtime":"NOT_TESTED","visual_acceptance":"NOT_TESTED","final_acceptance":"NOT_GRANTED"}}
    (output/"report.json").write_text(json.dumps(report,indent=2,ensure_ascii=False,allow_nan=False)+"\n",encoding="utf-8")
    return report


def run_job(manifest_path: Path, output: Path) -> dict[str, Any]:
    require(bpy.app.version>=(4,1,0),"Blender 4.1+ required; removed auto-smooth APIs are not used")
    config=json.loads(manifest_path.read_text(encoding="utf-8"))
    require(isinstance(config,dict) and not set(config)-{"schema_version","source","provenance","license","distribution","assets"},"Unknown job keys")
    require(config.get("schema_version")==SCHEMA_VERSION,"Unsupported cleanup manifest version")
    require(isinstance(config.get("source"),str),"source path required")
    for key in ("provenance","license"):
        require(isinstance(config.get(key),str) and bool(config[key].strip()),f"{key} is required")
    distribution=config.get("distribution","private")
    require(distribution in {"private","project_public_approved"},"Explicit distribution scope required")
    source=(manifest_path.parent/config["source"]).resolve()
    require(source.is_file(),f"Missing source {source}")
    output=output.resolve()
    require(output!=source and source not in output.parents,"Output cannot overwrite source")
    if distribution == "private":
        require(not any((parent/".git").exists() for parent in (output,*output.parents)),
                "Private cleanup output must remain outside every Git checkout")
    require(isinstance(config.get("assets"),list) and bool(config["assets"]),"assets list required")
    specs=[validate_spec(value) for value in config["assets"]]
    require(len({spec["asset_id"] for spec in specs})==len(specs),"Duplicate stable asset IDs")
    # Exclusive directory creation reserves this production job; no overwrite switch.
    output.parent.mkdir(parents=True,exist_ok=True)
    output.mkdir(exist_ok=False)
    staging=Path(tempfile.mkdtemp(prefix=".cleanup-",dir=output))
    before=digest(source)
    try:
        reports=[process_asset(source,spec,staging/spec["asset_id"]) for spec in specs]
        require(digest(source)==before,"Input source changed during processing")
        report={"schema_version":SCHEMA_VERSION,"blender":bpy.app.version_string,"source_name":source.name,
                "source_sha256_before":before,"source_sha256_after":digest(source),"source_unchanged":True,
                "provenance":config["provenance"],"license":config["license"],"distribution":distribution,
                "assets":[{"asset_id":value["asset_id"],"report":value["asset_id"]+"/report.json",
                           "glb":value["asset_id"]+"/"+value["export"]["path"],"sha256":value["export"]["sha256"]} for value in reports],
                "acceptance":"PRODUCTION_CANDIDATE_REQUIRES_ENGINE_VISUAL_DEVICE_GATES"}
        for child in list(staging.iterdir()):
            child.rename(output/child.name)
        # The completion manifest is published last; incomplete jobs have no manifest.
        (output/"manifest.json").write_text(json.dumps(report,indent=2,ensure_ascii=False,allow_nan=False)+"\n",encoding="utf-8")
        return report
    except Exception as exc:
        failure={"status":"FAILED","error":str(exc),"source_unchanged":digest(source)==before}
        if isinstance(exc, AssetPreparationError) and exc.details is not None:
            failure["details"] = exc.details
        (output/"FAILED.json").write_text(json.dumps(failure,indent=2)+"\n",encoding="utf-8")
        raise
    finally:
        shutil.rmtree(staging,ignore_errors=True)


def main() -> None:
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    require(not bpy.data.filepath,"Start with --factory-startup; do not run this CLI inside an unsaved working editor")
    report=run_job(args.manifest.resolve(),args.output)
    print("IMPERATHEN_CLEANUP_PASS "+json.dumps(report,ensure_ascii=False,allow_nan=False))


if __name__=="__main__":
    main()
