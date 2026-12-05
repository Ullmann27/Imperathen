#!/usr/bin/env python3
"""Valdora world acceptance gate: cast, solids and houses, grasp, combat contact.

Runs the targeted Godot checks of the first Valdora mission, each in its own
empty profile (earlier tests leave saves that change later ones), and fails
closed. Headless measurement only: no device, emulator or visual acceptance.

  cast    every Valdora resident has an approved model that is really loaded;
          a hidden uncast adult is a missing role, a forbidden fallback a
          guard failure
  solids  the real player controller walks and runs at every solid wall,
          piece of furniture and the well, and enters and leaves the family
          home through its door
  grasp   at the well the original youth's fingers are open on the way to
          each handle, close on it before it moves, stay closed while it
          moves and open before the hand leaves; the handle lies in the crook
          of the closed hand (a pre-check on modelled bars); the skin of
          hands, arms, trunk, head and legs never lies deeper than 2 mm
          inside the real triangles of crank, bail, bucket, jug, axle, posts
          or stone ring; bucket, bail and rope never pass through his trunk,
          head or legs, nor the bucket through jug, axle or post; his head is
          turned to what his hands work on
  combat  rendered strikes are measured on both fighters; a missing rig is a
          failure, not an empty pass
  arena   Marcus' isolated arena visit plays without campaign writes
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ERRORS = re.compile(r"SCRIPT ERROR|Parse Error|Failed to load script")
VALDORA_GROUPS = ("village_story", "village_frontier")
CHECKS = {
    "cast": ("adult_cast_inventory_test", ["--report={out}/adult-cast-inventory.json"], "ADULT_CAST_INVENTORY"),
    "solids": ("valdora_solid_world_test", ["--output={out}/solid-world.json"], "VALDORA_SOLID_WORLD_PASS"),
    "grasp": ("i01_well_grip_test", ["--output={out}/well-grip.json"], "I01_WELL_GRIP_PASS"),
    "combat": ("melee_visual_contact_test", [], "MELEE_VISUAL_CONTACT_PASS"),
    "arena": ("marcus_arena_play_test", [], "MARCUS_ARENA_NATIVE"),
}
TIMEOUT_S = {"solids": 2400}


def run(godot: str, name: str, out: Path) -> dict:
    test, arguments, marker = CHECKS[name]
    profile = out / "profiles" / name
    shutil.rmtree(profile, ignore_errors=True)
    profile.mkdir(parents=True)
    environment = dict(os.environ, IMPERATHEN_ISOLATED_TEST="1", IMPERATHEN_REQUIRE_ORIGINAL_YOUTH="1",
                       IMPERATHEN_REQUIRE_MARCUS="1", XDG_DATA_HOME=str(profile / "data"),
                       XDG_CONFIG_HOME=str(profile / "config"), XDG_CACHE_HOME=str(profile / "cache"))
    command = [godot, "--headless", "--path", str(ROOT / "prototype"), "--fixed-fps", "60", "-s", f"res://tests/{test}.gd"]
    if arguments:
        command += ["--"] + [argument.format(out=out) for argument in arguments]
    log = out / f"{name}.log"
    try:
        result = subprocess.run(command, env=environment, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, errors="replace", timeout=TIMEOUT_S.get(name, 900))
        text, code = result.stdout, result.returncode
    except subprocess.TimeoutExpired as expired:
        text, code = (expired.stdout or b"").decode("utf-8", "replace") if isinstance(expired.stdout, bytes) else (expired.stdout or ""), 124
    log.write_text(text)
    shutil.rmtree(profile, ignore_errors=True)
    problems = []
    script_errors = len(ERRORS.findall(text))
    if script_errors:
        problems.append(f"{script_errors} script errors in the log")
    if marker not in text:
        problems.append(f"marker {marker} is missing")
    row = {"check": name, "test": test, "exit_code": code, "script_errors": script_errors, "log": log.name}
    if name == "cast":
        problems += cast(out / "adult-cast-inventory.json", row)
    else:
        if code != 0:
            problems.append(f"exit code {code}")
        problems += [line.strip() for line in text.splitlines() if line.startswith("FAIL: ")][:40]
    row["problems"] = list(dict.fromkeys(problems))
    row["passed"] = not row["problems"]
    return row


def cast(path: Path, row: dict) -> list[str]:
    """Valdora scope of the whole-game inventory: both village groups."""
    if not path.is_file():
        return ["the cast inventory wrote no report"]
    report = json.loads(path.read_text())
    problems = []
    if report.get("schutz_ok") is not True or report.get("guard_failures"):
        problems += [f"forbidden or unverified figure shown: {entry}" for entry in report.get("guard_failures", [])] or ["the fallback guard did not hold"]
    problems += [f"fixture: {entry}" for entry in report.get("fixture_failures", [])]
    if report.get("fehlendes_original"):
        problems.append(f"registered original is missing or changed: {report['fehlendes_original']}")
    groups = report.get("gruppen", {})
    missing = [role for role in report.get("unbesetzte_rollen", []) if role.split("/")[0] in VALDORA_GROUPS]
    for group in VALDORA_GROUPS:
        entry = groups.get(group)
        if not isinstance(entry, dict) or int(entry.get("required", 0)) <= 0:
            problems.append(f"{group}: the inventory lists no roles")
        elif int(entry.get("observed", 0)) < int(entry["required"]):
            problems.append(f"{group}: only {entry.get('observed', 0)} of {entry['required']} roles were looked at in the loaded scene")
    if missing:
        problems.append("no approved model for %d Valdora roles: %s" % (len(missing), ", ".join(role.split("/")[1] for role in missing)))
    row["valdora_missing_roles"] = missing
    row["groups"] = groups
    row["whole_game_cast_complete"] = report.get("besetzung_vollstaendig") is True
    return problems


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--only", action="append", choices=sorted(CHECKS), help="repeatable; default: every check")
    arguments = parser.parse_args()
    out = arguments.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    rows = [run(arguments.godot, name, out) for name in (arguments.only or list(CHECKS))]
    summary_path = out / "world-acceptance.json"
    earlier = json.loads(summary_path.read_text()).get("checks", []) if summary_path.is_file() else []
    merged = {row["check"]: row for row in earlier}
    merged.update({row["check"]: row for row in rows})
    summary_path.write_text(json.dumps({"schema": "imperathen.valdora-world-acceptance/v1", "android_device_test": False,
                                        "graphical": False, "checks": list(merged.values())}, indent=1) + "\n")
    for row in rows:
        print("%s %s (%s, exit %d)" % ("PASS" if row["passed"] else "FAIL", row["check"], row["test"], row["exit_code"]))
        for problem in row["problems"]:
            print("  - " + problem)
    failed = [row["check"] for row in rows if not row["passed"]]
    print("VALDORA_WORLD_ACCEPTANCE_" + ("FAIL " + ",".join(failed) if failed else "PASS"))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
