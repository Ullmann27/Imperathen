"""Fit the four planted hooves in the existing private Meshy clips using the original bones.

Write a derived GLB and a surface/speed profile. The raw clips and rig stay intact.
"""

import argparse
import hashlib
import json
import struct
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

from measure_roe_contacts import accessor, read_glb, sample_contacts

# Upper, lower and distal joints of the actual rig, in the same four-hoof order
# as the measured sole vertices. The extra rear joints are present in this rig.
CHAINS = [
    ("frontUpr.L", "frontLwr.L", "frontHorselink.L"),
    ("frontUpr.R", "frontLwr.R", "frontHorselink.R"),
    ("rearLeg.L_02", "rearLwr.L", "rearFoot.L"),
    ("rearLeg.R_02", "rearLwr.R", "rearLeg.R_04"),
]


def unit(vector):
    return vector / max(np.linalg.norm(vector), 1e-10)


def swing(start, end):
    a, b = unit(start), unit(end)
    axis = np.cross(a, b)
    return Rotation.from_rotvec(
        unit(axis) * np.arctan2(np.linalg.norm(axis), np.dot(a, b))
    ).as_matrix()


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def sampled_poses(doc, data, action, times):
    nodes = doc["nodes"]
    base = {
        k: np.array([n.get(k, default) for n in nodes], dtype=float)
        for k, default in (
            ("translation", [0, 0, 0]),
            ("rotation", [0, 0, 0, 1]),
            ("scale", [1, 1, 1]),
        )
    }
    pose = {k: np.repeat(v[None], len(times), axis=0) for k, v in base.items()}
    for channel in action["channels"]:
        s = action["samplers"][channel["sampler"]]
        t = accessor(doc, data, s["input"]).ravel()
        v = accessor(doc, data, s["output"])
        dest = channel["target"]
        kind, node = dest["path"], dest["node"]
        sample = np.clip(times, t[0], t[-1])
        if len(t) == 1:
            pose[kind][:, node] = v[0]
        elif kind == "rotation":
            pose[kind][:, node] = Slerp(t, Rotation.from_quat(v))(sample).as_quat()
        else:
            pose[kind][:, node] = np.column_stack(
                [np.interp(sample, t, column) for column in v.T]
            )
    return pose


def placements(sole, rate, dt, walk):
    count = len(sole)
    stance = round(count * (0.54 if walk else 0.23))
    relative = np.arange(stance)
    scores = []
    for h in range(4):
        options = []
        for start in range(count):
            selected = sole[(start + relative) % count, h].copy()
            selected[:, 2] += relative * dt * rate
            deviation = selected[:, [0, 2]].var(axis=0).sum()
            options.append(deviation + 0.15 * max(0, selected[:, 1].mean()) ** 2)
        scores.append(options)
    starts = np.argmin(scores, axis=1)
    if walk:
        # A walk needs a weight-bearing leg during handovers as well.
        for _ in range(3):
            for h in range(4):
                best = []
                for start in range(count):
                    trial = starts.copy()
                    trial[h] = start
                    mask = (np.arange(count)[:, None] - trial[None, :]) % count < stance
                    best.append(scores[h][start] + 0.05 * (~mask.any(axis=1)).sum())
                starts[h] = np.argmin(best)
    ages = (np.arange(count)[:, None] - starts) % count
    support = ages < stance
    roots = np.full(count, np.nan)
    for i in range(count):
        if support[i].any():
            roots[i] = -np.mean(sole[i, support[i], 1])
    good = np.nonzero(np.isfinite(roots))[0]
    roots = np.interp(np.arange(count), good, roots[good], period=count)
    # Smooth body height through stance changes; the leg solve owns the last
    # centimetres. The authored airborne arch is preserved between supports.
    for _ in range(2):
        roots = (np.roll(roots, 1) + 2 * roots + np.roll(roots, -1)) / 4
    desired = sole.copy()
    for h, start in enumerate(starts):
        idx = (start + relative) % count
        center = sole[idx, h].mean(axis=0)
        anchor_z = (sole[idx, h, 2] + relative * dt * rate).mean()
        for i in range(count):
            age = ages[i, h]
            if age < stance:
                goal = np.array([center[0], 0, anchor_z - age * dt * rate])
            else:
                swing_length = count - stance
                progress = (age - stance + 1) / (swing_length + 1)
                nearest_end = age - stance if progress <= 0.5 else age - count
                continuation_age = age if progress <= 0.5 else age - count
                release = smooth((abs(nearest_end) - 1) / max(2, 0.35 * swing_length))
                original = sole[i, h].copy()
                original[1] += roots[i]
                lift = 0.11 if walk else 0.17
                original[1] = max(original[1], lift * np.sin(np.pi * progress))
                goal = np.array([center[0], 0, anchor_z - continuation_age * dt * rate])
                goal += (original - goal) * release
                # Raise the actual sole before the forward swing. Delaying lift
                # with the horizontal release would drag a leg beyond its reach.
                goal[1] = max(goal[1], lift * np.sin(np.pi * progress))
            desired[i, h] = goal
    return roots, desired, support


def append_array(doc, binary, values, kind):
    data = np.asarray(values, dtype="<f4")
    binary.extend(b"\0" * (-len(binary) % 4))
    view = len(doc["bufferViews"])
    doc["bufferViews"].append(
        {"buffer": 0, "byteOffset": len(binary), "byteLength": data.nbytes}
    )
    binary.extend(data.tobytes())
    rec = {"bufferView": view, "componentType": 5126, "count": len(data), "type": kind}
    if kind == "SCALAR":
        rec.update(min=[float(data.min())], max=[float(data.max())])
    doc["accessors"].append(rec)
    return len(doc["accessors"]) - 1


def fit_clip(doc, binary, action, profile):
    duration = profile["duration"]
    times = np.linspace(0, duration, len(profile["soles"]))
    count = len(times) - 1
    rate = 1.18 if action["name"] == "Walk" else 2.45
    sole = np.array(profile["soles"])[:-1]
    dt = duration / count
    roots, goals, support = placements(sole, rate, dt, action["name"] == "Walk")
    roots -= 0.055  # Reserve leg extension for uneven ground during stance.
    pose = sampled_poses(doc, binary, action, times)
    nodes = doc["nodes"]
    names = {n.get("name"): i for i, n in enumerate(nodes)}
    parents = {c: p for p, n in enumerate(nodes) for c in n.get("children", [])}
    order = []

    def visit(i):
        order.append(i)
        for c in nodes[i].get("children", []):
            visit(c)

    for i in doc["scenes"][0]["nodes"]:
        visit(i)
    chains = [[names[name] for name in chain] for chain in CHAINS]
    for i in range(count):
        rot = Rotation.from_quat(pose["rotation"][i]).as_matrix()
        trans = pose["translation"][i]
        scale = pose["scale"][i]
        if np.max(abs(scale - 1)) > 1.0e-3:
            raise ValueError("Unexpected nonuniform limb scale on original roe rig")
        world = np.zeros_like(rot)
        pos = np.zeros_like(trans)

        def fk():
            for k in order:
                if k in parents:
                    p = parents[k]
                    world[k] = world[p] @ rot[k]
                    pos[k] = pos[p] + world[p] @ trans[k]
                else:
                    world[k] = rot[k]
                    pos[k] = trans[k]

        fk()
        body = names["root"]
        trans[body] += world[parents[body]].T @ np.array([0, roots[i], 0])
        fk()
        for h, (upper, lower, distal) in enumerate(chains):
            distal_r = world[distal].copy()
            goal = pos[distal] + goals[i, h] - sole[i, h] - [0, roots[i], 0]
            a, b, c = pos[[upper, lower, distal]].copy()
            l1, l2 = np.linalg.norm(b - a), np.linalg.norm(c - b)
            direction = unit(goal - a)
            distance = np.clip(
                np.linalg.norm(goal - a), abs(l1 - l2) + 1e-5, l1 + l2 - 1e-5
            )
            bend = unit(b - a - direction * np.dot(b - a, direction))
            first = (distance**2 + l1**2 - l2**2) / (2 * distance)
            knee = a + first * direction + bend * np.sqrt(max(0, l1**2 - first**2))
            rot[upper] = world[parents[upper]].T @ swing(b - a, knee - a) @ world[upper]
            fk()
            rot[lower] = (
                world[parents[lower]].T
                @ swing(pos[distal] - pos[lower], goal - pos[lower])
                @ world[lower]
            )
            fk()
            rot[distal] = world[parents[distal]].T @ distal_r
            fk()
        pose["rotation"][i] = Rotation.from_matrix(rot).as_quat()
    touched = {(names["root"], "translation")}
    touched.update((j, "rotation") for chain in chains for j in chain)
    time_id = append_array(doc, binary, times, "SCALAR")
    for chan in action["channels"]:
        t = chan["target"]
        k, j = t["path"], t["node"]
        if (j, k) not in touched:
            continue
        samples = pose[k][:, j].copy()
        samples[-1] = samples[0]
        if k == "rotation":
            for i in range(1, len(samples)):
                if samples[i - 1] @ samples[i] < 0:
                    samples[i] *= -1
        values = append_array(
            doc, binary, samples, "VEC4" if k == "rotation" else "VEC3"
        )
        chan["sampler"] = len(action["samplers"])
        action["samplers"].append(
            {"input": time_id, "output": values, "interpolation": "LINEAR"}
        )
    return rate, np.vstack((goals[:, :, 1], goals[None, 0, :, 1])).round(5).tolist()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("source", "output", "contacts"):
        parser.add_argument(key, type=Path)
    args = parser.parse_args()
    doc, original = read_glb(args.source)
    binary = bytearray(original)
    profiles = {
        "calibration": 1,
        "source_sha256": hashlib.sha256(args.source.read_bytes()).hexdigest(),
    }
    meshes = [n for n in doc["nodes"] if "mesh" in n and "skin" in n]
    if len(meshes) != 1:
        raise ValueError("Expected the original single skinned roe mesh")
    meshes[0]["name"] = "WesternRoeHoofCalibration1"
    for action in doc["animations"]:
        name = action["name"]
        profile = sample_contacts(doc, binary, action)
        if name in ("Walk", "Run"):
            rate, clearance = fit_clip(doc, binary, action, profile)
            profile = sample_contacts(doc, binary, action)
            profile["travel"] = [rate] * len(profile["travel"])
            profile["clearance"] = clearance
        profiles[name] = profile
    doc["buffers"] = [{"byteLength": len(binary)}]
    binary.extend(b"\0" * (-len(binary) % 4))
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    args.output.write_bytes(
        struct.pack(
            "<4sIIII", b"glTF", 2, 28 + len(js) + len(binary), len(js), 0x4E4F534A
        )
        + js
        + struct.pack("<II", len(binary), 0x004E4942)
        + binary
    )
    args.contacts.write_text(
        json.dumps(profiles, separators=(",", ":"), allow_nan=False) + "\n"
    )


if __name__ == "__main__":
    main()
