#!/usr/bin/env python3
"""Fit two CC0 in-place UAL1 gaits to an exact Valdora LOD0 rig for native comparison."""

import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from retarget_accad_youth import decode, read_access, swing
from scipy.spatial.transform import Rotation, Slerp

SOURCE_SHA256 = "69591853d817488edaa8fd9bf8fc1d821eaeaf789f8627b3cd23b41c4ed67997"
RM_SHA256 = "be684571ed655a1b892c2c07e6e2aeca053b606c442d34004adaf1d944090d01"
CLIPS = {"march": "Walk_Loop", "run": "Jog_Fwd_Loop"}
ARMS_AND_LEGS = {
    "Arm": ("upperarm", "lowerarm", "Forearm"),
    "Forearm": ("lowerarm", "hand", "Hand"),
    "Thigh": ("thigh", "calf", "Shin"),
    "Shin": ("calf", "foot", "Foot"),
}
TORSO = {"Pelvis": "pelvis", "Spine": "spine_03", "Head": "Head"}


class Rig:
    def __init__(self, path):
        self.data, self.binary = decode(path)
        self.names = [node.get("name", "") for node in self.data["nodes"]]
        self.ids = {name: i for i, name in enumerate(self.names)}
        self.joints = self.data["skins"][0]["joints"]
        self.parents = {}
        self.order = []

        def visit(i, parent):
            self.parents[i] = parent
            self.order.append(i)
            for child in self.data["nodes"][i].get("children", []):
                visit(child, i)

        for root in self.data["scenes"][self.data.get("scene", 0)]["nodes"]:
            visit(root, None)
        self.local_rest, self.rest = self.sample(np.array([0.0]))

    def sample(self, times, clip=None):
        keys = {}
        if clip is not None:
            for channel in clip["channels"]:
                sampler = clip["samplers"][channel["sampler"]]
                if sampler.get("interpolation", "LINEAR") != "LINEAR":
                    raise ValueError("Unexpected interpolation")
                node, path = channel["target"]["node"], channel["target"]["path"]
                t = read_access(self.data, self.binary, sampler["input"]).ravel()
                values = read_access(self.data, self.binary, sampler["output"])
                at = np.clip(times, t[0], t[-1])
                if path == "rotation" and len(t) > 1:
                    keys[node, path] = Slerp(t, Rotation.from_quat(values))(
                        at
                    ).as_quat()
                else:
                    keys[node, path] = np.column_stack(
                        [np.interp(at, t, v) for v in values.T]
                    )
        local, world = {}, {}
        for i in self.order:
            row = self.data["nodes"][i]
            if "matrix" in row:
                raise ValueError("Expected reviewed TRS node source")

            trs = {}
            for name, default in (
                ("rotation", [0, 0, 0, 1]),
                ("scale", [1, 1, 1]),
                ("translation", [0, 0, 0]),
            ):
                values = keys.get((i, name))
                if values is None:
                    values = np.tile(row.get(name, default), (len(times), 1))
                trs[name] = values
            matrix = np.repeat(np.eye(4)[None], len(times), axis=0)
            matrix[:, :3, :3] = (
                Rotation.from_quat(trs["rotation"]).as_matrix()
                * trs["scale"][:, None, :]
            )
            matrix[:, :3, 3] = trs["translation"]
            local[i] = matrix
            parent = self.parents[i]
            world[i] = world[parent] @ matrix if parent is not None else matrix.copy()
        return local, world

    def sole_points(self, world, side, names):
        """Deform real weighted shoe vertices, including toe-off, for all sampled frames."""
        skin = self.data["skins"][0]
        inverse = (
            read_access(self.data, self.binary, skin["inverseBindMatrices"])
            .reshape(-1, 4, 4)
            .transpose(0, 2, 1)
        )
        palette = np.stack([world[j] for j in self.joints], axis=1) @ inverse
        feet = [self.joints.index(self.ids[n]) for n in names if n in self.ids]
        pieces = []
        for obj in self.data["nodes"]:
            if "mesh" not in obj or obj.get("skin") != 0:
                continue
            for primitive in self.data["meshes"][obj["mesh"]]["primitives"]:
                attr = primitive["attributes"]
                joints = read_access(self.data, self.binary, attr["JOINTS_0"]).astype(
                    int
                )
                weights = read_access(self.data, self.binary, attr["WEIGHTS_0"])
                selected = np.flatnonzero(
                    (np.isin(joints, feet) * weights).sum(axis=1) > 0.6
                )
                if selected.size == 0:
                    continue
                pts = read_access(self.data, self.binary, attr["POSITION"])[selected]
                # Keep the lowest edges and samples across the length of the boot.
                if len(selected) > 512:
                    chosen = np.unique(
                        np.r_[
                            np.argsort(pts[:, 1])[:256],
                            np.linspace(0, len(pts) - 1, 256).astype(int),
                        ]
                    )
                    selected, pts = selected[chosen], pts[chosen]
                homogeneous = np.c_[pts, np.ones(len(pts))]
                deformed = np.einsum(
                    "fnkij,nj,nk->fni",
                    palette[:, joints[selected]],
                    homogeneous,
                    weights[selected],
                )
                pieces.append(deformed[:, :, :3])
        if not pieces:
            raise ValueError("No weighted sole vertices for " + side)
        return np.concatenate(pieces, axis=1)


def rotation(matrix):
    return Rotation.from_matrix(matrix[..., :3, :3]).as_matrix()


def sole_speeds(points, dt):
    """Travel required to hold skin vertices within 2.5 cm of the source floor."""
    result = np.full(len(points), np.nan)
    for i, current in enumerate(points):
        nxt = points[(i + 1) % len(points)]
        contact = (current[:, 1] < 0.025) & (nxt[:, 1] < 0.025)
        if contact.sum() >= 3:
            result[i] = np.median((current[contact, 2] - nxt[contact, 2]) / dt)
    return result


def stance_window(points, dt, travel_speed):
    velocities = sole_speeds(points, dt)
    loaded = (velocities >= 0.4 * travel_speed) & (velocities <= 1.6 * travel_speed)
    n = len(loaded)
    starts = np.flatnonzero(loaded & ~np.roll(loaded, 1))
    if not len(starts):
        raise ValueError("No distinguishable right-foot stance in the in-place take")
    windows = []
    for start in starts:
        length = 0
        while length < n and loaded[(start + length) % n]:
            length += 1
        windows.append((length, int(start)))
    return max(windows)


def fit_clip(donor, target, reference, action):
    source_name = CLIPS[action]
    source = next(a for a in donor.data["animations"] if a["name"] == source_name)
    duration = max(
        donor.data["accessors"][s["input"]]["max"][0] for s in source["samplers"]
    )
    count = round(duration * 60)
    times = np.arange(count) * duration / count
    _, captured = donor.sample(times, source)
    root = captured[donor.ids["root"]]
    if np.ptp(root[:, [0, 2], 3], axis=0).max() > 0.001:
        raise ValueError("Source carries root motion")
    legs = {
        s: donor.sole_points(captured, s, ["foot_" + s, "ball_" + s])
        for s in ["l", "r"]
    }
    # RM supplies a physical distance for validation and contains no pose keys in the output.
    rm_clip = next(a for a in reference.data["animations"] if a["name"] == source_name)
    _, root_positions = reference.sample(np.array([0.0, duration]), rm_clip)
    rm_root = root_positions[reference.ids["root"]]
    rm_distance = float(rm_root[-1, 2, 3] - rm_root[0, 2, 3])
    if rm_distance <= 0.0:
        raise ValueError("Reference root does not travel forwards")
    dt = duration / count
    length, start = stance_window(legs["r"], dt, rm_distance / duration)
    # Walking always has support. Jogging retains the source's airborne interval.
    lowest = np.minimum(*(p[:, :, 1].min(axis=1) for p in legs.values()))
    floor_height = (
        np.maximum(0.0, lowest - 0.015) if action == "run" else np.zeros(count)
    )
    mapping = {}
    for side in ["L", "R"]:
        for name, (joint, child, tip) in ARMS_AND_LEGS.items():
            mapping[name + "_" + side] = (
                joint + "_" + side.lower(),
                child + "_" + side.lower(),
                tip + "_" + side,
            )
    deltas = dict(TORSO)
    for side in ["L", "R"]:
        for target_name, source_name_letter in [
            ("Foot", "foot"),
            ("Toe", "ball"),
            ("Hand", "hand"),
        ]:
            if target_name + "_" + side in target.ids:
                deltas[target_name + "_" + side] = (
                    source_name_letter + "_" + side.lower()
                )
    leg_length = lambda rig, upper, lower: sum(
        np.linalg.norm(rig.local_rest[rig.ids[n]][0, :3, 3]) for n in (upper, lower)
    )
    ratio = leg_length(target, "Shin_R", "Foot_R") / leg_length(
        donor, "calf_r", "foot_r"
    )
    fitted, keys = {}, {}
    for i in target.order:
        name, parent = target.names[i], target.parents[i]
        loc = np.repeat(target.local_rest[i], count, axis=0)
        parent_world = (
            fitted[parent]
            if parent is not None
            else np.repeat(np.eye(4)[None], count, axis=0)
        )
        initial = parent_world @ loc
        if name in deltas:
            src = donor.ids[deltas[name]]
            change = rotation(captured[src]) @ rotation(donor.rest[src][0]).T
            orientation = change @ rotation(target.rest[i][0])
        elif name in mapping:
            proximal, distal, tip = mapping[name]
            directions = (
                captured[donor.ids[distal]][:, :3, 3]
                - captured[donor.ids[proximal]][:, :3, 3]
            )
            base = rotation(initial)
            axis = target.local_rest[target.ids[tip]][0, :3, 3]
            orientation = np.stack(
                [swing(r @ axis, d) @ r for r, d in zip(base, directions)]
            )
        else:
            fitted[i] = initial
            continue
        local_rotation = rotation(parent_world).transpose(0, 2, 1) @ orientation
        keys[name] = Rotation.from_matrix(local_rotation).as_quat()
        loc[:, :3, :3] = (
            local_rotation * np.linalg.norm(loc[:, :3, :3], axis=1)[:, None, :]
        )
        if name == "Pelvis":
            src_hips = captured[donor.ids["pelvis"]][:, :3, 3]
            offset = src_hips - src_hips.mean(axis=0)
            offset[:, 2] = 0.0
            loc[:, :3, 3] += offset * ratio
            hips = loc[:, :3, 3].copy()
        fitted[i] = parent_world @ loc
    soles = {
        s: target.sole_points(fitted, s, ["Foot_" + s, "Toe_" + s]) for s in ["L", "R"]
    }
    low = np.minimum(*(p[:, :, 1].min(axis=1) for p in soles.values()))
    height_correction = floor_height * ratio - low
    hips[:, 1] += height_correction
    for points in soles.values():
        points[:, :, 1] += height_correction[:, None]
    contact = []
    donor_contact = []
    for side, points in soles.items():
        # Phase is defined by the longest measured source support window.
        idx = (
            start
            + (0 if side == "R" else count // 2)
            + np.arange(int(0.15 * length), max(1, int(0.85 * length)))
        ) % count
        measured = sole_speeds(points, dt)[idx]
        contact.extend(measured[np.isfinite(measured)])
        original = sole_speeds(legs[side.lower()], dt)[idx]
        donor_contact.extend(original[np.isfinite(original)])
    if not contact or not donor_contact:
        raise ValueError("No measured loaded skin vertices")
    donor_stride = float(np.median(donor_contact) * duration)
    fitted_stride = float(np.median(contact) * duration)
    # The donor's feet have residual drift even at its authored RM speed.
    # Preserve its calibrated timeline, adapted by the measured actual target contact.
    stride = rm_distance * fitted_stride / donor_stride
    if not np.isfinite(stride) or stride <= 0:
        raise ValueError("Invalid calibrated target stride")

    def pack(a):
        rotated = np.roll(a, -start, axis=0)
        return np.round(np.vstack((rotated, rotated[:1])), 7).tolist()

    return {
        "source": source_name,
        "duration_s": duration,
        "stride_m": stride,
        "source_start_frame_60hz": start,
        "anatomical_scale": ratio,
        "support_velocity_samples": len(contact),
        "stance_fraction": length / count,
        "rm_reference_distance_m": rm_distance,
        "rm_anatomical_stride_m": rm_distance * ratio,
        "donor_sole_stride_m": donor_stride,
        "target_sole_stride_m": fitted_stride,
        "hips": pack(hips),
        "rotations": {name: pack(q) for name, q in keys.items()},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--target", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
    if digest(args.source) != SOURCE_SHA256:
        raise SystemExit("Require the original in-place Unreal-Godot/UAL1_Standard.glb")
    if args.target.name not in [
        "marcus_quality_0.glb",
        "hero_meshy_italia_civil_0.glb",
    ]:
        raise SystemExit("Expected the original Marcus or civilian youth LOD0")
    reference = args.source.with_name("UAL1_Standard_RM.glb")
    if digest(reference) != RM_SHA256:
        raise SystemExit(
            "Require the original stationary-reference sibling for root-travel calibration"
        )
    donor, target, root_reference = Rig(args.source), Rig(args.target), Rig(reference)
    data = {
        "source_sha256": SOURCE_SHA256,
        "rm_reference_sha256": RM_SHA256,
        "target_sha256": digest(args.target),
        "target": args.target.name,
        "license": "Universal Animation Library, Quaternius, CC0 1.0, https://quaternius.com/packs/universalanimationlibrary.html",
        "clips": {a: fit_clip(donor, target, root_reference, a) for a in CLIPS},
    }
    args.output.parent.mkdir(exist_ok=True, parents=True)
    args.output.write_text(json.dumps(data, separators=(",", ":")) + "\n")
    for action, clip in data["clips"].items():
        print(
            action,
            clip["source"],
            "stride_m",
            round(clip["stride_m"], 4),
            "frames",
            len(clip["hips"]),
        )


if __name__ == "__main__":
    main()
