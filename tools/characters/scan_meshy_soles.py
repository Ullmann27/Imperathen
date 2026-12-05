#!/usr/bin/env python3
"""Height of a Meshy figure's soles over its origin in every clip, on the real skinned triangles.

Meshy's clips do not all stand on the floor: its standing clips carry the feet
some three centimetres below where the rigged body stands, its walk a little
above. Joint heights cannot show that (a pitched foot hides it), so this tool
skins the built figure in Blender and reads the lowest vertex of the feet
(vertices bound mostly to Foot_*/Toe_*) at every second frame.

  blender -b -P tools/characters/scan_meshy_soles.py -- --figure FIGURE.glb \
      [--pack PACK.glb ...] --report REPORT.json

Without --pack the figure's own clips are read. With packs (the motion
library, which is animated on the donor's skeleton) the figure must be the
donor. Reports per clip the lowest, the 15th-percentile and the median sole
height in metres. Private models and packs stay out of the public repository.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import bpy
import numpy as np

FEET = ("Foot_L", "Foot_R", "Toe_L", "Toe_R")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--figure", type=Path, required=True)
    parser.add_argument("--pack", type=Path, action="append", default=[])
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--step", type=int, default=2)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(args.figure))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
    feet = {}
    for mesh in meshes:
        groups = {g.index for g in mesh.vertex_groups if g.name in FEET}
        chosen = [v.index for v in mesh.data.vertices if sum(g.weight for g in v.groups if g.group in groups) >= 0.5]
        if chosen:
            feet[mesh.name] = np.array(chosen, dtype=np.int64)
    if not feet:
        raise SystemExit("No vertices bound to the feet: %s" % args.figure)
    own = {a.name for a in bpy.data.actions}
    sources = {}
    if args.pack:
        for pack in args.pack:
            before = set(bpy.data.actions.keys())
            bpy.ops.import_scene.gltf(filepath=str(pack))
            for name in set(bpy.data.actions.keys()) - before:
                sources[name.rsplit("_MotionDonor", 1)[0]] = bpy.data.actions[name]
    else:
        for name in own:
            sources[name.rsplit("_" + arm.name, 1)[0].split("_SmartRig")[0]] = bpy.data.actions[name]
    scene = bpy.context.scene
    arm.animation_data_create()

    def lowest() -> float:
        graph = bpy.context.evaluated_depsgraph_get()
        low = 1e9
        for mesh in meshes:
            if mesh.name not in feet:
                continue
            shaped = mesh.evaluated_get(graph)
            data = shaped.to_mesh()
            places = np.empty(len(data.vertices) * 3, dtype=np.float32)
            data.vertices.foreach_get("co", places)
            world = np.array(shaped.matrix_world)
            chosen = places.reshape(-1, 3)[feet[mesh.name]]
            low = min(low, float((chosen @ world[2, :3] + world[2, 3]).min()))
            shaped.to_mesh_clear()
        return low

    arm.animation_data.action = None
    for bone in arm.pose.bones:
        bone.location = (0, 0, 0)
        bone.rotation_quaternion = (1, 0, 0, 0)
        bone.scale = (1, 1, 1)
    scene.frame_set(0)
    report = {"schema": "imperathen.meshy-sole-scan/v1", "figure": args.figure.name, "rest_m": round(lowest(), 4),
              "foot_vertices": int(sum(len(v) for v in feet.values())), "clips": {}}
    for name in sorted(sources):
        action = sources[name]
        arm.animation_data.action = action
        start, end = int(action.frame_range[0]), int(action.frame_range[1])
        lows = []
        for frame in range(start, end + 1, args.step):
            scene.frame_set(frame)
            lows.append(lowest())
        lows.sort()
        report["clips"][name] = {"lowest_m": round(lows[0], 4), "p15_m": round(lows[int(len(lows) * 0.15)], 4),
                                 "median_m": round(lows[len(lows) // 2], 4), "frames": len(lows)}
    args.report.write_text(json.dumps(report, indent=1) + "\n")
    print("MESHY_SOLE_SCAN %s clips=%d rest=%.4f" % (args.figure.name, len(report["clips"]), report["rest_m"]))


main()
