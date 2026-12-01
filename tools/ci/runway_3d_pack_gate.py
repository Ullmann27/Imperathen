#!/usr/bin/env python3
"""Read-only, fail-closed Runway GLB + LOD pack preflight for an IMPERATHEN APK.

This gate establishes that genuine GLB bytes, a matching original intake
receipt, and decreasing real mesh complexity exist. It does NOT prove that
buildings are placed, navigable or visually acceptable.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
SOURCE_TOOL = ROOT / "tools/integration/stage_runway_3d.py"


def _intake_module():
    spec = importlib.util.spec_from_file_location("imperathen_runway_intake", SOURCE_TOOL)
    if spec is None or spec.loader is None:
        raise ValueError("Original GLB validator not found")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _safe_path(root: Path, relative: str) -> Path:
    if (not isinstance(relative, str) or not relative.startswith("prototype/assets/runway3d/")
            or not relative.endswith(".glb") or ".." in relative.split("/")):
        raise ValueError("Untrusted GLB repository path")
    absolute = root / relative
    if absolute.is_symlink() or not absolute.resolve().is_relative_to(root.resolve()):
        raise ValueError("Unsafe GLB link/path")
    return absolute


def audit(root: Path, registry: Path, intake_receipt: Path) -> dict:
    entries = json.loads(registry.read_text(encoding="utf-8")).get("assets", [])
    receipt = json.loads(intake_receipt.read_text(encoding="utf-8"))
    real_sources = receipt.get("assets", []) if isinstance(receipt, dict) else []
    if (len(entries) != 9 or len(real_sources) != 9 or
            len({e.get("id") for e in entries}) != 9 or
            len({e.get("id") for e in real_sources}) != 9):
        raise ValueError("Require nine unique Runway tasks and nine original GLB source receipts")
    source_index = {e["id"]: e for e in real_sources}
    validator = _intake_module()
    reports = []
    errors = []
    for asset in entries:
        slug = asset.get("id")
        if not isinstance(slug, str) or not re.fullmatch(r"[a-z0-9_]+", slug):
            raise ValueError("Unsafe asset id")
        original = source_index.get(slug, {})
        task_id = asset.get("task_id")
        if original.get("runway_task_id") != task_id:
            errors.append(slug + ": original intake task ID does not match Runway registry")
            continue
        base = asset.get("glb_path", "")
        if base != f"prototype/assets/runway3d/{slug}.glb":
            errors.append(slug + ": unexpected asset path")
            continue
        checked = []
        for suffix in ("", "_lod1", "_lod2"):
            relative = base.replace(".glb", suffix + ".glb")
            path = _safe_path(root, relative)
            if not path.is_file() or path.is_symlink():
                errors.append(slug + ": missing " + suffix.lstrip("_") + " real GLB")
                break
            try:
                checked.append({"file": relative, **validator.inspect(path)})
            except (OSError, ValueError, TypeError, KeyError) as error:
                errors.append(slug + ": " + str(error))
                break
        if len(checked) != 3:
            continue
        source, balanced, low = checked
        if source["sha256"] != original.get("sha256"):
            errors.append(slug + ": original bytes changed since Runway intake")
        if source["triangles"] != original.get("triangles"):
            errors.append(slug + ": source triangle count changed since intake")
        if source["triangles"] != asset.get("source_triangles"):
            errors.append(slug + ": Runway source triangle count does not match task metadata")
        if not (0 < balanced["triangles"] <= source["triangles"] * 0.65
                and 0 < low["triangles"] <= balanced["triangles"] * 0.70):
            errors.append(slug + ": LOD complexity was not sufficiently reduced")
        if balanced["sha256"] == source["sha256"] or low["sha256"] in (source["sha256"], balanced["sha256"]):
            errors.append(slug + ": LOD files are duplicates, not distinct meshes")
        reports.append({"id": slug, "source_task": task_id, "levels": checked})
    profiles_path = root / "prototype/assets/quality_profiles.json"
    if not profiles_path.is_file():
        errors.append("Missing Android graphics profiles")
    else:
        profiles = json.loads(profiles_path.read_text(encoding="utf-8")).get("profiles", {})
        if not {"low", "balanced", "high", "very_high"} <= set(profiles):
            errors.append("All four Android graphics profiles are required")
    return {"schema": "imperathen.runway3d.apk-asset-preflight/v1",
            "source_count": len(entries),
            "complete_3d_models": len(reports),
            "assets": reports,
            "errors": errors,
            "asset_bytes_verified": len(reports) == 9 and not errors,
            "world_placement_verified": False,
            "collider_navmesh_verified": False,
            "visual_fold7_verified": False,
            "apk_export_verified": False}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--registry", type=Path)
    parser.add_argument("--intake-receipt", type=Path, required=True)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    try:
        root = args.root.resolve()
        registry = args.registry or root / "docs/44_integration/RUNWAY_3D_SOURCE_REGISTRY_20261201.json"
        report = audit(root, registry, args.intake_receipt)
        if args.report:
            args.report.parent.mkdir(parents=True, exist_ok=True)
            args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        print("RUNWAY3D_PACK_PASS" if report["asset_bytes_verified"] else "RUNWAY3D_PACK_BLOCKED")
        print(json.dumps({key: report[key] for key in ("source_count", "complete_3d_models", "errors")}))
        return 0 if report["asset_bytes_verified"] else 2
    except (OSError, ValueError, KeyError, TypeError, json.JSONDecodeError) as error:
        print(f"RUNWAY3D_PACK_BLOCKED {type(error).__name__}: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
