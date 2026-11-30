#!/usr/bin/env python3
"""Run the existing structural gate and real Godot editor/physics import gate.

All engine caches and temporary collision live inside a new output directory.
Production assets, scenes and existing caches are not modified. This headless
gate does not certify GPU shader compilation, visual quality, navigation or a
physical Android device.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
from typing import Any

ART = Path(__file__).resolve().parents[1]
REPO = ART.parents[1]
sys.path.insert(0, str(ART))
from validate_visual_assets import validate_asset

ERROR_PATTERN = re.compile(r"(?:SCRIPT ERROR:|SHADER ERROR:|(?:^|\n)ERROR:|Parse Error:|Failed to load script)")


def save(path: Path, value: Any) -> None:
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False, allow_nan=False) + "\n", encoding="utf-8")


def run_stage(command: list[str], log: Path, timeout: float) -> dict[str, Any]:
    try:
        result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, errors="replace", timeout=timeout, check=False)
        text = result.stdout
        code = result.returncode
    except subprocess.TimeoutExpired as exc:
        output = exc.output or b""
        text = output.decode("utf-8", errors="replace") if isinstance(output, bytes) else output
        text += "\nASSET_GATE_TIMEOUT\n"
        code = 124
    log.write_text(text, encoding="utf-8")
    plain_text = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", text)
    errors = ERROR_PATTERN.findall(plain_text)
    return {"returncode": code, "engine_error_markers": len(errors), "log": log.name,
            "passed": code == 0 and not errors}


def run(asset: Path, output: Path, godot: str, probes_path: Path | None, timeout: float) -> dict[str, Any]:
    asset = asset.resolve(strict=True)
    executable = shutil.which(godot)
    if executable is None:
        raise FileNotFoundError(f"Godot executable not found: {godot}")
    # The output is an evidence directory, not a directory allowed to be reset.
    output.mkdir(parents=True, exist_ok=False)
    output = output.resolve()
    report: dict[str, Any] = {
        "schema_version": 1, "status": "failed", "asset_name": asset.name,
        "asset_sha256": hashlib.sha256(asset.read_bytes()).hexdigest(),
        "scope": "Static asset and editor-imported Godot geometry/material/temporary-collision checks",
        "not_verified": ["GPU shader compilation", "visual acceptance", "production collision/navigation integration",
                         "CharacterCore traversal", "Android GPU/thermal performance", "APK release"],
        "source_sha256": {
            str(path.relative_to(REPO)): hashlib.sha256(path.read_bytes()).hexdigest()
            for path in (Path(__file__).resolve(), Path(__file__).with_name("verify_import.gd"),
                         ART / "validate_visual_assets.py", REPO / "prototype/shaders/valdora_prop_mobile.gdshader")
        },
    }
    static = validate_asset(asset, asset.parent)
    save(output / "static_report.json", static)
    report["static_status"] = static["status"]
    if static["status"] != "passed":
        report["errors"] = static["errors"]
        save(output / "acceptance_report.json", report)
        return report
    probes: list[dict[str, Any]] = []
    if probes_path is not None:
        profile = json.loads(probes_path.read_text(encoding="utf-8"))
        if profile.get("asset_sha256") != report["asset_sha256"]:
            raise ValueError("Capsule profile is for a different exact asset SHA-256")
        probes = profile["probes"]
        if not isinstance(probes, list) or not probes or not all(isinstance(p, dict) for p in probes):
            raise ValueError("Capsule profile must contain explicit non-empty probes")
    project = output / "godot_project"
    project.mkdir()
    shutil.copyfile(asset, project / "candidate.glb")
    if hashlib.sha256((project / "candidate.glb").read_bytes()).hexdigest() != report["asset_sha256"]:
        raise ValueError("Asset changed while it was copied")
    shutil.copyfile(Path(__file__).with_name("verify_import.gd"), project / "verify_import.gd")
    shader = REPO / "prototype/shaders/valdora_prop_mobile.gdshader"
    shutil.copyfile(shader, project / "valdora_prop_mobile.gdshader")
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="IMPERATHEN isolated asset acceptance"\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
        'renderer/rendering_method.mobile="gl_compatibility"\n', encoding="utf-8")
    request = {
        "scene": "res://candidate.glb", "shader": "res://valdora_prop_mobile.gdshader",
        "expected_meshes": static["mesh_instances"],
        "expected_surfaces": static["primitive_instances_before_renderer_batching"],
        "expected_triangles": static["triangles_with_scene_instances"],
        "expected_materials": static["materials"], "capsule_probes": probes,
    }
    save(project / "request.json", request)
    report["editor_import"] = run_stage(
        [executable, "--headless", "--path", str(project), "--editor", "--import"],
        output / "editor_import.log", timeout)
    if report["editor_import"]["passed"]:
        engine_report = output / "godot_report.json"
        report["engine_check"] = run_stage(
            [executable, "--headless", "--path", str(project), "--script", "res://verify_import.gd", "--",
             str(project / "request.json"), str(engine_report)], output / "godot_check.log", timeout)
        if engine_report.is_file():
            result = json.loads(engine_report.read_text(encoding="utf-8"))
            report["engine_status"] = result.get("status", "failed")
            report["engine_errors"] = result.get("errors", [])
        else:
            report["engine_status"] = "failed"
            report["engine_errors"] = ["Engine did not produce a report"]
        report["status"] = "passed" if report["engine_check"]["passed"] and report["engine_status"] == "passed" else "failed"
    if hashlib.sha256(asset.read_bytes()).hexdigest() != report["asset_sha256"]:
        report["status"] = "failed"
        report["source_changed"] = True
    save(output / "acceptance_report.json", report)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--capsule-profile", type=Path)
    parser.add_argument("--timeout", type=float, default=180.0)
    args = parser.parse_args()
    if not 1.0 <= args.timeout <= 600.0:
        parser.error("timeout must be 1..600 seconds")
    try:
        report = run(args.asset, args.output, args.godot, args.capsule_profile, args.timeout)
    except (OSError, ValueError, KeyError, TypeError) as exc:
        parser.exit(2, f"ASSET_ACCEPTANCE_ERROR: {exc}\n")
    print(f"ASSET_ACCEPTANCE_{report['status'].upper()} {args.asset.name}; report={args.output / 'acceptance_report.json'}")
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
