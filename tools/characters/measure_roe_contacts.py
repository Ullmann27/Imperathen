#!/usr/bin/env python3
"""Sample the four original hoof surfaces for runtime placement on Valdora's terrain.

Requires NumPy and SciPy. Input is the GLB produced by prepare_roe_deer.py.
"""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation
from prepare_roe_deer import read_glb


def accessor(doc, data, index):
    field = doc["accessors"][index]
    view = doc["bufferViews"][field["bufferView"]]
    dtype = {5121: "<u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[field["componentType"]]
    width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[field["type"]]
    if view.get("byteStride", width * np.dtype(dtype).itemsize) != width * np.dtype(dtype).itemsize:
        raise ValueError("Unexpected interleaved buffer in Meshy input")
    return np.frombuffer(data, dtype, field["count"] * width,
                         view.get("byteOffset", 0) + field.get("byteOffset", 0)).reshape(-1, width)


def sample_contacts(doc, data, action):
    nodes = doc["nodes"]
    attrs = doc["meshes"][0]["primitives"][0]["attributes"]
    positions = accessor(doc, data, attrs["POSITION"])
    hoof = positions[:, 1] < .045
    vertices = positions[hoof]
    feet = [(vertices[:, 0] * side > 0) & (vertices[:, 2] * end > 0)
            for side, end in [(1, 1), (-1, 1), (1, -1), (-1, -1)]]
    if min(group.sum() for group in feet) < 20:
        raise ValueError("Four distinct hoof surfaces required")
    vertices = np.column_stack((vertices, np.ones(len(vertices))))
    skin = doc["skins"][0]
    bind = accessor(doc, data, skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    weights = accessor(doc, data, attrs["WEIGHTS_0"])[hoof]
    joints = accessor(doc, data, attrs["JOINTS_0"])[hoof]
    defaults = {"translation": [0, 0, 0], "rotation": [0, 0, 0, 1], "scale": [1, 1, 1]}
    rest = {k: np.array([n.get(k, d) for n in nodes], dtype=float) for k, d in defaults.items()}
    curves = []
    for channel in action["channels"]:
        sampler = action["samplers"][channel["sampler"]]
        if sampler.get("interpolation", "LINEAR") != "LINEAR":
            raise ValueError("Unexpected interpolation in Meshy export")
        curves.append((channel["target"], accessor(doc, data, sampler["input"]).ravel(),
                       accessor(doc, data, sampler["output"])))
    duration = float(max(times[-1] for _, times, _ in curves))
    frames = []
    for time in np.linspace(0, duration, round(duration * 60) + 1):
        pose = {key: values.copy() for key, values in rest.items()}
        for target, times, values in curves:
            i = np.clip(np.searchsorted(times, time, "right")-1, 0, len(times)-1)
            k = min(i+1, len(times)-1)
            w = (time-times[i])/(times[k]-times[i]) if k != i else 0
            value = values[k]
            if target["path"] == "rotation" and values[i] @ value < 0:
                value = -value
            pose[target["path"]][target["node"]] = (1-w)*values[i] + w*value
        matrices = np.broadcast_to(np.eye(4), (len(nodes), 4, 4)).copy()
        matrices[:, :3, 3] = pose["translation"]
        matrices[:, :3, :3] = Rotation.from_quat(pose["rotation"]).as_matrix() * pose["scale"][:, None, :]
        stack = list(doc["scenes"][0]["nodes"])
        while stack:
            parent = stack.pop()
            for child in nodes[parent].get("children", []):
                matrices[child] = matrices[parent] @ matrices[child]
                stack.append(child)
        transforms = (matrices[skin["joints"]] @ bind)[joints]
        points = np.einsum("vjab,vb,vj->va", transforms, vertices, weights)[:, :3]
        soles = []
        for foot in feet:
            surface = points[foot]
            x, _, z = surface.mean(axis=0)
            soles.append([x, surface[:, 1].min(), z])
        frames.append(soles)
    soles = np.array(frames)
    speed = -np.diff(soles[:, :, 2], axis=0) * (len(frames)-1) / duration
    height = soles[:-1, :, 1]
    near_ground = height < height.min(axis=1)[:, None] + .025
    travel = np.where(near_ground, speed, -np.inf).max(axis=1)
    if action["name"] == "Run":
        # Continue across the airborne portion of the bound.
        travel = np.where((height.min(axis=1) > .05) | (travel < .35), 2.65, travel)
    if action["name"] == "Idle":
        travel.fill(0)
    return {"duration": duration, "soles": soles.round(5).tolist(),
            "travel": np.maximum(0, travel).round(5).tolist()}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glb", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    doc, data = read_glb(args.glb)
    profiles = {action["name"]: sample_contacts(doc, data, action) for action in doc["animations"]}
    args.output.write_text(json.dumps(profiles, separators=(",", ":"), allow_nan=False)+"\n")
