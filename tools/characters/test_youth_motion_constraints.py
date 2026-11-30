#!/usr/bin/env python3
"""Check the fall correction on real ungrounded final youth derivatives.

Sources are never overwritten. The caller supplies already retargeted GLBs
produced with --defer-death-grounding; original private assets stay outside git.
The same geometry is sampled before and after, with an additional 120 Hz
readback to detect interpolation failures between the release gate samples.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path
import shutil

import numpy as np

import ground_death_clip as surface
from ground_youth_fall import ground_final_youth


def check(source: Path, output: Path) -> dict:
    source_digest = hashlib.sha256(source.read_bytes()).hexdigest()
    before_glb = surface.Glb(source)
    before_document = copy.deepcopy(before_glb.document)
    before_rig = surface.Rig(before_glb)
    before_clip = before_rig.animation("death")
    output.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, output)
    production = ground_final_youth(output)
    after_glb = surface.Glb(output)
    after_rig = surface.Rig(after_glb)
    after_clip = after_rig.animation("death")
    checks = {}
    checks["source_file_unchanged"] = hashlib.sha256(source.read_bytes()).hexdigest() == source_digest
    checks["original_binary_prefix_unchanged"] = (
        after_glb.binary[:len(before_glb.binary)] == before_glb.binary)
    for name in ("meshes", "skins", "nodes", "materials", "textures", "images"):
        checks[name + "_unchanged"] = before_document.get(name) == after_glb.document.get(name)
    before_other = [a for a in before_document["animations"] if a.get("name") != "death"]
    after_other = [a for a in after_glb.document["animations"] if a.get("name") != "death"]
    checks["other_animations_unchanged"] = before_other == after_other
    checks["fall_duration_unchanged"] = before_clip["duration"] == after_clip["duration"]
    checks["track_inventory_unchanged"] = before_clip["tracks"].keys() == after_clip["tracks"].keys()
    allowed = {("Pelvis", "translation"), ("Thigh_L", "rotation"), ("Thigh_R", "rotation"),
               ("Shin_L", "rotation"), ("Shin_R", "rotation")}
    for (node, kind), track in before_clip["tracks"].items():
        label = before_rig.nodes[node]["name"]
        actual = after_clip["tracks"][(node, kind)]
        if (label, kind) not in allowed:
            checks["fall_track_unchanged:" + label + "/" + kind] = (
                track[2] == actual[2] and np.array_equal(track[0], actual[0])
                and np.array_equal(track[1], actual[1]))
        checks["finite_track:" + label + "/" + kind] = bool(np.isfinite(actual[1]).all())
    measurements = {}
    original_hz = surface.SAMPLE_HZ
    try:
        for hz in (60, 120):
            surface.SAMPLE_HZ = hz
            measured = surface.measure(after_rig, after_clip)
            measurements[str(hz)] = measured
            checks[f"sole_slip_{hz}hz"] = measured["max_sole_slip_m"] <= .015
            checks[f"sole_floor_{hz}hz"] = measured["max_sole_penetration_m"] <= .01
            checks[f"hull_floor_{hz}hz"] = measured["max_hull_penetration_m"] <= .01
    finally:
        surface.SAMPLE_HZ = original_hz
    return {"source": str(source), "source_sha256": source_digest,
            "output": str(output), "sha256": hashlib.sha256(output.read_bytes()).hexdigest(),
            "production": production, "measurements": measurements,
            "checks": checks, "passed": all(checks.values())}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("source", nargs="+", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--report", required=True, type=Path)
    args = parser.parse_args()
    if len({path.name for path in args.source}) != len(args.source):
        parser.error("Each input needs a distinct basename")
    for source in args.source:
        if source.resolve() == (args.output / source.name).resolve():
            parser.error("Output must be separate from source")
    records = []
    for source in args.source:
        result = check(source, args.output / source.name)
        records.append(result)
        print("YOUTH_MOTION_CONSTRAINT", source.name, result["passed"],
              json.dumps(result["measurements"]), flush=True)
    passed = all(record["passed"] for record in records)
    report = {"passed": passed, "checks": sum(len(record["checks"]) for record in records),
              "floor_limit_m": .01, "sole_slip_limit_m": .015, "lods": records,
              "engine_import_performed": False, "device_acceptance": False}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
