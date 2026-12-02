#!/usr/bin/env python3
"""Extract reviewed Motion_18 clip rotations without vendoring the source rig or mesh.

Usage: python3 tools/characters/extract_motion18.py --source MOTION_18.glb \
       --output prototype/assets/animations/motion18_profiles.json
Requires the same NumPy and SciPy as fit_quaternius_gaits.py.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

from retarget_accad_youth import decode, read_access

SOURCE = "4ebeb193f4ef97ccaef88e3f3765a656e4a0e2eda6f14ecc7f19e8ef43e145f0"
FPS = 24
PROFILES = {
    "Caesar_ProudWalk": ("hist:caesar", "loop", 33),
    "Brutus_RestrainedWalk": ("hist:brutus", "loop", 39),
    "Brutus_Guilt": ("hist:brutus", "once", 77),
    "NPC_GreetWarm": ("npc:adult", "once", 51),
    "NPC_ExplainMarket": ("npc:adult", "once", 75),
    "NPC_ForgeRest": ("npc:adult", "once", 67),
    "NPC_ListenConcern": ("npc:adult", "once", 63),
}
BONES = {"Spine": ("spine_01", "spine_02", "spine_03"),
         "Head": ("neck_01", "Head")}
LEGS = {}
for side in ("L", "R"):
    tag = side.lower()
    BONES.update({f"Arm_{side}": (f"clavicle_{tag}", f"upperarm_{tag}"),
                  f"Forearm_{side}": (f"lowerarm_{tag}",),
                  f"Hand_{side}": (f"hand_{tag}",)})
    LEGS.update({f"Thigh_{side}": (f"thigh_{tag}",),
                 f"Shin_{side}": (f"calf_{tag}",),
                 f"Foot_{side}": (f"foot_{tag}",)})


def extract(path: Path) -> dict:
    if hashlib.sha256(path.read_bytes()).hexdigest() != SOURCE:
        raise ValueError("Source does not match the delivered CC0 Motion_18 GLB checksum")
    gltf, binary = decode(path)
    nodes = gltf["nodes"]
    joints = gltf["skins"][0]["joints"]
    ids = {nodes[i]["name"]: i for i in joints}
    if len(joints) != 65 or len(ids) != 65 or len(gltf["skins"]) != 1:
        raise ValueError("Expected the original neutral 65-joint source")
    parents = {child: i for i, node in enumerate(nodes)
               for child in node.get("children", [])}
    local = [Rotation.from_quat(n.get("rotation", [0, 0, 0, 1])) for n in nodes]

    def global_rest(i):
        return local[i] if i not in parents else global_rest(parents[i]) * local[i]

    admitted = {}
    animations = {anim["name"]: anim for anim in gltf["animations"]}
    for name, (identity, mode, frames) in PROFILES.items():
        anim = animations[name]
        times = np.arange(frames, dtype=float) / FPS
        keys = {}
        for chan in anim["channels"]:
            if chan["target"]["path"] != "rotation":
                continue
            bone = chan["target"]["node"]
            if bone in keys:
                raise ValueError(f"{name}: duplicate rotation for bone {bone}")
            sampler = anim["samplers"][chan["sampler"]]
            samples = read_access(gltf, binary, sampler["input"]).ravel()
            values = Rotation.from_quat(read_access(gltf, binary, sampler["output"]))
            if not np.all(np.diff(samples) > 0) or not np.isfinite(samples).all():
                raise ValueError(f"{name}: invalid timestamps")
            # Blender starts these authored actions at frame 1. Normalize
            # that exact first key to time zero, not the GLB scene origin.
            if len(samples) > 1 and (abs(samples[0] - 1 / FPS) > 0.00001
                                     or abs(samples[-1] - frames / FPS) > 0.00001):
                raise ValueError(f"{name}: source action frame range changed")
            at = np.clip(times + 1 / FPS, samples[0], samples[-1])
            kind = sampler.get("interpolation", "LINEAR")
            if len(samples) == 1 or kind == "STEP":
                keys[bone] = values[np.maximum(0, np.searchsorted(samples, at, side="right") - 1)]
            elif kind == "LINEAR":
                keys[bone] = Slerp(samples, values)(at)
            else:
                raise ValueError(f"{name}: unreviewed interpolation {kind}")

        rotations = {}
        model_bones = BONES | (LEGS if mode == "loop" else {})
        for target, sources in model_bones.items():
            ordered = [ids[n] for n in sources]
            tracks = keys[ordered[0]]
            for a, b in zip(ordered, ordered[1:]):
                if parents[b] != a:
                    raise ValueError(f"{name}: noncontiguous source chain for {target}")
                tracks = tracks * keys[b]
            # Remove the clip's first pose, not the source T-pose. Conjugate
            # through the neutral *joint* frame to express the local change
            # in model axes. The destination model supplies its own joint
            # roll, limb lengths, source stance, trajectories and locomotion.
            rest = global_rest(ordered[-1])
            model = rest * tracks[0].inv() * tracks * rest.inv()
            q = model.as_quat()
            for i in range(1, len(q)):
                if q[i - 1] @ q[i] < 0:
                    q[i] *= -1
            if mode == "loop":
                error = float((model[-1] * model[0].inv()).magnitude())
                if error > np.deg2rad(3):
                    raise ValueError(f"{name}: loop opens by {np.rad2deg(error):.2f}° on {target}")
                # Close only a small bounded source seam and distribute the
                # correction over the cycle instead of snapping at wraparound.
                correction = Rotation.from_rotvec(-times[:, None] / times[-1] * model[-1].as_rotvec())
                q = (correction * model).as_quat()
                q[-1] = q[0]
            vals = np.round(q, 6)
            vals[np.abs(vals) < 0.0000005] = 0.0
            rotations[target] = vals.tolist()
        admitted[name] = {"identity": identity, "mode": mode, "duration": round(float(times[-1]), 8),
                          "frames": frames, "rotation_model_deltas": rotations}
    return {"schema": 1, "source": "IMPERATHEN_Motion_18.glb",
            "source_sha256": SOURCE, "license": "CC0-1.0", "fps": FPS, "clips": admitted}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    payload = extract(args.source)
    # One row per track makes changes auditable without printing >10,000 lines.
    rows = []
    for name, clip in payload.pop("clips").items():
        tracks = clip.pop("rotation_model_deltas")
        clip_header = json.dumps(clip, separators=(",", ":"))[:-1]
        rotation_rows = [f"      {json.dumps(bone)}: {json.dumps(keys, separators=(',', ':'))}"
                         for bone, keys in tracks.items()]
        rows.append(f"  {json.dumps(name)}: {clip_header},\"rotation_model_deltas\": {{\n"
                    + ",\n".join(rotation_rows) + "\n    }}")
    body = json.dumps(payload, indent=2)[:-2] + ',\n  "clips": {\n' + ",\n".join(rows) + "\n  }\n}\n"
    args.output.write_text(body, encoding="utf-8")


if __name__ == "__main__":
    main()
