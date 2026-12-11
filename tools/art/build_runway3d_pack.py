#!/usr/bin/env python3
"""Stage all nine Runway 3D sources and derive a verified Android GLB pack.

No media download, fake input, game-world placement or APK claim. The caller
must supply original binary GLBs retrieved from the nine authenticated Runway
tasks in the immutable source registry. The original source folder is read-only.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
REGISTRY = ROOT / "docs/44_integration/RUNWAY_3D_SOURCE_REGISTRY_20261201.json"
SOURCE_TOOL = ROOT / "tools/integration/stage_runway_3d.py"
GATE_TOOL = ROOT / "tools/ci/runway_3d_pack_gate.py"
LOD_TOOL = ROOT / "tools/art/runway_lod_bake.py"
LEVELS = (
    {"suffix": "_lod1", "ratio": 0.36, "texture_max": 1024},
    {"suffix": "_lod2", "ratio": 0.12, "texture_max": 512},
)


def _import(name: str, file: Path):
    spec = importlib.util.spec_from_file_location(name, file)
    if spec is None or spec.loader is None:
        raise ValueError(f"Missing import tool: {file}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _sha(path: Path) -> str:
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def plan(catalog: dict) -> list[dict]:
    assets = catalog.get("assets", [])
    if (len(assets) != 9 or len({a.get("id") for a in assets}) != 9
            or len({a.get("task_id") for a in assets}) != 9):
        raise ValueError("Nine unique Runway tasks are required")
    jobs = []
    for asset in assets:
        slug = asset.get("id", "")
        if asset.get("glb_path") != f"prototype/assets/runway3d/{slug}.glb":
            raise ValueError("Unexpected original path: " + slug)
        for level in LEVELS:
            jobs.append({"id": slug, "source": slug + ".glb", "output": slug + level["suffix"] + ".glb",
                         "ratio": level["ratio"], "texture_max": level["texture_max"]})
    return jobs


def build(sources: Path, destination: Path, blender: Path, *, install: bool = False) -> dict:
    if destination.exists() or sources.resolve() == destination.resolve():
        raise ValueError("Choose a new isolated output directory")
    if not blender.is_file() or not blender.stat().st_mode & 0o111:
        raise ValueError("Blender executable is required")
    catalog = json.loads(REGISTRY.read_text(encoding="utf-8"))
    jobs = plan(catalog)
    source_tool = _import("imperathen_runway_source_intake", SOURCE_TOOL)
    pack_gate = _import("imperathen_runway_pack_gate", GATE_TOOL)
    raw = destination / "originals"
    # The source gate validates every original before creating its target.
    intake = source_tool.stage(REGISTRY, sources, raw)
    pack_root = destination
    assets = pack_root / "prototype/assets/runway3d"
    assets.mkdir(parents=True, exist_ok=True)
    quality = ROOT / "prototype/assets/quality_profiles.json"
    quality_dest = pack_root / "prototype/assets/quality_profiles.json"
    shutil.copyfile(quality, quality_dest)
    for entry in catalog["assets"]:
        slug = entry["id"]
        original = raw / (slug + ".glb")
        target = assets / (slug + ".glb")
        shutil.copyfile(original, target)
        if _sha(original) != _sha(target):
            raise ValueError("Original GLB copy corrupted: " + slug)
    receipts = destination / "lod-receipts"
    receipts.mkdir()
    for job in jobs:
        path = assets / job["source"]
        lod = assets / job["output"]
        report = receipts / (job["output"] + ".json")
        command = [
            str(blender), "-b", "-t", "2", "--python-exit-code", "1",
            "--python", str(LOD_TOOL), "--", "--source", str(path),
            "--out", str(lod), "--ratio", str(job["ratio"]),
            "--texture-max", str(job["texture_max"]), "--report", str(report),
        ]
        subprocess.run(command, cwd=ROOT, timeout=900, check=True)
    checked = pack_gate.audit(pack_root, REGISTRY, raw / "receipt.json")
    if not checked.get("asset_bytes_verified"):
        raise ValueError("Nine-source LOD pack failed strict binary verification: " +
                         str(checked.get("errors", [])))
    receipt = {"schema": "imperathen.runway3d.built-pack/v1",
               "runway_sources": len(catalog["assets"]), "derived_lods": len(jobs),
               "original_intake": intake, "binary_preflight": checked,
               "world_placement_verified": False, "collider_navmesh_verified": False,
               "character_rigs_modified": False, "apk_export_verified": False}
    (destination / "pack-receipt.json").write_text(json.dumps(receipt, ensure_ascii=False, indent=2) + "\n",
                                                     encoding="utf-8")
    if install:
        target_root = ROOT / "prototype/assets/runway3d"
        target_root.mkdir(parents=True, exist_ok=True)
        for source in assets.glob("*.glb"):
            target = target_root / source.name
            if target.exists():
                raise FileExistsError("Never overwrite an existing original or LOD: " + target.name)
        for source in assets.glob("*.glb"):
            target = target_root / source.name
            shutil.copyfile(source, target)
            if _sha(target) != _sha(source):
                raise ValueError("Installed model failed byte readback: " + source.name)
        receipt["installed_locally"] = True
        (destination / "pack-receipt.json").write_text(json.dumps(receipt, ensure_ascii=False, indent=2) + "\n",
                                                         encoding="utf-8")
    print("RUNWAY3D_PACK_BUILT", len(catalog["assets"]), "sources,", len(jobs), "LODs; gameplay approval pending")
    return receipt


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source-dir", type=Path, required=True)
    p.add_argument("--destination", type=Path, required=True)
    p.add_argument("--blender", type=Path, required=True)
    p.add_argument("--install", action="store_true", help="Copy only after all 27 original+LOD GLBs pass")
    args = p.parse_args()
    try:
        build(args.source_dir, args.destination, args.blender, install=args.install)
        return 0
    except (OSError, ValueError, TypeError, KeyError, subprocess.SubprocessError) as error:
        print("RUNWAY3D_PACK_BUILD_BLOCKED: " + type(error).__name__ + ": " + str(error), file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
