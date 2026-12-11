#!/usr/bin/env python3
"""Closed arm skin for the civilian youth (D-032).

The civilian variant is cut out of an armoured Meshy shell. Under the shoulder
guards and the old linen sleeve that shell has no arm at all, and under the
bracers only projected remnants: between the wool sleeve and the hand the skin
was a set of loose shreds with open borders, visible as missing upper arm,
torn elbow and torn wrist in every close shot.

This step runs on the final civilian LODs (after clear_youth_civil_arms.py)
and replaces, per side, all skin between shoulder and wrist by one closed
surface:
  * a swept tube on the arm bones from inside the sleeve dome to 3 cm inside
    the hand, with a muscle profile (deltoid, biceps, elbow, forearm belly) and
    the measured wrist cross-section of the original hand;
  * skinned with the rig's own convention (extend_youth_rig.py): clavicle
    share at the shoulder, twist bones along the middle of each segment,
    smooth elbow and wrist;
  * its own small skin texture in the tone of the original hands.
The armoured original holds a sword: with the hilt cut away its right hand is
half a hand (LOD 0: 155 cm2 of skin against 269 cm2 on the left). The right
hand is therefore replaced by the mirrored left hand, set rigidly on the right
hand's own joints. The open rim of each hand is drawn in onto the new arm.
Head, legs, garment, rig, bind matrices and clips are not changed.

Never commit the outputs: they are derivatives of a private user-owned Meshy
asset. Only this tool is tracked.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_youth_civil_outfit import DTYPE, SKIN_ROUGHNESS, TYPE_N, Glb, rest_joints, weld  # noqa: E402
from youth_anatomy import skin_color  # noqa: E402
from youth_civil_texture import jpeg_bytes, value_noise3  # noqa: E402

MARKER = "imperathen_youth_civil_arms"
MATERIAL = "YouthArmSkin"
SKIN_MATERIALS = ("Material_0", "Youth hand cut repair")
GRID = {0: (28, 46), 1: (20, 32), 2: (12, 20), 3: (8, 12)}  # vertices around, rings along
TEXTURE = {0: (256, 512), 1: (128, 256), 2: (64, 128), 3: (32, 64)}
CAP_M = 0.03
# Wrist of the 1.50 m youth, half width and half thickness. The border of the
# original hand is too ragged to measure it there.
WRIST_SEMI_M = (0.027, 0.0205)
# Remnants of the bracer rim are weighted to the hand: a ragged collar wider
# than any wrist, up to this share of the forearm length past the wrist.
CUFF_T = 1.10
CUFF_RADIUS_M = 0.039
# Heel of the hand, half width and half thickness; loose border faces of the
# old hand rim that stand out beyond it by this factor are peeled off.
HAND_BASE_M = (0.034, 0.0256)
RIM_FACTOR = 1.2
COLLAR_T = 1.18
COLLAR_COSINE = 0.55
HAND_FROM_T = 1.10
# The fist is not centred on the rig's hand joints: the arm runs into the
# middle of the original hand surface in this span past the wrist.
FIST_T = (1.12, 1.28)
# The arm ends this far past the wrist, short of the crook of the closed hand
# where a held handle lies.
INTO_HAND_M = 0.032
# The rim of the hand is drawn in onto the arm over this length past its cut.
RIM_TAPER_M = 0.018
RIM_PROUD_M = 0.0006
ARM = ("Arm_", "UpperArmTwist_", "Forearm_", "ForearmTwist_")
HAND = ("Hand_", "Palm_", "FingerCurl_", "Thumb_")
# Radius along the upper arm (share of its length from the shoulder joint):
# deltoid, biceps, the narrowing above the elbow, the elbow itself.
UPPER = ((0.0, 0.0415), (0.25, 0.043), (0.55, 0.0405), (0.85, 0.036), (1.0, 0.0355))
# Forearm belly below the elbow, then down to the measured wrist.
FORE = ((0.15, 0.0375), (0.45, 0.0325))


def sm(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bell(a, b, c, d, u):
    return sm(a, b, u) * (1 - sm(c, d, u))


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def raw(g: Glb, index: int) -> np.ndarray:
    """Accessor values in their stored component type (no normalisation)."""
    a = g.d["accessors"][index]
    dt = np.dtype(DTYPE[a["componentType"]]).newbyteorder("<")
    n = TYPE_N[a["type"]]
    if "bufferView" in a:
        v = g.d["bufferViews"][a["bufferView"]]
        out = np.ndarray((a["count"], n), dtype=dt, buffer=g.b, offset=v.get("byteOffset", 0) + a.get("byteOffset", 0),
                         strides=(v.get("byteStride", dt.itemsize * n), dt.itemsize)).copy()
    else:
        out = np.zeros((a["count"], n), dt)
    if "sparse" in a:
        s = a["sparse"]
        iv, vv = g.d["bufferViews"][s["indices"]["bufferView"]], g.d["bufferViews"][s["values"]["bufferView"]]
        idt = np.dtype(DTYPE[s["indices"]["componentType"]]).newbyteorder("<")
        index_at = iv.get("byteOffset", 0) + s["indices"].get("byteOffset", 0)
        value_at = vv.get("byteOffset", 0) + s["values"].get("byteOffset", 0)
        out[np.frombuffer(g.b, idt, s["count"], index_at)] = np.frombuffer(g.b, dt, s["count"] * n, value_at).reshape(-1, n)
    return out


def put(g: Glb, array, like: int, bounds=False) -> int:
    a = g.d["accessors"][like]
    index = g.append(array, a["type"], a["componentType"], 34962, bounds)
    if a.get("normalized"):
        g.d["accessors"][index]["normalized"] = True
    return index


def keep_faces(g: Glb, primitive: dict, keep: np.ndarray) -> None:
    """Drop faces and the vertices only they used, in every attribute and morph target."""
    faces = raw(g, primitive["indices"]).reshape(-1, 3).astype(np.int64)[keep]
    used = np.unique(faces)
    remap = np.full(g.d["accessors"][primitive["attributes"]["POSITION"]]["count"], -1, np.int64)
    remap[used] = np.arange(len(used))
    for group in [primitive["attributes"]] + primitive.get("targets", []):
        for name, accessor in list(group.items()):
            group[name] = put(g, raw(g, accessor)[used], accessor, name == "POSITION")
    primitive["indices"] = g.append(remap[faces], "SCALAR", 5125, 34963)


def body(g: Glb) -> dict:
    return next(m for m in g.d["meshes"] if any("JOINTS_0" in p["attributes"] for p in m["primitives"]))


def material_name(g: Glb, primitive: dict) -> str:
    return g.d["materials"][primitive["material"]].get("name", "")


def skin_arrays(g: Glb, primitive: dict, names: list):
    v = raw(g, primitive["attributes"]["POSITION"]).astype(float)
    joints = raw(g, primitive["attributes"]["JOINTS_0"]).astype(int)
    weights = g.read(primitive["attributes"]["WEIGHTS_0"]).astype(float)
    weights /= np.maximum(weights.sum(1, keepdims=True), 1e-12)
    share = {}
    for side in "LR":
        for label, prefixes in (("arm", ARM), ("hand", HAND)):
            ids = [k for k, n in enumerate(names) if n.endswith("_" + side) and n.startswith(prefixes)]
            share[label + side] = (weights * np.isin(joints, ids)).sum(1)
    return v, share


def right_from_left(joint: dict) -> tuple[np.ndarray, np.ndarray, float]:
    """Mirror at the body's middle, then the rigid fit of the left hand joints on the right ones."""
    mirror = np.diag([-1.0, 1.0, 1.0])
    a = np.array([joint[n + "L"] for n in HAND]) @ mirror
    b = np.array([joint[n + "R"] for n in HAND])
    ca, cb = a.mean(0), b.mean(0)
    u, _, vt = np.linalg.svd((a - ca).T @ (b - cb))
    rotation = vt.T @ np.diag([1.0, 1.0, np.sign(np.linalg.det(vt.T @ u.T))]) @ u.T
    residual = float(np.linalg.norm((a - ca) @ rotation.T + cb - b, axis=1).max())
    return rotation @ mirror, cb - rotation @ ca, residual


def draw_in(points: np.ndarray, arm: "Arm") -> np.ndarray:
    """Hand points near the cut, moved in to the surface of the arm they stand out from."""
    elbow, wrist = arm.wrist_axis
    length = np.linalg.norm(wrist - elbow)
    past = ((points - elbow) @ unit(wrist - elbow) / length - HAND_FROM_T) * length
    weight = 1 - sm(0.0, RIM_TAPER_M, past)
    centre, tangent, e1, e2, ra, rb = arm.frame
    ring = np.argmin(np.linalg.norm(points[:, None] - centre[None], axis=2), axis=1)
    rel = points - centre[ring]
    along = (rel * tangent[ring]).sum(1, keepdims=True) * tangent[ring]
    flat = rel - along
    rho = np.hypot((flat * e1[ring]).sum(1) / ra[ring], (flat * e2[ring]).sum(1) / rb[ring])
    reach = np.linalg.norm(flat, axis=1)
    target = np.minimum(1.0, (1 + RIM_PROUD_M / np.maximum(reach, 1e-6)) / np.maximum(rho, 1e-6))
    return centre[ring] + along + flat * (1 + weight * (target - 1))[:, None]


def mirrored_hand(g: Glb, primitive: dict, faces: np.ndarray, names: list, linear: np.ndarray, offset: np.ndarray, arm: "Arm") -> dict:
    """The left hand faces of one primitive as a right hand: its own primitive, same material."""
    used = np.unique(faces)
    remap = np.full(g.d["accessors"][primitive["attributes"]["POSITION"]]["count"], -1, np.int64)
    remap[used] = np.arange(len(used))
    swap = np.array([names.index(n[:-1] + "R") if n.endswith("_L") else k for k, n in enumerate(names)])
    attributes = {}
    for name, accessor in primitive["attributes"].items():
        data = raw(g, accessor)[used]
        if name in ("POSITION", "NORMAL", "TANGENT") and g.d["accessors"][accessor]["componentType"] != 5126:
            raise ValueError(name + " is not stored as float")
        if name == "POSITION":
            data = draw_in(data.astype(float) @ linear.T + offset, arm)
        elif name == "NORMAL":
            data = data.astype(float) @ linear.T
        elif name == "TANGENT":
            data = np.concatenate([data[:, :3].astype(float) @ linear.T, -data[:, 3:]], 1)
        elif name.startswith("JOINTS_"):
            data = swap[data.astype(int)]
        attributes[name] = put(g, data, accessor, name == "POSITION")
    new = {"attributes": attributes, "indices": g.append(remap[faces][:, ::-1], "SCALAR", 5125, 34963),
           "material": primitive["material"], "mode": primitive.get("mode", 4)}
    if primitive.get("targets"):
        new["targets"] = [{name: put(g, np.zeros((len(used), TYPE_N[g.d["accessors"][accessor]["type"]])), accessor, name == "POSITION")
                           for name, accessor in target.items()} for target in primitive["targets"]]
    return new


def design(g: Glb) -> dict:
    """Arm path, wrist cross-section and skin tone, measured on LOD 0."""
    joint, names = rest_joints(g.d)
    primitive = next(p for p in body(g)["primitives"] if material_name(g, p) == SKIN_MATERIALS[0])
    v, share = skin_arrays(g, primitive, names)
    uv = g.read(primitive["attributes"]["TEXCOORD_0"]).astype(float)
    faces = raw(g, primitive["indices"]).reshape(-1, 3).astype(np.int64)
    texture = g.d["materials"][primitive["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    image = g.d["images"][g.d["textures"][texture]["source"]]
    atlas = np.asarray(Image.open(io.BytesIO(g.view_bytes(image["bufferView"]))).convert("RGB"), float)
    height, width = atlas.shape[:2]
    result = {}
    tones = []
    for side in "LR":
        elbow, wrist = joint["Forearm_" + side], joint["Hand_" + side]
        axis = unit(wrist - elbow)
        # The rig's own hand frame (extend_youth_rig.py): the thumb lies toward
        # the body's middle, so the wrist is wide across the body.
        across = np.array([1.0, 0.0, 0.0])
        hand = share["hand" + side] > 0.5
        tri = v[faces[hand[faces].all(1)]]
        middle = tri.mean(1)
        along = (middle - elbow) @ axis / np.linalg.norm(wrist - elbow)
        fist = (along > FIST_T[0]) & (along < FIST_T[1])
        area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)[fist]
        into_hand = unit((middle[fist] * area[:, None]).sum(0) / area.sum() - wrist)
        colour = atlas[np.clip((uv[hand, 1] % 1.0) * height, 0, height - 1).astype(int),
                       np.clip((uv[hand, 0] % 1.0) * width, 0, width - 1).astype(int)]
        tones.append(np.median(colour[skin_color(colour / 255.0)], axis=0))
        result[side] = {"shoulder": joint["Arm_" + side], "elbow": elbow, "wrist": wrist,
                        "into_hand": into_hand, "e1": unit(across - axis * (axis @ across)),
                        "semi": WRIST_SEMI_M}
    linear, _, _ = right_from_left(joint)
    result["R"]["into_hand"] = unit(linear @ result["L"]["into_hand"])
    for side in "LR":
        result[side]["tone"] = tones[0]
    return result


class Arm:
    """One swept arm surface: closed tube with caps, normals, UV and weights."""

    def __init__(self, spec: dict, side: str, around: int, along: int):
        shoulder, elbow, wrist = spec["shoulder"], spec["elbow"], spec["wrist"]
        upper, fore = unit(elbow - shoulder), unit(wrist - elbow)
        lu, lf = float(np.linalg.norm(elbow - shoulder)), float(np.linalg.norm(wrist - elbow))
        margin = 0.04
        knots = np.array([shoulder - upper * (CAP_M + margin), shoulder, elbow, wrist, wrist + spec["into_hand"] * (INTO_HAND_M + margin)])
        cum = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(knots, axis=0), axis=1))])
        dense_s = np.arange(0.0, cum[-1], 0.001)
        kernel = np.exp(-0.5 * (np.arange(-30, 31) / 10.0) ** 2)
        kernel /= kernel.sum()

        def smooth(values):
            return np.convolve(np.pad(values, 30, mode="edge"), kernel, "valid")

        path = np.stack([smooth(np.interp(dense_s, cum, knots[:, k])) for k in range(3)], 1)
        s_shoulder, s_elbow, s_wrist = cum[1], cum[2], cum[3]
        wa, wb = spec["semi"]
        stations = ([s_shoulder + lu * k for k, _ in UPPER] + [s_elbow + lf * k for k, _ in FORE]
                    + [s_elbow + lf * 0.8, s_wrist, s_wrist + 0.012, s_wrist + 0.024, s_wrist + INTO_HAND_M])
        # Past the wrist the arm widens into the heel of the hand and closes
        # the open rim of the original hand from inside.
        a = [r for _, r in UPPER] + [max(r, 1.08 * wa) for _, r in FORE] + [1.04 * wa, wa, 1.12 * wa, HAND_BASE_M[0], 0.92 * HAND_BASE_M[0]]
        b = [r for _, r in UPPER] + [max(r, 1.12 * wb) for _, r in FORE] + [1.12 * wb, wb, 1.12 * wb, HAND_BASE_M[1], 0.92 * HAND_BASE_M[1]]
        dense_a, dense_b = smooth(np.interp(dense_s, stations, a)), smooth(np.interp(dense_s, stations, b))
        self.s = np.linspace(s_shoulder - CAP_M * 0.93, s_wrist + INTO_HAND_M, along)
        s = self.s
        centre = np.stack([np.interp(s, dense_s, path[:, k]) for k in range(3)], 1)
        tangent = unit(np.stack([np.interp(s, dense_s, np.gradient(path[:, k], 0.001)) for k in range(3)], 1))
        e1 = unit(spec["e1"][None] - tangent * (tangent @ spec["e1"])[:, None])
        e2 = np.cross(tangent, e1)
        dome = np.sqrt(np.clip(1 - (np.clip(s_shoulder - s, 0, None) / CAP_M) ** 2, 0, 1))
        ra, rb = np.interp(s, dense_s, dense_a) * dome, np.interp(s, dense_s, dense_b) * dome
        phi = np.arange(around + 1) * (2 * np.pi / around)
        cos, sin = np.cos(phi)[None, :, None], np.sin(phi)[None, :, None]
        grid = centre[:, None] + ra[:, None, None] * cos * e1[:, None] + rb[:, None, None] * sin * e2[:, None]
        d_phi = (np.roll(grid[:, :-1], -1, 1) - np.roll(grid[:, :-1], 1, 1))
        d_phi = np.concatenate([d_phi, d_phi[:, :1]], 1)
        normal = unit(np.cross(d_phi, np.gradient(grid, axis=0)))
        normal *= np.sign(np.einsum("ijk,ijk->ij", normal, grid - centre[:, None]))[..., None]
        columns = around + 1
        self.points = np.concatenate([grid.reshape(-1, 3), [centre[0] - tangent[0] * (CAP_M * 0.07), centre[-1]]])
        self.normals = np.concatenate([normal.reshape(-1, 3), [-tangent[0], tangent[-1]]])
        v_of = (s - s[0]) / (s[-1] - s[0])
        self.uv = np.concatenate([np.stack(np.meshgrid(phi / (2 * np.pi), v_of), -1).reshape(-1, 2), [[0.5, 0.0], [0.5, 1.0]]])
        i, j = np.meshgrid(np.arange(along - 1), np.arange(around), indexing="ij")
        p00, p01, p10, p11 = i * columns + j, i * columns + j + 1, (i + 1) * columns + j, (i + 1) * columns + j + 1
        faces = np.concatenate([np.stack([p00, p01, p10], -1).reshape(-1, 3), np.stack([p01, p11, p10], -1).reshape(-1, 3)])
        first, last = len(grid.reshape(-1, 3)), len(grid.reshape(-1, 3)) + 1
        ring = np.arange(around)
        faces = np.concatenate([faces, np.stack([np.full(around, first), ring, ring + 1], 1),
                                np.stack([np.full(around, last), (along - 1) * columns + ring, (along - 1) * columns + ring + 1], 1)])
        tri = self.points[faces]
        facing = np.einsum("ij,ij->i", np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), self.normals[faces].sum(1))
        faces[facing < 0] = faces[facing < 0][:, ::-1]
        self.faces = faces
        # Weights, the convention of extend_youth_rig.py.
        ring_of = np.concatenate([np.repeat(np.arange(along), columns), [0, along - 1]])
        fu, ff = ((s - s_shoulder) / lu)[ring_of], ((s - s_elbow) / lf)[ring_of]
        to_fore = sm(-0.045, 0.045, (s - s_elbow)[ring_of])
        to_hand = sm(-0.035, 0.012, (s - s_wrist)[ring_of])
        arm, forearm, hand = 1 - to_fore, to_fore * (1 - to_hand), to_fore * to_hand
        clavicle = arm * 0.28 * (1 - sm(0.032, 0.095, np.linalg.norm(self.points - shoulder, axis=1)))
        arm = arm - clavicle
        upper_twist, fore_twist = arm * 0.58 * bell(0.06, 0.26, 0.7, 0.95, fu), forearm * 0.58 * bell(0.06, 0.26, 0.7, 0.95, ff)
        self.weights = {"Clavicle_" + side: clavicle, "Arm_" + side: arm - upper_twist, "UpperArmTwist_" + side: upper_twist,
                        "Forearm_" + side: forearm - fore_twist, "ForearmTwist_" + side: fore_twist, "Hand_" + side: hand}
        self.wrist_axis = (elbow, wrist)
        self.frame = (centre, tangent, e1, e2, ra, rb)


def texture(spec: dict, size: tuple) -> bytes:
    """Skin tone of the original hands with the atlas' own fine variation."""
    width, height = size
    u, v = np.meshgrid((np.arange(width) + 0.5) / width * 2 * np.pi, (np.arange(height) + 0.5) / height)
    points = np.stack([0.04 * np.cos(u), 0.5 * v, 0.04 * np.sin(u)], -1).reshape(-1, 3)
    shade = 1 + 0.035 * value_noise3(points, 0.030, 31) + 0.015 * value_noise3(points, 0.007, 32)
    return jpeg_bytes(np.clip(spec["tone"][None] * shade[:, None], 0, 255).round().reshape(height, width, 3))


def border_edges(points: np.ndarray, faces: np.ndarray) -> int:
    welded, _ = weld(points)
    edges = np.sort(np.concatenate([welded[faces][:, [0, 1]], welded[faces][:, [1, 2]], welded[faces][:, [2, 0]]]), 1)
    return int((np.unique(edges, axis=0, return_counts=True)[1] == 1).sum())


def on_border(faces: np.ndarray, keep: np.ndarray) -> np.ndarray:
    """Faces with an edge that no other kept face shares."""
    edges = np.sort(np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]), 1)
    kept = np.tile(keep, 3)
    _, inverse = np.unique(edges, axis=0, return_inverse=True)
    count = np.bincount(inverse.reshape(-1)[kept], minlength=int(inverse.max()) + 1)
    return ((count[inverse.reshape(-1)] == 1) & kept).reshape(3, -1).any(0)


def rebuild(raw_bytes: bytes, level: int, specs: dict) -> tuple[bytes, dict]:
    g = Glb(raw_bytes)
    mesh = body(g)
    if MARKER in mesh.get("extras", {}):
        raise ValueError("arm skin is already rebuilt")
    joint, names = rest_joints(g.d)
    report = {"level": level, "sides": {}}
    arms = {side: Arm(specs[side], side, *GRID[level]) for side in "LR"}
    linear, offset, residual = right_from_left(joint)
    report["right_hand"] = {"source": "mirrored left hand", "joint_fit_residual_m": round(residual, 5), "faces": 0, "old_faces_removed": 0}
    template = None
    hands = []
    for primitive in list(mesh["primitives"]):
        if material_name(g, primitive) not in SKIN_MATERIALS:
            continue
        template = template or dict(primitive)
        v, share = skin_arrays(g, primitive, names)
        faces = raw(g, primitive["indices"]).reshape(-1, 3).astype(np.int64)
        tri = v[faces]
        centroid = tri.mean(1)
        welded, _ = weld(v)
        delete = np.zeros(len(faces), bool)
        for side in "LR":
            elbow, wrist = arms[side].wrist_axis
            axis = unit(wrist - elbow)
            rel = centroid - elbow
            along = rel @ axis / np.linalg.norm(wrist - elbow)
            radial = np.linalg.norm(rel - np.outer(rel @ axis, axis), axis=1)
            arm_face = share["arm" + side][faces].mean(1) > 0.5
            limb = (share["arm" + side] + share["hand" + side])[faces].mean(1) > 0.5
            if side == "R":
                # Everything of the right arm and hand goes; the hand comes back mirrored.
                entry = report["sides"].setdefault(side, {"old_faces_removed": 0, "old_border_edges": 0})
                entry["old_faces_removed"] += int(arm_face.sum())
                if arm_face.any():
                    entry["old_border_edges"] += border_edges(v, faces[arm_face])
                report["right_hand"]["old_faces_removed"] += int((limb & ~arm_face).sum())
                delete |= limb | arm_face
                continue
            band = limb & (radial < 0.09) & ((along < HAND_FROM_T) | ((along < CUFF_T) & (radial > CUFF_RADIUS_M)))
            gone = arm_face | band
            flat = rel - np.outer(rel @ axis, axis)
            e1 = specs[side]["e1"]
            rho = np.hypot(flat @ e1 / HAND_BASE_M[0], flat @ np.cross(axis, e1) / HAND_BASE_M[1])
            # Rim faces that stand out beyond the heel of the hand, or lie
            # across the arm like a collar instead of along the hand.
            across = np.abs(unit(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])) @ axis) > COLLAR_COSINE
            loose = limb & (((along < CUFF_T) & (rho > RIM_FACTOR)) | ((along < COLLAR_T) & across))
            for _ in range(12):
                peel = loose & ~gone & ~delete & on_border(welded[faces], ~(gone | delete))
                if not peel.any():
                    break
                gone |= peel
            band = gone & ~arm_face
            entry = report["sides"].setdefault(side, {"old_faces_removed": 0, "old_border_edges": 0})
            entry["old_faces_removed"] += int((arm_face | band).sum())
            if (arm_face | band).any():
                entry["old_border_edges"] += border_edges(v, faces[arm_face | band])
            delete |= arm_face | band
            stays = limb & ~delete
            if stays.any():
                moved = np.unique(faces[stays])
                v[moved] = draw_in(v[moved], arms[side])
                primitive["attributes"]["POSITION"] = put(g, v, primitive["attributes"]["POSITION"], True)
                hands.append(mirrored_hand(g, primitive, faces[stays], names, linear, offset, arms["R"]))
                report["right_hand"]["faces"] += int(stays.sum())
        if delete.all():
            mesh["primitives"].remove(primitive)
        elif delete.any():
            keep_faces(g, primitive, ~delete)
    if template is None or not hands:
        raise ValueError("skin primitive or left hand missing")
    mesh["primitives"].extend(hands)
    image = g.append_view(texture(specs["L"], TEXTURE[level]))
    g.d["images"].append({"name": MATERIAL + "_base", "mimeType": "image/jpeg", "bufferView": image})
    source = dict(g.d["textures"][0])
    source["source"] = len(g.d["images"]) - 1
    g.d["textures"].append(source)
    g.d["materials"].append({"name": MATERIAL, "doubleSided": True, "pbrMetallicRoughness": {
        "baseColorTexture": {"index": len(g.d["textures"]) - 1}, "metallicFactor": 0.0, "roughnessFactor": SKIN_ROUGHNESS}})
    points = np.concatenate([arms[side].points for side in "LR"])
    offset = len(arms["L"].points)
    faces = np.concatenate([arms["L"].faces, arms["R"].faces + offset])
    table = np.zeros((len(points), len(names)))
    for side, start in (("L", 0), ("R", offset)):
        for name, values in arms[side].weights.items():
            table[start:start + len(values), names.index(name)] = values
    order = np.argsort(-table, axis=1)[:, :4]
    weights = np.take_along_axis(table, order, 1)
    weights /= weights.sum(1, keepdims=True)
    order[weights <= 0] = 0
    like = template["attributes"]
    weight_accessor = g.d["accessors"][like["WEIGHTS_0"]]
    if weight_accessor["componentType"] != 5126:
        weights = np.round(weights * np.iinfo(DTYPE[weight_accessor["componentType"]]).max)
    attributes = {"POSITION": put(g, points, like["POSITION"], True), "NORMAL": put(g, np.concatenate([arms[s].normals for s in "LR"]), like["NORMAL"]),
                  "TEXCOORD_0": g.append(np.concatenate([arms[s].uv for s in "LR"]), "VEC2", 5126, 34962),
                  "JOINTS_0": put(g, order, like["JOINTS_0"]), "WEIGHTS_0": put(g, weights, like["WEIGHTS_0"])}
    new = {"attributes": attributes, "indices": g.append(faces, "SCALAR", 5125, 34963), "material": len(g.d["materials"]) - 1,
           "mode": template.get("mode", 4)}
    if template.get("targets"):
        new["targets"] = [{name: put(g, np.zeros((len(points), TYPE_N[g.d["accessors"][accessor]["type"]])), accessor, name == "POSITION")
                           for name, accessor in target.items()} for target in template["targets"]]
    mesh["primitives"].append(new)
    for side, start in (("L", 0), ("R", offset)):
        arm = arms[side]
        report["sides"][side].update({"new_triangles": int(len(arm.faces)), "new_border_edges": border_edges(arm.points, arm.faces),
                                      "wrist_semi_axes_m": [round(float(x), 4) for x in specs[side]["semi"]]})
    mesh.setdefault("extras", {})[MARKER] = {"schema": 2, "tool": "tools/characters/rebuild_youth_civil_arms.py"}
    g.repack()
    out = g.encode()
    report["sha256"] = hashlib.sha256(out).hexdigest()
    return out, report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    specs = design(Glb((args.input / "hero_meshy_italia_0.glb").read_bytes()))
    lods = []
    for level in range(4):
        out, report = rebuild((args.input / f"hero_meshy_italia_{level}.glb").read_bytes(), level, specs)
        (args.output / f"hero_meshy_italia_{level}.glb").write_bytes(out)
        lods.append(report)
        print("YOUTH_CIVIL_ARMS", level, json.dumps(report["sides"]), flush=True)
    if args.report:
        args.report.write_text(json.dumps({"schema": 1, "tool": "tools/characters/rebuild_youth_civil_arms.py", "lods": lods},
                                          indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
