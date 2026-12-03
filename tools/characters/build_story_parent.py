#!/usr/bin/env python3
"""Build the four runtime tiers of a named story figure from its recorded Meshy original.

The static original is checked against its recorded SHA-256. The skeleton,
skin and motion clips come from Meshy's own rigging and animation of that same
original; this tool only checks that the rigged body is the same surface,
renames the joints to the names the game addresses, collects the clips on one
skeleton and writes reduced tiers. Nothing here invents a body or a face.

Private inputs and the built GLBs stay out of the public repository.
Run with Blender 4.3+:
  blender -b -P tools/characters/build_story_parent.py -- --person julia \
      --original ORIGINAL.glb --rigged RIGGED.glb --clip idle=IDLE.glb --clip march=WALK.glb ...
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Quaternion, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "prototype/assets/meshy/characters"
PEOPLE = {
    "julia": {"asset": "story_julia", "height": 1.63,
              "sha256": "c9b8706dfab6ece30eca8b0df4f12a25ae9b68c62a28859eb54dbe49c6c7d1b8"},
    "silvanus": {"asset": "story_silvanus", "height": 1.76,
                 "sha256": "d5210b5ca478593d06b6539e4d390d433f3266a4a2202dbce1e6290983885657"},
    "aurelia": {"asset": "story_aurelia", "height": 1.58,
                "sha256": "1ddc262a20169d636b77645ca67eabee1f95fd84c34db4197f2911d9dd61530d"},
    "decimus": {"asset": "story_decimus", "height": 1.80,
                "sha256": "ffbe3ee057cfaf618846c64d4ba80fac2feeea969f01acb6367ba850c4c49d89"},
    # Regenerated on 03.12.2026: the first Cassia was rejected for facial hair.
    "cassia": {"asset": "story_cassia", "height": 1.70,
               "sha256": "fa0f501063466ad98d9310c2c4ad4f7397fd03fdd11e422d861056f38f170068"},
    # Generated on 03.12.2026 for the gate watchman; not yet seen by the owner.
    "severus": {"asset": "story_severus", "height": 1.74,
                "sha256": "97f0fecbab450b5e1cd839ff289e6cecd52140101227d3757ba738ccc258df35"},
    # The village boy Marcus, generated on 03.12.2026 from a photorealistic
    # reference picture after the owner rejected the doll-like face and the
    # fingerless hands of the earlier boy. Not the arena Marcus.
    "marcus": {"asset": "story_marcus", "height": 1.48, "stand_tall": 0.75, "hair_spike_m": 0.010,
               "sha256": "9ec2322ba23f2a5ae39deb6d1a674b1ee6469fc67423a7d32f26a6e9db48f66e"},
    # Generated on 03.12.2026 as the village's drill master, a discharged
    # veteran in a short sleeveless tunic, so that a trainer moves freely in
    # every fighting move. Not yet seen by the owner. His bare legs show
    # the bent knees of Meshy's standing clips, so they are taken out; his
    # quiet stand is Meshy's upright idle (action 244), not the ready stance
    # of action 0.
    "titus": {"asset": "story_titus", "height": 1.76, "stand_tall": 0.75,
              "sha256": "ed04e600805d185136fd8b634e2ae059cad31cce7ee8ea6fe936d01962bdf2fb"},
}
TIERS = ((0, 32000, 2048), (1, 12000, 1024), (2, 4000, 512), (3, 1400, 256))
# Clips that travel are kept on the spot: the game moves the figure itself.
IN_PLACE = ("march", "run")
# Clips in which the figure stands. Meshy's standing clips keep the knees bent
# by some twenty degrees; under a long tunic that is hidden, on bare legs it
# reads as a crouch.
STANDING = ("idle", "talk", "look", "idle2", "talk2", "talk3", "listen", "agree", "wave")
STANCE_JOINTS = ("Pelvis", "Spine", "Chest", "UpperChest", "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R")
# The game bends "Spine" at the waist (leaning in, turning to look): that is
# Meshy's lowest spine joint, not its middle one.
JOINTS = {"Hips": "Pelvis", "Spine02": "Spine", "Spine01": "Chest", "Spine": "UpperChest", "neck": "Neck"}
for _side, _letter in (("Left", "L"), ("Right", "R")):
    JOINTS.update({_side + "Shoulder": "Clavicle_" + _letter, _side + "Arm": "Arm_" + _letter,
                   _side + "ForeArm": "Forearm_" + _letter, _side + "Hand": "Hand_" + _letter,
                   _side + "UpLeg": "Thigh_" + _letter, _side + "Leg": "Shin_" + _letter,
                   _side + "Foot": "Foot_" + _letter, _side + "ToeBase": "Toe_" + _letter})
REQUIRED = ["Pelvis", "Spine", "Head", "Arm_L", "Forearm_L", "Hand_L", "Arm_R", "Forearm_R", "Hand_R",
            "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R"]


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def surface(objects) -> dict:
    """Measured on the body as it stands in its rest pose, skin applied."""
    graph = bpy.context.evaluated_depsgraph_get()
    points = []
    for obj in objects:
        shown = obj.evaluated_get(graph)
        mesh = shown.to_mesh()
        points += [shown.matrix_world @ vertex.co for vertex in mesh.vertices]
        shown.to_mesh_clear()
    lower = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    upper = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    span = upper - lower
    return {"triangles": sum(len(obj.data.loop_triangles) or sum(len(p.vertices) - 2 for p in obj.data.polygons) for obj in objects),
            "width_per_height": span.x / span.z, "depth_per_height": span.y / span.z, "height": span.z, "floor": lower.z}


def open_edges(mesh) -> int:
    """Edges with a face on one side only: the rims of holes and of real openings."""
    probe = bmesh.new()
    probe.from_mesh(mesh)
    count = sum(1 for edge in probe.edges if len(edge.link_faces) == 1)
    probe.free()
    return count


def weld(obj) -> dict:
    """Meshy stores the rim of every texture island twice. Reduced as it is,
    the surface tears open along those rims; the doubled points are one point."""
    mesh = obj.data
    before = open_edges(mesh)
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.remove_doubles(work, verts=work.verts, dist=0.00002)
    work.to_mesh(mesh)
    work.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.update()
    return {"open_edges_as_delivered": before, "open_edges_welded": open_edges(mesh), "vertices": len(mesh.vertices)}


def load(path: Path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return [obj for obj in bpy.data.objects if obj not in before]


def discard(objects) -> None:
    for obj in objects:
        bpy.data.objects.remove(obj, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.images):
        for item in list(block):
            if item.users == 0:
                block.remove(item)


def ground_stride(action, arm, feet=("Foot_L", "Foot_R")) -> float:
    """Metres one cycle of a walking or running clip covers, read from the feet:
    a sole on the ground moves backwards under the body as fast as the body
    travels. The game moves the figure that far per cycle, or the feet slide."""
    arm.animation_data_create()
    held = arm.animation_data.action
    arm.animation_data.action = action
    scene = bpy.context.scene
    start, end = int(action.frame_range[0]), int(action.frame_range[1])
    tracks = {foot: [] for foot in feet}
    for frame in range(start, end + 1):
        scene.frame_set(frame)
        for foot in feet:
            tracks[foot].append(arm.matrix_world @ arm.pose.bones[foot].head)
    arm.animation_data.action = held
    speeds = []
    for points in tracks.values():
        floor = min(point.z for point in points)
        for index in range(1, len(points)):
            if max(points[index].z, points[index - 1].z) <= floor + 0.025:
                step = points[index] - points[index - 1]
                speeds.append(Vector((step.x, step.y)).length)
    if not speeds:
        return 0.0
    speeds.sort()
    return speeds[len(speeds) // 2] * (end - start)


def keep_in_place(action, arm, joint: str = "Pelvis") -> float:
    """Remove the root joint's horizontal travel and drift; keep its rise and fall.
    Returns the metres the clip's root travelled before that."""
    root = arm.data.bones[joint]
    axes = arm.matrix_world.to_3x3() @ root.matrix_local.to_3x3()
    curves = [action.fcurves.find('pose.bones["%s"].location' % joint, index=i) for i in range(3)]
    if any(curve is None for curve in curves):
        return 0.0
    frames = sorted({point.co.x for curve in curves for point in curve.keyframe_points})
    first = None
    travelled = 0.0
    for frame in frames:
        local = Vector([curve.evaluate(frame) for curve in curves])
        world = axes @ local
        if first is None:
            first = world.copy()
        travelled = max(travelled, (Vector((world.x, world.y, 0.0)) - Vector((first.x, first.y, 0.0))).length)
        world.x = first.x
        world.y = first.y
        local = axes.inverted() @ world
        for index, curve in enumerate(curves):
            curve.keyframe_points.insert(frame, local[index], options={"REPLACE"})
    return travelled


def root_travel(action, arm, joint: str = "Pelvis") -> list:
    """How far the clip carries the root over the ground: [furthest from its
    first frame, where it ends], in metres. The game places a figure itself, so
    a clip that ends away from where it began would slide the figure back."""
    root = arm.data.bones[joint]
    axes = arm.matrix_world.to_3x3() @ root.matrix_local.to_3x3()
    curves = [action.fcurves.find('pose.bones["%s"].location' % joint, index=i) for i in range(3)]
    if any(curve is None for curve in curves):
        return [0.0, 0.0]
    frames = sorted({point.co.x for curve in curves for point in curve.keyframe_points})
    flat = []
    for frame in frames:
        world = axes @ Vector([curve.evaluate(frame) for curve in curves])
        flat.append(Vector((world.x, world.y, 0.0)))
    return [round(max((point - flat[0]).length for point in flat), 3), round((flat[-1] - flat[0]).length, 3)]


def stand_tall(action, arm, amount: float) -> dict:
    """Take the standing clip's constant bend out of legs, pelvis and trunk.
    Only each joint's average turn is reduced (by `amount`); the clip's own
    movement around it stays. The pelvis is then carried so that the ankles
    stand where they stood. Returns the degrees taken out per joint."""
    arm.animation_data_create()
    held = arm.animation_data.action
    arm.animation_data.action = action
    scene = bpy.context.scene
    start, end = int(action.frame_range[0]), int(action.frame_range[1])

    def ankles() -> Vector:
        return arm.matrix_world @ ((arm.pose.bones["Foot_L"].head + arm.pose.bones["Foot_R"].head) * 0.5)

    before = {}
    for frame in range(start, end + 1):
        scene.frame_set(frame)
        before[frame] = ankles().copy()
    taken = {}
    for joint in STANCE_JOINTS:
        curves = [action.fcurves.find('pose.bones["%s"].rotation_quaternion' % joint, index=i) for i in range(4)]
        if any(curve is None for curve in curves):
            continue
        frames = sorted({point.co.x for curve in curves for point in curve.keyframe_points})
        keys = [Quaternion([curve.evaluate(frame) for curve in curves]).normalized() for frame in frames]
        total = [0.0, 0.0, 0.0, 0.0]
        for key in keys:
            sign = -1.0 if key.dot(keys[0]) < 0.0 else 1.0
            for index in range(4):
                total[index] += key[index] * sign
        mean = Quaternion(total).normalized()
        if mean.w < 0.0:
            mean.negate()
        offset = Quaternion().slerp(mean, amount)
        undo = offset.inverted()
        for frame, key in zip(frames, keys):
            fixed = undo @ key
            for index, curve in enumerate(curves):
                curve.keyframe_points.insert(frame, fixed[index], options={"REPLACE"})
        taken[joint] = round(math.degrees(offset.angle), 1)
    root = arm.data.bones["Pelvis"]
    axes = arm.matrix_world.to_3x3() @ root.matrix_local.to_3x3()
    place = [action.fcurves.find('pose.bones["Pelvis"].location', index=i) for i in range(3)]
    if all(curve is not None for curve in place):
        # Meshy's standing clips carry the ankles a little below where the
        # rigged body stands: the soles then sink into the floor. The lower
        # ankle's usual height is brought back to its standing height.
        stand = min((arm.matrix_world @ arm.data.bones[foot].head_local).z for foot in ("Foot_L", "Foot_R"))
        lows = []
        for frame in range(start, end + 1):
            scene.frame_set(frame)
            lows.append(min((arm.matrix_world @ arm.pose.bones[foot].head).z for foot in ("Foot_L", "Foot_R")) + (before[frame] - ankles()).z)
        lift = Vector((0.0, 0.0, stand - sorted(lows)[len(lows) // 2]))
        taken["floor_lift_m"] = round(lift.z, 4)
        moved = {}
        for frame in range(start, end + 1):
            scene.frame_set(frame)
            moved[frame] = Vector([curve.evaluate(frame) for curve in place]) + axes.inverted() @ (before[frame] - ankles() + lift)
        for frame, local in moved.items():
            for index, curve in enumerate(place):
                curve.keyframe_points.insert(frame, local[index], options={"REPLACE"})
    arm.animation_data.action = held
    return taken


def lay_hair_spikes(body, arm, limit: float) -> int:
    """Generated hair may carry a few needle-thin spikes standing off the head.
    Above the brow each vertex is compared with the hair around it (same
    direction from the middle of the head); what stands off by more than
    `limit` metres is laid back onto the hair. Returns the vertices moved."""
    world = body.matrix_world
    neck = (arm.matrix_world @ arm.data.bones["Head"].head_local).z
    mesh = body.data
    head = [vertex for vertex in mesh.vertices if (world @ vertex.co).z > neck + 0.03]
    if len(head) < 100:
        return 0
    middle = Vector((0.0, 0.0, 0.0))
    for vertex in head:
        middle += world @ vertex.co
    middle /= len(head)
    bins = {}
    polar = {}
    for vertex in head:
        ray = world @ vertex.co - middle
        radius = ray.length
        if radius < 0.01 or ray.z / radius < 0.10:
            continue
        key = (int(math.degrees(math.asin(ray.z / radius)) // 12), int(math.degrees(math.atan2(ray.y, ray.x)) // 15))
        bins.setdefault(key, []).append(radius)
        polar[vertex.index] = (key, ray, radius)
    medians = {key: sorted(values)[len(values) // 2] for key, values in bins.items()}
    moved = 0
    inverse = world.inverted()
    for index, (key, ray, radius) in polar.items():
        if radius > medians[key] + limit:
            mesh.vertices[index].co = inverse @ (middle + ray * (medians[key] / radius))
            moved += 1
    mesh.update()
    return moved


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--person", choices=sorted(PEOPLE), required=True)
    parser.add_argument("--original", type=Path, required=True)
    parser.add_argument("--rigged", type=Path, required=True)
    parser.add_argument("--clip", action="append", default=[], help="NAME=FILE.glb")
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    person = PEOPLE[args.person]
    if digest(args.original) != person["sha256"]:
        raise SystemExit("Original differs from the approved model of " + args.person)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    original = load(args.original)
    approved = surface([obj for obj in original if obj.type == "MESH"])
    discard(original)

    rigged = load(args.rigged)
    arm = next(obj for obj in rigged if obj.type == "ARMATURE")
    # The importer adds a helper shape for the joints; only skinned meshes are the body.
    bodies = [obj for obj in rigged if obj.type == "MESH" and obj.find_armature() == arm]
    built = surface(bodies)
    # Meshy's rigging may split or weld a few seam vertices; it may not reshape the body.
    if abs(built["triangles"] - approved["triangles"]) > approved["triangles"] * .005 or abs(built["width_per_height"] - approved["width_per_height"]) > .01 \
            or abs(built["depth_per_height"] - approved["depth_per_height"]) > .01:
        raise SystemExit("Rigged body is not the approved surface: %s against %s" % (built, approved))
    if abs(built["height"] - person["height"]) > .03 or abs(built["floor"]) > .02:
        raise SystemExit("Rigged body does not stand %.2f m tall on the floor: %s" % (person["height"], built))

    clips = {}
    for entry in args.clip:
        name, _, file = entry.partition("=")
        loaded = load(Path(file))
        source = next(obj for obj in loaded if obj.type == "ARMATURE")
        action = source.animation_data.action
        action.name = name
        action.use_fake_user = True
        clips[name] = action
        discard(loaded)

    # "Spine" is both an old and a new name: rename by way of unused names, and
    # translate every curve path in one pass.
    for old in JOINTS:
        arm.data.bones[old].name = "renaming_" + old
    for old, new in JOINTS.items():
        arm.data.bones["renaming_" + old].name = new
    for obj in bodies:
        for old in JOINTS:
            group = obj.vertex_groups.get("renaming_" + old) or obj.vertex_groups.get(old)
            if group is not None:
                group.name = "renaming_" + old
        for old, new in JOINTS.items():
            group = obj.vertex_groups.get("renaming_" + old)
            if group is not None:
                group.name = new
    path = re.compile(r'pose\.bones\["([^"]+)"\]')
    for action in clips.values():
        for curve in action.fcurves:
            curve.data_path = path.sub(lambda found: 'pose.bones["%s"]' % JOINTS.get(found.group(1), found.group(1)), curve.data_path)
        names = [group.name for group in action.groups]
        for group, name in zip(action.groups, names):
            group.name = "renaming_" + name
        for group, name in zip(action.groups, names):
            group.name = JOINTS.get(name, name)
    missing = [name for name in REQUIRED if name not in arm.data.bones]
    if missing:
        raise SystemExit("Joints the game addresses are missing: " + ", ".join(missing))

    arm.animation_data_create()
    arm.animation_data.action = None
    lengths = {}
    strides = {}
    stance = {}
    travel = {}
    for name, action in clips.items():
        if name not in IN_PLACE:
            travel[name] = root_travel(action, arm)
        if name in IN_PLACE:
            keep_in_place(action, arm)
            strides[name] = round(ground_stride(action, arm), 3)
        if name in STANDING and person.get("stand_tall"):
            stance[name] = stand_tall(action, arm, float(person["stand_tall"]))
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, int(action.frame_range[0]), action)
        strip.name = name
        lengths[name] = round((action.frame_range[1] - action.frame_range[0]) / bpy.context.scene.render.fps, 3)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in bodies:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = bodies[0]
    if len(bodies) > 1:
        bpy.ops.object.join()
    body = bpy.context.object
    body.name = "Body"
    for material in body.data.materials:
        material.name = "Meshy_" + person["asset"]
    welded = weld(body)
    laid = lay_hair_spikes(body, arm, float(person["hair_spike_m"])) if person.get("hair_spike_m") else 0
    full = len(body.data.polygons)
    images = [image for image in bpy.data.images if image.size[0] > 0]
    sizes = {image.name: tuple(image.size) for image in images}
    args.out.mkdir(parents=True, exist_ok=True)
    files = []
    for level, triangles, texture in TIERS:
        bpy.ops.object.select_all(action="DESELECT")
        body.select_set(True)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.duplicate()
        tier = bpy.context.object
        modifier = tier.modifiers.new("Reduce", "DECIMATE")
        modifier.ratio = min(1.0, triangles / full)
        # Reduce before the skin so every remaining vertex keeps its weights.
        bpy.ops.object.modifier_move_to_index(modifier=modifier.name, index=0)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        torn = open_edges(tier.data)
        # A reduced tier may not open rims the welded body does not have.
        if torn > welded["open_edges_welded"] + max(24, len(tier.data.polygons) // 400):
            raise SystemExit("Tier %d is torn: %d open edges against %d on the welded body" % (level, torn, welded["open_edges_welded"]))
        for image in images:
            if max(image.size) > texture:
                image.scale(texture, texture)
        body.hide_set(True)
        bpy.ops.object.select_all(action="DESELECT")
        tier.select_set(True)
        arm.select_set(True)
        path = args.out / ("%s_%d.glb" % (person["asset"], level))
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=False,
                                  export_animations=True, export_animation_mode="NLA_TRACKS", export_skins=True,
                                  export_image_format="JPEG", export_jpeg_quality=90, export_yup=True,
                                  export_force_sampling=True, export_optimize_animation_size=True)
        files.append({"name": path.name, "bytes": path.stat().st_size, "sha256": digest(path),
                      "triangles": len(tier.data.polygons), "open_edges": torn, "texture": texture})
        body.hide_set(False)
        bpy.data.objects.remove(tier, do_unlink=True)
    report = {"schema": "imperathen.story-parent-build/v1", "person": args.person, "asset": person["asset"],
              "original_sha256": person["sha256"], "rigged_sha256": digest(args.rigged),
              "approved_surface": approved, "rigged_surface": built, "source_textures": sizes, "weld": welded,
              "joints": len(arm.data.bones), "clips": lengths, "strides_m": strides, "root_travel_m": travel, "stance_degrees_taken": stance,
              "hair_spike_vertices_laid": laid, "files": files,
              "note": "Skeleton, skin and clips are Meshy's rigging and animation of the approved original."}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=1) + "\n")
    print("STORY_PARENT_BUILD", json.dumps({"person": args.person, "clips": lengths, "files": [f["name"] for f in files]}))


if __name__ == "__main__":
    main()
