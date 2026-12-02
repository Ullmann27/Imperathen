#!/usr/bin/env python3
"""Sole-contact gate for the civil player youth and Marcus in Valdora.

Runs prototype/tests/valdora_gait_comparison.gd on the reference route and
again with the stop shifted through the stride, so one lucky brake phase
cannot hide a sliding, hovering or sinking sole. Headless Linux only: this is
no device, emulator or visual acceptance.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ACTORS = ("boy", "marcus")
KEYS = ("below_floor_025m_samples", "max_penetration_m", "max_floor_gap_m", "sole_drift_max_m")


def run(godot: str, shift: int, out: Path) -> dict:
    report = out / f"shift-{shift}.json"
    log = out / f"shift-{shift}.log"
    report.unlink(missing_ok=True)
    env = dict(os.environ, IMPERATHEN_ISOLATED_TEST="1", IMPERATHEN_REQUIRE_ORIGINAL_YOUTH="1", IMPERATHEN_REQUIRE_MARCUS="1")
    command = [godot, "--headless", "--path", str(ROOT / "prototype"), "--fixed-fps", "60", "-s",
               "res://tests/valdora_gait_comparison.gd", "--", "--variant=A", "--view=boy",
               f"--brake-shift={shift}", f"--output={report}"]
    with log.open("w") as handle:
        code = subprocess.run(command, stdout=handle, stderr=subprocess.STDOUT, env=env, timeout=900).returncode
    text = log.read_text(errors="replace")
    row = {"shift_ticks": shift, "exit": code, "script_errors": text.count("SCRIPT ERROR"), "failures": None, "segments": {}}
    if not report.exists():
        return row
    data = json.loads(report.read_text())
    row["failures"] = list(data.get("failures", []))
    row["source"] = {actor: data.get("source", {}).get(actor, {}).get("sha256") for actor in ACTORS}
    for terrain, run_ in data.get("passes", {}).items():
        for segment, entry in run_.get("segments", {}).items():
            row["segments"][f"{terrain}/{segment}"] = {actor: {key: entry[actor][key] for key in KEYS} for actor in ACTORS}
    return row


def blocking(row: dict, actors: tuple[str, ...]) -> list[str]:
    if row["failures"] is None:
        return [f"shift {row['shift_ticks']}: no report written (exit {row['exit']})"]
    found = [f"shift {row['shift_ticks']}: {row['script_errors']} script errors"] if row["script_errors"] else []
    for failure in row["failures"]:
        named = [actor for actor in ACTORS if f"/{actor}" in failure or failure.rstrip().endswith(actor)]
        if not named or any(actor in actors for actor in named):
            found.append(f"shift {row['shift_ticks']}: {failure}")
    return found


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot")
    parser.add_argument("--out", required=True)
    parser.add_argument("--shifts", nargs="+", type=int, default=[0, 3, 6, 9, 12, 15, 18])
    parser.add_argument("--strict-actors", nargs="+", choices=ACTORS, default=list(ACTORS))
    parser.add_argument("--reuse", action="store_true", help="evaluate the runs already recorded in --out")
    args = parser.parse_args()
    out = Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    summary_path = out / "summary.json"
    if args.reuse:
        rows = json.loads(summary_path.read_text())["runs"]
    else:
        if not args.godot:
            parser.error("--godot is required unless --reuse is given")
        rows = [run(args.godot, shift, out) for shift in args.shifts]
        commit = subprocess.run(["git", "rev-parse", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
        summary_path.write_text(json.dumps({"schema": "imperathen.valdora-gait-contact/v1", "commit": commit,
            "presentation": "headless Linux, 60 Hz", "android_device_test": False, "graphical": False, "runs": rows}, indent=1) + "\n")
    strict = tuple(args.strict_actors)
    problems = [line for row in rows for line in blocking(row, strict)]
    for row in rows:
        brake = {name: stats for name, stats in row["segments"].items() if name.endswith("/brake")}
        cells = [f"{name} {actor}: drift {stats[actor]['sole_drift_max_m'] * 100:.1f} cm, hover {stats[actor]['max_floor_gap_m'] * 100:.1f} cm, deep {stats[actor]['below_floor_025m_samples']}"
                 for name, stats in sorted(brake.items()) for actor in strict]
        print(f"shift {row['shift_ticks']:2d} | " + " | ".join(cells))
    label = "+".join(strict)
    if problems:
        print(f"VALDORA_GAIT_CONTACT_FAIL actors={label} problems={len(problems)}")
        for line in problems:
            print("  " + line)
        return 1
    print(f"VALDORA_GAIT_CONTACT_PASS actors={label} runs={len(rows)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
