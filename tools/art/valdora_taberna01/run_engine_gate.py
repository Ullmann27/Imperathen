#!/usr/bin/env python3
"""Run real GLB/PBR/physics acceptance in an isolated copy of production sources.

Example:
  python tools/art/valdora_taberna01/run_engine_gate.py \
    --asset /absolute/valdora_taberna_01.glb --output /absolute/new-empty-report

The fixture uses unchanged CharacterCore files and the repository's public
frontier_legionary_0.glb. It never stages private youth sources or edits the
production project/cache. --family generic checks an arbitrary static PBR GLB
without applying Taberna dimensions or room-route assertions.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
from typing import Any

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "prototype"
FILES = (
    "scripts/character_core/character_core.gd",
    "scripts/character_core/locomotion_graph.gd",
    "scripts/character_core/foot_placement.gd",
    "scripts/character_core/foot_alignment_modifier.gd",
    "scripts/character_core/body_pose_modifier.gd",
    "scripts/visuals/authored_ground.gd",
    "scripts/visuals/gltf_vertex_colors.gd",
    "scenes/character_core/imperathen_character.tscn",
    "assets/characters/frontier_legionary_0.glb",
    "scripts/tests/valdora_asset_pipeline_test.gd",
    "scripts/tests/valdora_asset_render_test.gd",
    "scripts/tests/asset_review_checks.gd",
    "scripts/tests/asset_render_materials.gd",
    "shaders/valdora_prop_mobile.gdshader",
)
# Keep the same fail-closed log policy as the existing project test runner.
sys.path.insert(0, str(ROOT / "tools"))
from check_prototype import FAILURE


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def run(engine: str, project: Path, output: Path, name: str, arguments: list[str], environment: dict[str, str], timeout: int, headless: bool = True) -> dict[str, Any]:
    display_arguments = ["--headless"] if headless else ["--display-driver", "x11", "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--resolution", "960x720"]
    command = [engine, *display_arguments, "--path", str(project), *arguments]
    started = time.monotonic()
    try:
        process = subprocess.run(command, cwd=ROOT, env=environment, capture_output=True,
                                 text=True, encoding="utf-8", errors="replace", timeout=timeout)
        text = process.stdout + process.stderr
        exit_code: int | None = process.returncode
        passed = exit_code == 0 and FAILURE.search(text) is None
    except subprocess.TimeoutExpired as error:
        chunks = [error.stdout or b"", error.stderr or b""]
        text = "TIMEOUT\n" + "\n".join(chunk.decode("utf-8", errors="replace") if isinstance(chunk, bytes) else chunk for chunk in chunks)
        exit_code = None
        passed = False
    (output / f"{name}.log").write_text(text, encoding="utf-8")
    return {"name": name, "command": command, "exit_code": exit_code, "passed": passed,
            "elapsed_seconds": round(time.monotonic() - started, 3), "log": f"{name}.log",
            "warnings": sorted(set(line for line in text.splitlines() if "WARNING:" in line))}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--family", choices=("taberna", "generic", "building"), default="taberna")
    parser.add_argument("--contract", type=Path, help="Schema-1 building counts, real routes and wall control")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--timeout", type=int, default=360)
    parser.add_argument("--render", action="store_true", help="Require an actual X11 Compatibility render; use xvfb-run in CI")
    args = parser.parse_args()
    engine = shutil.which(args.godot)
    if engine is None:
        parser.error("Godot executable was not found")
    asset = args.asset.resolve(strict=True)
    if not asset.is_file() or asset.suffix.lower() != ".glb":
        parser.error("asset must be an existing GLB file")
    if not 1 <= args.timeout <= 3600:
        parser.error("timeout must be in 1..3600 seconds")
    missing = [relative for relative in FILES if not (SOURCE / relative).is_file()]
    if missing:
        parser.error("Required actual production sources are missing: " + ", ".join(missing))
    contract = args.contract.resolve(strict=True) if args.contract else None
    if args.family == "building" and (contract is None or not contract.is_file()):
        parser.error("--family building requires an existing --contract JSON file")
    if args.family != "building" and contract is not None:
        parser.error("--contract is only used with --family building")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        parser.error("Output must be empty; previous evidence is not overwritten")
    version = subprocess.check_output([engine, "--version"], text=True).strip()
    version_match = re.match(r"(\d+)\.(\d+)", version)
    if version_match is None or int(version_match.group(1)) != 4 or int(version_match.group(2)) < 6:
        parser.error("This CharacterCore fixture requires verified Godot 4.6+ native IK; got " + version)
    project = output / "project"
    hashes: dict[str, str] = {}
    for relative in FILES:
        source = SOURCE / relative
        target = project / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)
        hashes[relative] = sha256(source)
        if sha256(target) != hashes[relative]:
            raise RuntimeError("Source copy integrity failed: " + relative)
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="IMPERATHEN Asset Acceptance Fixture"\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
        '[physics]\ncommon/physics_ticks_per_second=60\n', encoding="utf-8")
    environment = os.environ.copy()
    environment["IMPERATHEN_ISOLATED_TEST"] = "1"
    environment["XDG_CONFIG_HOME"] = str(output / "isolated_config")
    environment["XDG_DATA_HOME"] = str(output / "isolated_data")
    environment["GODOT_SILENCE_ROOT_WARNING"] = "1"
    records: list[dict[str, Any]] = []
    asset_hash = sha256(asset)
    contract_hash = sha256(contract) if contract is not None else None
    contract_arguments = ["--contract", str(contract)] if contract is not None else []
    records.append(run(engine, project, output, "import", ["--editor", "--import"], environment, args.timeout))
    if records[-1]["passed"]:
        records.append(run(engine, project, output, "engine", [
            "--fixed-fps", "60", "--script", "res://scripts/tests/valdora_asset_pipeline_test.gd",
            "--", "--asset", str(asset), "--report", str(output / "engine_report.json"), "--family", args.family, *contract_arguments,
        ], environment, args.timeout))
    render_receipt: dict[str, Any] = {}
    if args.render and len(records) == 2 and all(record["passed"] for record in records):
        records.append(run(engine, project, output, "render", [
            "--fixed-fps", "60", "--script", "res://scripts/tests/valdora_asset_render_test.gd",
            "--", "--asset", str(asset), "--output", str(output), *contract_arguments,
        ], environment, args.timeout, headless=False))
        render_path = output / "render_report.json"
        if render_path.is_file():
            render_receipt = json.loads(render_path.read_text(encoding="utf-8"))
    report_path = output / "engine_report.json"
    receipt = json.loads(report_path.read_text(encoding="utf-8")) if report_path.is_file() else {}
    sources_unchanged = all(sha256(SOURCE / name) == digest for name, digest in hashes.items())
    asset_unchanged = sha256(asset) == asset_hash
    contract_unchanged = contract is None or sha256(contract) == contract_hash
    expected_records = 3 if args.render else 2
    render_passed = not args.render or (render_receipt.get("passed") is True and render_receipt.get("asset_sha256") == asset_hash)
    passed = render_passed and contract_unchanged and len(records) == expected_records and all(record["passed"] for record in records) and receipt.get("passed") is True and receipt.get("asset_sha256") == asset_hash and sources_unchanged and asset_unchanged
    summary = {"passed": passed, "engine_version": version, "asset": str(asset), "asset_sha256": asset_hash,
               "family": args.family, "contract_sha256": contract_hash, "contract_unchanged": contract_unchanged, "sources_sha256": hashes, "sources_unchanged": sources_unchanged,
               "input_asset_unchanged": asset_unchanged, "records": records,
               "engine_report": "engine_report.json" if receipt else None,
               "checks": receipt.get("checks", 0), "failures": receipt.get("failures", []),
               "engine_render": ("PASS" if render_passed else "FAILED_OR_BLOCKED") if args.render else "NOT_PERFORMED_HEADLESS_DUMMY",
               "render_report": "render_report.json" if render_receipt else None, "android": "NOT_PERFORMED",
               "note": "Fixed-step test duration is not a performance benchmark."}
    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print("VALDORA_ENGINE_GATE", "PASS" if passed else "FAIL", "checks=" + str(summary["checks"]))
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
