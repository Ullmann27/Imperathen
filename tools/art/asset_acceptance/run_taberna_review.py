#!/usr/bin/env python3
"""Build and exercise an isolated Taberna scene with the repository's real rig.

The output must be a new directory. No production scene, collision owner,
CharacterCore source or existing engine cache is changed by this runner.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from typing import Any

from run import run_stage, save

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
RIG = "assets/characters/frontier_legionary_0.glb"
SOURCES = (
    "scenes/character_core/imperathen_character.tscn",
    "scripts/character_core/character_core.gd",
    "scripts/character_core/locomotion_graph.gd",
    "scripts/character_core/foot_placement.gd",
    "scripts/character_core/body_pose_modifier.gd",
    "scripts/character_core/foot_alignment_modifier.gd",
    "scripts/visuals/authored_ground.gd",
    "scripts/world/camera_obstruction.gd",
    "tests/character_core_phase1_test.gd",
)


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git_text(*args: str) -> str:
    return subprocess.run(["git", *args], cwd=REPO, check=True, text=True,
                          stdout=subprocess.PIPE).stdout.strip()


def prepare(asset: Path, rig: Path, output: Path, profile: Path, collision_profile: Path | None = None) -> dict[str, Any]:
    expected = json.loads(profile.read_text(encoding="utf-8"))
    if expected["asset_sha256"] != sha(asset):
        raise ValueError("The traversal profile does not match the exact asset SHA-256")
    if collision_profile is not None:
        collision = json.loads(collision_profile.read_text(encoding="utf-8"))
        if collision.get("asset_sha256") != sha(asset):
            raise ValueError("Collision profile does not match the exact asset SHA-256")
    rig_blob = git_text("rev-parse", f"HEAD:prototype/{RIG}")
    if git_text("hash-object", str(rig)) != rig_blob:
        raise ValueError("Rig bytes differ from the original rig on the current branch")
    output.mkdir(parents=True, exist_ok=False)
    project = output / "project"
    project.mkdir()
    hashes: dict[str, str] = {}
    for relative in SOURCES:
        source = REPO / "prototype" / relative
        data = source.read_bytes() if source.is_file() else subprocess.run(
            ["git", "show", f"HEAD:prototype/{relative}"], cwd=REPO,
            check=True, stdout=subprocess.PIPE).stdout
        committed = subprocess.run(["git", "show", f"HEAD:prototype/{relative}"],
                                   cwd=REPO, check=True, stdout=subprocess.PIPE).stdout
        if data != committed:
            raise ValueError(f"Uncommitted authority or regression changes: {relative}")
        destination = project / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(data)
        hashes[f"prototype/{relative}"] = sha(destination)
    for source in sorted((HERE / "taberna_review").iterdir()):
        if source.suffix in {".gd", ".tscn"}:
            shutil.copyfile(source, project / source.name)
            hashes[str(source.relative_to(REPO))] = sha(source)
    for source in (Path(__file__), HERE / "run.py", profile):
        hashes[str(source.resolve().relative_to(REPO))] = sha(source)
    if collision_profile is not None:
        shutil.copyfile(collision_profile, project / "collision_profile.json")
        hashes[str(collision_profile.resolve().relative_to(REPO))] = sha(collision_profile)
    (project / "assets/characters").mkdir(parents=True, exist_ok=True)
    shutil.copyfile(rig, project / RIG)
    shutil.copyfile(asset, project / "assets/valdora_taberna_01.glb")
    shutil.copyfile(profile, project / "probes.json")
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="IMPERATHEN Taberna review"\n'
        'run/main_scene="res://taberna_review.tscn"\n'
        '[display]\nwindow/size/viewport_width=1280\nwindow/size/viewport_height=720\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
        'renderer/rendering_method.mobile="gl_compatibility"\n'
        '[physics]\ncommon/physics_ticks_per_second=60\n'
        '[navigation]\n3d/default_cell_size=0.05\n3d/default_cell_height=0.025\n',
        encoding="utf-8")
    return {
        "schema_version": 1, "status": "prepared", "base_commit": git_text("rev-parse", "HEAD"),
        "source_revision_note": "Exact tested worktree contents are identified by source_sha256; base_commit alone is not this new tooling revision.",
        "source_sha256": hashes, "rig_git_blob": rig_blob, "rig_sha256": sha(rig),
        "asset_sha256": sha(asset), "profile_sha256": sha(profile),
        "collision_mode": "conservative" if collision_profile is not None else "exact",
        "scope": "Original CharacterCore in a saved, isolated Taberna collision/navigation scene",
        "not_verified": ["campaign integration", "physical-device collision performance", "GPU image quality",
                         "Fold7 FPS and thermal behavior", "APK acceptance"],
    }


def run(asset: Path, rig: Path, output: Path, profile: Path, godot: str, collision_profile: Path | None = None) -> dict[str, Any]:
    executable = shutil.which(godot)
    if executable is None:
        raise FileNotFoundError(godot)
    report = prepare(asset.resolve(strict=True), rig.resolve(strict=True), output, profile, collision_profile)
    project = output / "project"
    base = [executable, "--headless", "--path", str(project)]
    stages = [
        ("editor_import", ["--editor", "--import"]),
        ("build_scene", ["--script", "res://build_scene.gd"]),
        ("reference_guard", ["--fixed-fps", "60", "--script", "res://verify_reference_guard.gd"]),
        ("traversal", ["--fixed-fps", "60", "--script", "res://verify_traversal.gd"]),
        ("review_scene", ["--fixed-fps", "60", "--script", "res://verify_review_scene.gd"]),
        ("ground_contact", ["--fixed-fps", "60", "--script", "res://verify_ground_contact.gd"]),
        ("character_core_regression", ["--fixed-fps", "60", "--script", "res://tests/character_core_phase1_test.gd"]),
    ]
    report["stages"] = {}
    save(output / "review_receipt.json", report)
    for name, args in stages:
        previous = os.environ.get("IMPERATHEN_ISOLATED_TEST")
        if name == "character_core_regression":
            os.environ["IMPERATHEN_ISOLATED_TEST"] = "1"
        try:
            result = run_stage(base + args, output / f"{name}.log", 240.0)
        finally:
            if previous is None:
                os.environ.pop("IMPERATHEN_ISOLATED_TEST", None)
            else:
                os.environ["IMPERATHEN_ISOLATED_TEST"] = previous
        report["stages"][name] = result
        print(f"TABERNA_STAGE {name}: {'PASS' if result['passed'] else 'FAIL'}", flush=True)
        report["status"] = "running" if result["passed"] else "failed"
        save(output / "review_receipt.json", report)
        if not result["passed"]:
            return report
    report["status"] = "passed"
    for name in ("build_report", "reference_guard_report", "traversal_report", "review_scene_report", "ground_contact_report"):
        path = project / f"{name}.json"
        if not path.is_file():
            report["status"] = "failed"
            report.setdefault("missing_reports", []).append(name)
            continue
        shutil.copyfile(path, output / path.name)
        if json.loads(path.read_text())["status"] != "passed":
            report["status"] = "failed"
    save(output / "review_receipt.json", report)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset", type=Path, required=True)
    parser.add_argument("--rig", type=Path, default=REPO / "prototype" / RIG)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--profile", type=Path, default=HERE / "taberna_traversal_capsules.json")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--collision-profile", type=Path, help="Optional source-hash-bound conservative collision profile")
    args = parser.parse_args()
    try:
        report = run(args.asset, args.rig, args.output.resolve(), args.profile, args.godot, args.collision_profile)
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as exc:
        parser.exit(2, f"TABERNA_REVIEW_ERROR: {exc}\n")
    print(f"TABERNA_REVIEW_{report['status'].upper()} {args.output}")
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    sys.exit(main())
