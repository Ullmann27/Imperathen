#!/usr/bin/env python3
"""Build a small, anatomy-independent gait profile from the existing ACCAD input.

No mesh, skin, root motion or gameplay state is produced. CharacterMotion samples
these canonical directions using each target rig's own limb lengths. The same
physics body and stance solver continue to own travel and foot contacts.
"""
import argparse
import hashlib
import json
from pathlib import Path
import zipfile

import numpy as np
from scipy.spatial.transform import Rotation

from accad_bvh import load_bvh, unit

SOURCE_SHA256 = "f30dc56f8557d4b9f1bd6b8b0c4218c076471de0a9c1a20f3bc4a8b776cc14b1"
GAITS = {
    "march": ("Male2_B3_Walk.bvh", 249, 369, 0.53),
    "run": ("Male2_C3_Run.bvh", 16, 39, 0.32),
}


def frame(across, up):
    left = unit(across)
    vertical = unit(up - left * np.dot(up, left))
    forward = unit(np.cross(left, vertical))
    return np.column_stack((left, vertical, forward))


def close_quaternions(matrices):
    """Distribute source cycle drift; first and last samples are identical."""
    matrices = np.asarray(matrices)
    correction = Rotation.from_matrix(matrices[-1].T @ matrices[0]).as_rotvec()
    for i, t in enumerate(np.linspace(0, 1, len(matrices))):
        matrices[i] = matrices[i] @ Rotation.from_rotvec(correction * t).as_matrix()
    quaternions = Rotation.from_matrix(matrices).as_quat()
    for i in range(1, len(quaternions)):
        if np.dot(quaternions[i - 1], quaternions[i]) < 0:
            quaternions[i] *= -1
    quaternions[-1] = quaternions[0]
    return quaternions


def build(archive):
    result = {}
    for action, (filename, start, end, stance) in GAITS.items():
        source = archive.read(filename)
        names, positions, _, dt = load_bvh(source)
        ids = {name: index for index, name in enumerate(names)}
        leg = (np.linalg.norm(positions[0, ids["RightLeg"]] - positions[0, ids["RightUpLeg"]])
               + np.linalg.norm(positions[0, ids["RightFoot"]] - positions[0, ids["RightLeg"]]))
        travel = positions[end, ids["Hips"]] - positions[start, ids["Hips"]]
        travel[1] = 0
        forward = unit(travel)
        canonical = np.stack((unit(np.cross([0, 1, 0], forward)), [0, 1, 0], forward))
        seconds = (end - start) * dt
        ticks = np.linspace(start, end, round(seconds * 60) + 1)
        lower = np.floor(ticks).astype(int)
        upper = np.minimum(lower + 1, len(positions) - 1)
        weight = (ticks - lower)[:, None, None]
        samples = (positions[lower] * (1 - weight) + positions[upper] * weight) @ canonical.T
        if np.mean(samples[:, ids["LeftUpLeg"], 0] - samples[:, ids["RightUpLeg"], 0]) <= 0:
            raise ValueError(f"{action}: source handedness does not match the mesh convention")
        rotations = {"pelvis": [], "spine": []}
        directions = {bone + "_" + side: [] for side in ("L", "R") for bone in ("upper", "lower")}
        for sample in samples:
            rotations["pelvis"].append(frame(sample[ids["LeftUpLeg"]] - sample[ids["RightUpLeg"]], [0, 1, 0]))
            rotations["spine"].append(frame(sample[ids["LeftArm"]] - sample[ids["RightArm"]], sample[ids["Neck"]] - sample[ids["Hips"]]))
            for side, source_side in (("L", "Left"), ("R", "Right")):
                directions["upper_" + side].append(unit(sample[ids[source_side + "ForeArm"]] - sample[ids[source_side + "Arm"]]))
                directions["lower_" + side].append(unit(sample[ids[source_side + "Hand"]] - sample[ids[source_side + "ForeArm"]]))
        rotations = {key: close_quaternions(value) for key, value in rotations.items()}
        for key, value in directions.items():
            value = np.asarray(value)
            value -= np.linspace(0, 1, len(value))[:, None] * (value[-1] - value[0])
            value /= np.linalg.norm(value, axis=1)[:, None]
            value[-1] = value[0]
            directions[key] = value
        packed = []
        for i in range(len(samples)):
            packed.append({key: np.round(value[i], 7).tolist() for key, value in (rotations | directions).items()})
        result[action] = {
            "source": filename, "source_sha256": hashlib.sha256(source).hexdigest(),
            "source_frames": [start, end], "seconds": seconds,
            "stride_per_leg": float(np.linalg.norm(travel) / leg), "stance_fraction": stance,
            "samples": packed,
        }
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=Path)
    parser.add_argument("--output", type=Path, default=Path("prototype/assets/animations/shared_humanoid_gaits.json"))
    args = parser.parse_args()
    if hashlib.sha256(args.source.read_bytes()).hexdigest() != SOURCE_SHA256:
        raise ValueError("The input is not the project's pinned ACCAD Male2 archive")
    with zipfile.ZipFile(args.source) as archive:
        clips = build(archive)
    payload = {
        "schema": 1,
        "source_credit": "The Ohio State University Advanced Computing Center for the Arts and Design (ACCAD), Male 2 motion capture, CC BY 3.0",
        "source_url": "https://accad.osu.edu/research/motion-lab/system-data",
        "source_archive_sha256": SOURCE_SHA256,
        "purpose": "Canonical body and arm directions; target anatomy, collision travel and stance contacts remain authoritative in CharacterMotion",
        "clips": clips,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, separators=(",", ":"), ensure_ascii=False) + "\n")
    print(json.dumps({"output": str(args.output), "bytes": args.output.stat().st_size,
                      "clips": {name: {"samples": len(data["samples"]), "stride_per_leg": data["stride_per_leg"]}
                                for name, data in clips.items()}}))


if __name__ == "__main__":
    main()
