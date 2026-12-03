#!/usr/bin/env python3
"""Pack clips of Meshy's animation library into skeleton-only GLBs for the game.

Every clip was ordered once from Meshy's animation service on one donor rig
(the downloaded files carry that figure's mesh and stay private). Here the mesh
is dropped; what remains is the donor skeleton with the game's joint names and
one animation per clip, sampled at half the frame rate. The game carries these
clips over to every figure built on Meshy's rig (meshy_motion_library.gd).

    blender -b -P tools/characters/build_meshy_motion_library.py -- \\
        --raw DIR --keep library_keep.json [--only SubCategory,...]

`DIR/<action_id>.glb` is read for every entry of the keep list.
Packs:   prototype/assets/meshy/motions/<sub_category>.glb
Catalog: prototype/assets/meshy/motions/catalog.json (merged per pack)
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "prototype/assets/meshy/motions"
CATALOG = OUT / "catalog.json"
# Meshy's joint names -> the names the game addresses (as in build_story_parent.py).
JOINTS = {"Hips": "Pelvis", "Spine02": "Spine", "Spine01": "Chest", "Spine": "UpperChest", "neck": "Neck"}
for _side, _letter in (("Left", "L"), ("Right", "R")):
    JOINTS.update({_side + "Shoulder": "Clavicle_" + _letter, _side + "Arm": "Arm_" + _letter,
                   _side + "ForeArm": "Forearm_" + _letter, _side + "Hand": "Hand_" + _letter,
                   _side + "UpLeg": "Thigh_" + _letter, _side + "Leg": "Shin_" + _letter,
                   _side + "Foot": "Foot_" + _letter, _side + "ToeBase": "Toe_" + _letter})
# Clips that run on while their state lasts; every other clip plays once.
LOOPING = re.compile(r"^(idle|.*\bidle\b.*|.*walk.*|.*run\b.*|run .*|.*sprint.*|.*charge.*|.*crawl.*|swim.*|.*climb loop.*|"
                     r".*ladder climb$|.*hang idle.*|sleep.*|.*strut.*|.*combat idel.*|.*stance$)", re.I)
ONCE = re.compile(r"turn|transition|stop|pick|jump|to walk|sit\b|stand up|look back|fall|vault", re.I)


def looping(name: str) -> bool:
    if re.search(r"turn|transition|\bto\b|\bthen\b|stop|pick|look back|fall|vault|wake|lie down", name, re.I):
        return False
    return bool(re.search(r"idle|idel|\bstance\b|doz|sleep", name, re.I)) or (bool(LOOPING.match(name)) and not ONCE.search(name))


def slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def discard(objects) -> None:
    for obj in objects:
        bpy.data.objects.remove(obj, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.textures):
        for item in list(block):
            if item.users == 0:
                block.remove(item)


def load(path: Path):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return [obj for obj in bpy.context.scene.objects if obj not in before]


def rename(arm, action) -> None:
    path = re.compile(r'pose\.bones\["([^"]+)"\]')
    for curve in action.fcurves:
        curve.data_path = path.sub(lambda found: 'pose.bones["%s"]' % JOINTS.get(found.group(1), found.group(1)), curve.data_path)


def travel(action, arm) -> list:
    root = arm.data.bones["Pelvis"]
    axes = arm.matrix_world.to_3x3() @ root.matrix_local.to_3x3()
    curves = [action.fcurves.find('pose.bones["Pelvis"].location', index=i) for i in range(3)]
    if any(curve is None for curve in curves):
        return [0.0, 0.0]
    frames = sorted({point.co.x for curve in curves for point in curve.keyframe_points})
    flat = []
    for frame in frames:
        world = axes @ Vector([curve.evaluate(frame) for curve in curves])
        flat.append(Vector((world.x, world.y, 0.0)))
    return [round(max((point - flat[0]).length for point in flat), 3), round((flat[-1] - flat[0]).length, 3)]


def build(sub_category: str, entries: list, raw: Path, catalog: dict) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    master = None
    used = set(catalog["clips"]) - {key for key, item in catalog["clips"].items() if item["pack"] == slug(sub_category)}
    packed = {}
    for entry in entries:
        source = raw / (str(entry["action_id"]) + ".glb")
        if not source.is_file():
            continue
        loaded = load(source)
        arm = next(obj for obj in loaded if obj.type == "ARMATURE")
        action = arm.animation_data.action
        key = slug(entry["name"])
        while key in used or key in packed:
            key += "_b"
        action.name = key
        action.use_fake_user = True
        if master is None:
            master = arm
            discard([obj for obj in loaded if obj is not arm])
            for old in JOINTS:
                master.data.bones[old].name = "renaming_" + old
            for old, new in JOINTS.items():
                master.data.bones["renaming_" + old].name = new
            master.name = "MotionDonor"
            master.animation_data.action = None
            # The importer leaves the first clip in a track of its own.
            for track in list(master.animation_data.nla_tracks):
                master.animation_data.nla_tracks.remove(track)
        else:
            discard(loaded)
        rename(master, action)
        fps = bpy.context.scene.render.fps
        name = entry["name"].strip()
        packed[key] = {"action_id": entry["action_id"], "name": name, "category": entry["category"], "sub_category": sub_category,
                       "pack": slug(sub_category), "seconds": round((action.frame_range[1] - action.frame_range[0]) / fps, 3),
                       "loop": looping(name), "root_travel_m": travel(action, master)}
        track = master.animation_data.nla_tracks.new()
        track.name = key
        strip = track.strips.new(key, int(action.frame_range[0]), action)
        strip.name = key
    if master is None:
        print("MOTION_PACK_EMPTY " + sub_category)
        return
    bpy.ops.object.select_all(action="DESELECT")
    master.select_set(True)
    bpy.context.view_layer.objects.active = master
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / (slug(sub_category) + ".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_yup=True,
                              export_animations=True, export_animation_mode="NLA_TRACKS", export_frame_step=2,
                              export_optimize_animation_size=True, export_force_sampling=True, export_skins=True,
                              export_def_bones=False, export_anim_single_armature=True)
    for key in [key for key, item in catalog["clips"].items() if item["pack"] == slug(sub_category)]:
        del catalog["clips"][key]
    catalog["clips"].update(packed)
    print("MOTION_PACK_BUILT %s clips=%d bytes=%d" % (path.name, len(packed), path.stat().st_size))


def main() -> None:
    args = sys.argv[sys.argv.index("--") + 1:]
    raw = Path(args[args.index("--raw") + 1])
    keep = json.loads(Path(args[args.index("--keep") + 1]).read_text())
    only = set(args[args.index("--only") + 1].split(",")) if "--only" in args else None
    catalog = json.loads(CATALOG.read_text()) if CATALOG.exists() else {
        "schema": "imperathen.meshy-motion-catalog/v1",
        "note": "Clips of Meshy's animation library, ordered once on the donor rig named here and carried over to every figure on Meshy's rig.",
        "donor": "story_severus", "clips": {}}
    groups = {}
    for entry in keep:
        groups.setdefault(entry["sub_category"], []).append(entry)
    for sub_category, entries in groups.items():
        if only is None or sub_category in only:
            build(sub_category, entries, raw, catalog)
            CATALOG.write_text(json.dumps(catalog, indent=1, sort_keys=True) + "\n")


main()
