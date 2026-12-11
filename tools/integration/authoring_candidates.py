#!/usr/bin/env python3
"""Build quarantined articy dialogue and Rokoko gait candidates, never live assets."""
import argparse
import copy
import json
import math
from pathlib import Path
import re
import sys

from authoring_review import decode, inventory, pointer, read, require, review_bvh, sha, require_articy_export_json


def dialogue_candidate(band_dir, raw, mapping):
    targets = inventory(band_dir)
    require(mapping.get("source_sha256") == sha(raw), "Wrong articy package bytes")
    require(mapping.get("save_order_sha256") == targets["save_order_sha256"], "Save order changed")
    require(mapping.get("target_files_sha256") == targets["files_sha256"], "Target bytes changed")
    source = decode(raw)
    require_articy_export_json(source)
    docs = {}
    for mission in targets["mission_order"]:
        filename = mission + ".json"
        data = read(band_dir / filename)
        require(sha(data) == targets["files_sha256"][filename], "Mission changed during review")
        docs[filename] = decode(data)
    original = copy.deepcopy(docs)
    seen_ids, seen_targets, changes = set(), set(), []
    source_speakers, target_speakers = {}, {}
    for binding in mapping["bindings"]:
        obj = pointer(source, binding["object_pointer"])
        source_id = binding["source_id"]
        require(isinstance(source_id, str) and 0 < len(source_id) <= 256, "Invalid source ID")
        require(pointer(obj, binding["id_pointer"]) == source_id, "Source ID mismatch")
        speaker = binding["source_speaker_id"]
        require(isinstance(speaker, str) and speaker.strip(), "Missing source speaker")
        require(pointer(obj, binding["speaker_pointer"]) == speaker, "Source speaker mismatch")
        target = binding["target"]
        require(source_id not in seen_ids and target not in seen_targets, "Duplicate binding")
        require(target in {entry["key"] for entry in targets["targets"]}, "Unknown target")
        mission, kind, step_id = target.split("/")
        filename = mission + ".json"
        doc = docs[filename]
        if kind == "slice":
            step = doc["slice"]["steps"][step_id]
        else:
            step = next(s for s in doc[{"step": "steps", "bridge": "bridges"}[kind]] if s["id"] == step_id)
        require(isinstance(step.get("npc"), str) and step["npc"].strip(), "Not an existing NPC dialogue")
        require(step["npc"] == binding["target_npc"], "Target NPC mismatch")
        require(source_speakers.setdefault(speaker, step["npc"]) == step["npc"] and
                target_speakers.setdefault(step["npc"], speaker) == speaker, "Conflicting speaker mapping")
        old = step.get("text")
        require(isinstance(old, str) and old.strip(), "No existing dialogue text")
        require(sha(old.encode()) == binding["old_text_sha256"], "Old dialogue changed")
        new = pointer(obj, binding["text_pointer"])
        require(isinstance(new, str) and new.strip() and len(new) <= 16000, "Invalid new dialogue text")
        require(not re.search(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]|[<>\[\]{}%]", new), "Markup/control/format tokens need explicit review")
        require(not re.search(r"[{}%]", old), "Existing formatted dialogue needs explicit review")
        require(new != old, "No dialogue change")
        step["text"] = new
        changes.append({"target": target, "npc": step["npc"], "source_id": source_id,
                        "old_text_sha256": sha(old.encode()), "new_text_sha256": sha(new.encode())})
        seen_ids.add(source_id)
        seen_targets.add(target)
    require(changes, "No explicit dialogue bindings")
    changed = {name: doc for name, doc in docs.items() if doc != original[name]}
    # Undo exactly the permitted fields and independently compare every other field.
    check = copy.deepcopy(docs)
    for item in changes:
        mission, kind, step_id = item["target"].split("/")
        name = mission + ".json"
        def locate(doc):
            return doc["slice"]["steps"][step_id] if kind == "slice" else next(
                s for s in doc[{"step": "steps", "bridge": "bridges"}[kind]] if s["id"] == step_id)
        locate(check[name])["text"] = locate(original[name])["text"]
    require(check == original, "Non-dialogue mission field changed")
    require(inventory(band_dir) == targets, "Source mission files changed during review")
    return {"schema": "imperathen.dialogue-candidate/v1", "source_sha256": sha(raw),
            "target_files_sha256": targets["files_sha256"], "save_order_sha256": targets["save_order_sha256"],
            "changes": changes, "candidate_mission_files": changed,
            "audio_review_required": True, "speaker_mapping_requires_review": True,
            "conditions_verified": False, "runtime_approved": False}


def validate_profile(profile):
    require(profile.get("schema") == 1 and set(profile["clips"]) == {"march", "run"}, "Unexpected runtime gait schema")
    fields = {"pelvis": 4, "spine": 4, "upper_L": 3, "lower_L": 3, "upper_R": 3, "lower_R": 3}
    for clip in profile["clips"].values():
        require(0 < clip["stance_fraction"] < 1 and 0 < clip["stride_per_leg"] <= 5, "Invalid baseline gait parameters")
        samples = clip["samples"]
        require(isinstance(samples, list) and 3 <= len(samples) <= 20000, "Invalid baseline sample count")
        for sample in samples:
            require(set(sample) == set(fields), "Invalid runtime sample fields")
            for key, size in fields.items():
                v = sample[key]
                require(isinstance(v, list) and len(v) == size and all(type(x) in (int, float) and math.isfinite(x) for x in v), "Invalid runtime vector")
                require(abs(sum(x*x for x in v)-1) <= 1e-4, "Non-unit runtime vector")
        require(samples[0] == samples[-1], "Baseline gait loop is not closed")


def gait_candidate(raw, baseline_raw, config):
    import numpy as np
    from scipy.spatial.transform import Rotation

    require(config.get("source_sha256") == sha(raw), "Wrong BVH bytes")
    require(config.get("baseline_sha256") == sha(baseline_raw), "Wrong baseline gait bytes")
    require(config.get("up_axis") == "Y", "Only explicit Y-up source is supported")
    scale = config["meters_per_unit"]
    info = review_bvh(raw, scale)
    baseline = decode(baseline_raw)
    action = config["clip"]
    validate_profile(baseline)
    require(action in baseline["clips"], "Unsupported gait")
    start, end = config["start_frame"], config["end_frame"]
    require(type(start) is int and type(end) is int and 0 <= start < end < info["frames"], "Invalid cycle frame bounds")
    seconds = (end - start) * info["frame_time_s"]
    require(0.35 <= seconds <= 3.0, "Cycle duration outside candidate bounds")
    bones = info["bones"]
    names = {b["name"]: i for i, b in enumerate(bones)}
    roles = ["hips", "neck"] + [side + "_" + joint for side in ("L", "R") for joint in ("hip", "knee", "ankle", "shoulder", "elbow", "hand")]
    mapping = config["bones"]
    require(set(mapping) == set(roles) and len(set(mapping.values())) == len(roles), "Missing or duplicate bone role")
    require(all(v in names for v in mapping.values()), "Mapped bone absent")
    ids = {role: names[name] for role, name in mapping.items()}
    require(ids["hips"] == 0, "Hips must be the translated BVH root")
    def descendant(child, parent):
        node = bones[ids[child]]["parent"]
        while node is not None:
            if node == ids[parent]:
                return True
            node = bones[node]["parent"]
        return False
    require(descendant("neck", "hips"), "Neck not under hips")
    for side in ("L", "R"):
        for chain in (("hips", side+"_hip", side+"_knee", side+"_ankle"),
                      ("hips", side+"_shoulder", side+"_elbow", side+"_hand")):
            require(all(descendant(b, a) for a, b in zip(chain, chain[1:])), "Wrong mapped limb hierarchy")
    motion = re.split(r"(?m)^\s*MOTION\s*$", raw.decode("utf-8-sig"))[1]
    lines = [line.strip() for line in motion.splitlines() if line.strip()]
    values = np.asarray([[float(x) for x in line.split()] for line in lines[2:]])[start:end+1]
    n = len(values)
    pos = np.zeros((n, len(bones), 3))
    rot = np.zeros((n, len(bones), 3, 3))
    column = 0
    for i, bone in enumerate(bones):
        local_p = np.repeat(np.asarray(bone["offset_m"])[None, :], n, axis=0)
        axes, angles = "", []
        seen_rotation = False
        for channel in bone["channels"]:
            axis = channel[0]
            if channel.endswith("position"):
                require(i == 0, "Animated non-root translation requires custom retargeting")
                require(not seen_rotation, "Mixed root channel ordering requires custom retargeting")
                local_p[:, "XYZ".index(axis)] += values[:, column] * scale
            else:
                seen_rotation = True
                axes += axis
                angles.append(values[:, column])
            column += 1
        local_r = Rotation.from_euler(axes, np.stack(angles, axis=-1).reshape(n, -1) if len(axes)>1 else angles[0], degrees=True).as_matrix() if axes else np.repeat(np.eye(3)[None, :, :], n, axis=0)
        parent = bone["parent"]
        if parent is None:
            pos[:, i], rot[:, i] = local_p, local_r
        else:
            pos[:, i] = pos[:, parent] + np.einsum("nij,nj->ni", rot[:, parent], local_p)
            rot[:, i] = rot[:, parent] @ local_r
    def unit(v):
        length = np.linalg.norm(v, axis=-1, keepdims=True)
        require(np.all(np.isfinite(length)) and np.all(length > 1e-8), "Degenerate direction")
        return v / length
    hips = pos[:, ids["hips"]]
    travel = (hips[-1] - hips[0]).copy()
    travel[1] = 0
    leg = float(np.mean([np.linalg.norm(pos[0, ids[s+"_knee"]]-pos[0, ids[s+"_hip"]]) + np.linalg.norm(pos[0, ids[s+"_ankle"]]-pos[0, ids[s+"_knee"]]) for s in ("L", "R")]))
    distance = float(np.linalg.norm(travel))
    require(0.2 <= leg <= 2 and 0.3 <= distance / leg <= 5, "Implausible travel/leg ratio or unit scale")
    up = np.array([0., 1., 0.])
    forward = unit(travel)
    left = unit(np.cross(up, forward))
    canonical = np.stack((left, up, forward))
    pos = pos @ canonical.T
    root = pos[:, ids["hips"]]
    require(float(np.max(np.abs(root[:, 0]-root[0, 0]))) <= 0.2*leg, "Non-straight gait cycle")
    require(np.all(pos[:, ids["L_hip"], 0] > pos[:, ids["R_hip"], 0]), "Mirrored or backward gait")
    phase = pos[:, ids["R_ankle"], 2] - pos[:, ids["L_ankle"], 2]
    require(phase[0] > 0.05*leg and phase[-1] > 0.05*leg and np.min(phase) < -0.05*leg, "Cycle not aligned to right-foot-forward phase")
    require(abs(phase[-1]-phase[0]) <= 0.15*leg, "Leg phase does not close")
    ticks = np.linspace(0, n-1, round(seconds*60)+1)
    low = np.floor(ticks).astype(int)
    high = np.minimum(low+1, n-1)
    w = (ticks-low)[:, None, None]
    pos = pos[low]*(1-w) + pos[high]*w
    def delta(a, b):
        return pos[:, ids[a]] - pos[:, ids[b]]
    def frame(across, vertical):
        a = unit(across)
        b = unit(vertical - a*np.sum(vertical*a, axis=-1, keepdims=True))
        return np.stack((a, b, unit(np.cross(a, b))), axis=-1)
    rotations = {"pelvis": frame(delta("L_hip", "R_hip"), np.broadcast_to(up, (len(pos), 3))),
                 "spine": frame(delta("L_shoulder", "R_shoulder"), delta("neck", "hips"))}
    directions = {kind+"_"+s: unit(delta(s+"_"+a, s+"_"+b)) for s in ("L", "R") for kind, a, b in (("upper", "elbow", "shoulder"), ("lower", "hand", "elbow"))}
    residual = {}
    for key, mats in rotations.items():
        correction = Rotation.from_matrix(mats[-1].T @ mats[0]).as_rotvec()
        residual[key] = float(np.rad2deg(np.linalg.norm(correction)))
        require(residual[key] <= 12, "Rotation cycle closure exceeds candidate limit")
        q = Rotation.from_matrix(mats @ Rotation.from_rotvec(np.linspace(0, 1, len(pos))[:, None]*correction).as_matrix()).as_quat()
        for i in range(1, len(q)):
            if np.dot(q[i-1], q[i]) < 0:
                q[i] *= -1
        require(np.dot(q[0], q[-1]) > 0.99, "Quaternion loop sign mismatch")
        q[-1] = q[0]
        rotations[key] = q
    for key, v in directions.items():
        residual[key] = float(np.rad2deg(np.arccos(np.clip(v[0]@v[-1], -1, 1))))
        require(residual[key] <= 12, "Arm cycle closure exceeds candidate limit")
        v = unit(v - np.linspace(0, 1, len(pos))[:, None]*(v[-1]-v[0]))
        v[-1] = v[0]
        directions[key] = v
    samples = [{key: np.round(val[i], 7).tolist() for key, val in (rotations | directions).items()} for i in range(len(pos))]
    require(all(np.isfinite(v).all() for sample in samples for v in sample.values()), "Nonfinite output")
    baseline["clips"][action] = {"source": "explicit-BVH-candidate", "source_sha256": sha(raw),
        "source_frames": [start, end], "seconds": seconds, "stride_per_leg": distance/leg,
        "stance_fraction": baseline["clips"][action]["stance_fraction"], "samples": samples}
    baseline["source_credit"] = "Mixed baseline and unverified external BVH candidate; retain original baseline provenance in review."
    baseline.pop("source_archive_sha256", None)
    baseline.pop("source_url", None)
    validate_profile(baseline)
    return {"schema": "imperathen.gait-candidate/v1", "source_sha256": sha(raw), "baseline_sha256": sha(baseline_raw),
            "source_bones": mapping, "source_loop_residual_deg": residual,
            "baseline_provenance": {k: v for k, v in decode(baseline_raw).items() if k != "clips"},
            "candidate_profile": baseline, "foot_contacts_verified": False,
            "target_rig_verified": False, "provider_provenance_verified": False, "runtime_approved": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="mode", required=True)
    for mode in ("dialogue", "gait"):
        p = sub.add_parser(mode)
        p.add_argument("--source", type=Path, required=True)
        p.add_argument("--config", type=Path, required=True)
        p.add_argument("--output", type=Path, required=True)
        p.add_argument("--band-dir" if mode == "dialogue" else "--baseline", type=Path, required=True)
    args = parser.parse_args()
    try:
        raw, config = read(args.source), decode(read(args.config))
        output = args.output.resolve()
        require("prototype" not in output.parts, "Candidate output must stay outside live prototype")
        if args.mode == "dialogue":
            require(not output.is_relative_to(args.band_dir.resolve()), "No output in source mission directory")
            result = dialogue_candidate(args.band_dir, raw, config)
        else:
            require(output != args.baseline.resolve(), "No baseline overwrite")
            result = gait_candidate(raw, read(args.baseline), config)
        # Serialization before exclusive create prevents partial invalid JSON output.
        serialized = json.dumps(result, ensure_ascii=False, allow_nan=False, indent=2) + "\n"
        with output.open("x", encoding="utf-8") as stream:
            stream.write(serialized)
    except (ValueError, KeyError, TypeError, IndexError, OSError, StopIteration, AttributeError) as error:
        print(f"CANDIDATE_BLOCKED: {error}", file=sys.stderr)
        return 2
    print("CANDIDATE_READY: review only; runtime not approved")
    return 0


if __name__ == "__main__":
    sys.exit(main())
