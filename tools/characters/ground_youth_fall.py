"""Ground the final original-youth derivative, without modifying original source bytes."""
from __future__ import annotations

import hashlib
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

from ground_death_clip import Glb, Rig, KEY_HZ, MARKER, ground, key_count, measure


LEG_MARKER = "imperathen_youth_supported_fall"


def couple_fall_support(glb: Glb) -> dict:
    """Let both knees yield together while the youth is falling backwards.

    The original generic fall flexes the right knee and hip while keeping
    the left leg rigid. Both soles stay in contact, so their opposing
    horizontal movement cannot be corrected by a single pelvis offset.
    Use the quaternion midpoint of the two mirrored limb tracks, preserving
    their shared collapse and the original fall timing. Only four rotation
    samplers in ``death`` are replaced; neither bone lengths nor skin change.

    This is specific to the original youth's verified mirrored joint frames.
    Other skeletons must not silently receive the same local-axis reflection.
    """
    rig = Rig(glb)
    clip = rig.animation("death")
    animation = clip["animation"]
    if MARKER in animation.get("extras", {}) or LEG_MARKER in animation.get("extras", {}):
        raise ValueError("Expected an ungrounded final youth derivative")
    names = {node.get("name"): index for index, node in enumerate(rig.nodes)}
    body = next((node for node in rig.nodes if node.get("name") == "MeshyYouthBody"), None)
    if body is None or len(glb.document["skins"][body["skin"]]["joints"]) != 35:
        raise ValueError("Supported fall requires the original 35-joint youth")
    mirror = np.array([1.0, -1.0, -1.0, 1.0])
    count = key_count(clip["duration"])
    times = np.linspace(0.0, clip["duration"], count + 1)
    corrected = {}
    original_samplers = {}
    for bone, parent_bone in (("Thigh", "Pelvis"), ("Shin", "Thigh")):
        ids = {side: names[bone + "_" + side] for side in "LR"}
        for side, node in ids.items():
            parent_name = parent_bone if parent_bone == "Pelvis" else parent_bone + "_" + side
            if rig.parent.get(node) != names[parent_name]:
                raise ValueError("Unexpected original youth leg hierarchy")
        rest_left = rig.rest[ids["L"]][1]
        rest_right = rig.rest[ids["R"]][1] * mirror
        if abs(float(np.dot(rest_left, rest_right))) < 1.0 - 1e-5:
            raise ValueError("Original youth leg frames are not mirrored")
        tracks = {side: clip["tracks"].get((node, "rotation")) for side, node in ids.items()}
        if any(track is None for track in tracks.values()):
            raise ValueError("Original youth fall is missing a leg rotation track")
        left = []
        for time in times:
            q_left = rig.sample(tracks["L"], float(time), "rotation")
            q_right = rig.sample(tracks["R"], float(time), "rotation") * mirror
            midpoint = Rig.sample((np.array([0.0, 1.0]), np.array([q_left, q_right]), "LINEAR"),
                                  0.5, "rotation")
            if left and float(np.dot(left[-1], midpoint)) < 0.0:
                midpoint = -midpoint
            left.append(midpoint)
        corrected[ids["L"]] = np.array(left)
        corrected[ids["R"]] = np.array(left) * mirror
    input_accessor = glb.append_accessor(times[:, None], "SCALAR")
    for node, values in corrected.items():
        channel = next(channel for channel in animation["channels"]
                       if channel["target"] == {"node": node, "path": "rotation"})
        name = rig.nodes[node]["name"] + "/rotation"
        original_samplers[name] = channel["sampler"]
        channel["sampler"] = len(animation["samplers"])
        animation["samplers"].append({"input": input_accessor,
                                      "output": glb.append_accessor(values, "VEC4"),
                                      "interpolation": "LINEAR"})
    report = {"method": "mirrored quaternion midpoint of bilateral hip and knee collapse",
              "key_hz": KEY_HZ, "keys": count + 1, "duration_s": clip["duration"],
              "replaced_sampler_indices": original_samplers,
              "original_geometry_and_weights_preserved": True}
    animation.setdefault("extras", {})[LEG_MARKER] = report
    return report


def ground_final_youth(path: Path) -> dict:
    """Apply the existing skin-aware solver after every deformation/weight pass.

    A candidate must not increase penetration or contact slip. Remaining
    residual slip is measured and remains subject to the existing release gate.
    Only death pelvis translation, paired hip/knee rotations and appended
    bytes may change. The existing 15 mm sole-slip release limit is enforced.
    """
    sha256_before = hashlib.sha256(path.read_bytes()).hexdigest()
    original = Glb(path)
    rig = Rig(original)
    clip = rig.animation("death")
    before = measure(rig, clip)
    with TemporaryDirectory(prefix="imperathen-youth-fall-") as directory:
        supported = Path(directory) / ("supported-" + path.name)
        candidate = Path(directory) / path.name
        leg_report = couple_fall_support(original)
        original.write(supported)
        report = ground(supported, candidate)
        if report.get("skipped"):
            raise ValueError(f"{path}: expected an ungrounded final derivative")
        final = Glb(candidate)
        after_rig = Rig(final)
        after = measure(after_rig, after_rig.animation("death"))
        for key in ("max_sole_penetration_m", "max_hull_penetration_m",
                    "max_sole_slip_m", "max_contact_slip_m"):
            if after[key] > before[key] + 0.0001:
                raise ValueError(f"{path}: {key} regressed {before[key]} -> {after[key]}")
        if after["max_sole_penetration_m"] > .01 or after["max_hull_penetration_m"] > .01:
            raise ValueError(f"{path}: grounded fall still penetrates the reference plane")
        if after["max_sole_slip_m"] > .015:
            raise ValueError(f"{path}: grounded fall still exceeds the 15 mm sole-slip release limit")
        if final.binary[:len(original.original_binary)] != original.original_binary:
            raise ValueError(f"{path}: original derivative binary prefix changed")
        for key in ("meshes", "skins", "nodes", "materials", "textures", "images"):
            if original.document.get(key) != final.document.get(key):
                raise ValueError(f"{path}: {key} changed during death grounding")
        original_animations = [item for item in original.document["animations"] if item.get("name") != "death"]
        final_animations = [item for item in final.document["animations"] if item.get("name") != "death"]
        if original_animations != final_animations:
            raise ValueError(f"{path}: non-death animation changed")
        payload = candidate.read_bytes()
        path.write_bytes(payload)
    report.update({"before": before, "after": after,
                   "path": str(path),
                   "sha256_before": sha256_before,
                   "leg_contact_correction": leg_report,
                   "sha256_after": hashlib.sha256(payload).hexdigest(),
                   "floor_limit_m": .01,
                   "slip_release_limit_m": .015,
                   "slip_within_release_limit": after["max_sole_slip_m"] <= .015,
                   "original_derivative_prefix_preserved": True,
                   "other_animations_preserved": True})
    print("YOUTH_FALL_GROUNDED", path.name, before, after, flush=True)
    return report
