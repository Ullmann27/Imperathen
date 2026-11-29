#!/usr/bin/env python3
"""Verify CC0 originals and adapt them to the existing PBR workshop.

No network access; no original overwrite. The workshop owns normal validation
and ORM packing. Material workers have separate, bounded process lifetimes.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import numpy as np
from PIL import Image

WORKSHOP_PATH = Path(__file__).resolve().parents[1] / "asset_materials/prepare_pbr.py"
SPEC = importlib.util.spec_from_file_location("imperathen_pbr", WORKSHOP_PATH)
assert SPEC and SPEC.loader
WORKSHOP = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(WORKSHOP)
ROLES = ("base_color", "normal", "roughness")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def resize_scalar(values: np.ndarray, size: int) -> np.ndarray:
    return np.asarray(Image.fromarray(values.astype(np.float32)).resize((size, size), Image.Resampling.LANCZOS), dtype=np.float32)


def normalize_source(source: Path, target: Path, role: str, size: int) -> dict:
    with Image.open(source) as image:
        image.load()
        mode, dimensions = image.mode, list(image.size)
        if image.width != image.height or min(image.size) < size:
            raise ValueError("Square source at least as large as output required")
        alpha = image.getchannel("A").getextrema() if "A" in image.getbands() else None
        if alpha and alpha[0] < 240:
            raise ValueError("Significant transparency requires separate review")
        report = {"input_mode": mode, "input_size": dimensions, "source_alpha_range": list(alpha) if alpha else None,
            "alpha_policy": "opaque surface; near-opaque source alpha discarded" if alpha else "no alpha"}
        if role == "roughness":
            if mode.startswith("I;16"):
                values = np.asarray(image, dtype=np.float32) / 65535.0
                depth = 16
            elif mode in ("L", "LA"):
                values = np.asarray(image.getchannel("L"), dtype=np.float32) / 255.0
                depth = 8
            elif mode in ("RGB", "RGBA"):
                rgb = np.asarray(image.convert("RGB"))
                if not (np.array_equal(rgb[:, :, 0], rgb[:, :, 1]) and np.array_equal(rgb[:, :, 1], rgb[:, :, 2])):
                    raise ValueError("Roughness must be grayscale")
                values = rgb[:, :, 0].astype(np.float32) / 255.0
                depth = 8
            else:
                raise ValueError(f"Unsupported roughness mode {mode}")
            prepared = np.clip(resize_scalar(values, size), 0.0, 1.0)
            WORKSHOP.write_png(target, prepared)
            report.update(input_bit_depth=depth, quantization="round(linear * 255)", output_range=[float(prepared.min()), float(prepared.max())], resampling="linear scalar Lanczos")
            return report
        if mode not in ("RGB", "RGBA"):
            raise ValueError("RGB/RGBA colour or normal required")
        if role == "normal":
            prepared = image.convert("RGB").resize((size, size), Image.Resampling.BOX)
            vector = np.asarray(prepared, dtype=np.float32) / 127.5 - 1.0
            lengths = np.linalg.norm(vector, axis=2, keepdims=True)
            if np.any(lengths < 1e-6) or np.any(vector[:, :, 2] < -0.02):
                raise ValueError("Invalid tangent normal")
            WORKSHOP.write_png(target, vector / lengths * 0.5 + 0.5)
            report["resampling"] = "linear vector box average and renormalize; OpenGL +Y"
        elif role == "base_color":
            channels = []
            for channel in ("R", "G", "B"):
                value = np.asarray(image.getchannel(channel), dtype=np.float32) / 255.0
                linear = np.where(value <= 0.04045, value / 12.92, ((value + 0.055) / 1.055) ** 2.4)
                channels.append(np.clip(resize_scalar(linear, size), 0.0, 1.0))
                del value, linear
            linear = np.stack(channels, axis=2)
            encoded = np.where(linear <= 0.0031308, linear * 12.92, 1.055 * linear ** (1 / 2.4) - 0.055)
            WORKSHOP.write_png(target, encoded)
            report["resampling"] = "sRGB decode, linear-light Lanczos, sRGB encode"
        else:
            raise ValueError("Unsupported source role")
        return report


def collect_materials(manifest_path: Path) -> dict:
    manifest = json.loads(manifest_path.read_text())
    if manifest.get("schema_version") != 1 or not isinstance(manifest.get("files"), list):
        raise ValueError("Source manifest schema_version 1 required")
    materials = {}
    for source in manifest["files"]:
        role = source.get("role")
        if role not in ROLES:
            continue
        asset_id = source.get("asset_id", "")
        if not asset_id or any(c not in "abcdefghijklmnopqrstuvwxyz0123456789_" for c in asset_id):
            raise ValueError("Unsafe asset ID")
        if source.get("downloaded") is not True or source.get("license") != "CC0-1.0":
            raise ValueError("Verified downloaded CC0-1.0 source required")
        if not source.get("source_page", "").startswith("https://polyhaven.com/a/"):
            raise ValueError("Documented Poly Haven source page required")
        color_space = "sRGB" if role == "base_color" else "Non-Color"
        if source.get("colorspace") != color_space:
            raise ValueError(f"Expected {color_space} source")
        width = source.get("physical_width_m")
        if not isinstance(width, (int, float)) or isinstance(width, bool) or not math.isfinite(width) or width <= 0:
            raise ValueError("Positive physical width required")
        relative = Path(source["relative_path"])
        if relative.is_absolute() or ".." in relative.parts:
            raise ValueError("Source escapes manifest directory")
        # A user-managed cache may be linked under masters/. Verify its actual
        # bytes against the pinned manifest rather than rejecting that alias.
        path = (manifest_path.parent / relative).resolve()
        if not path.is_file() or path.stat().st_size != source.get("bytes") or sha256(path) != source.get("sha256"):
            raise ValueError("Source hash/length mismatch")
        group = materials.setdefault(asset_id, {})
        if role in group:
            raise ValueError("Duplicate source role")
        group[role] = dict(source, resolved_path=str(path))
    for sources in materials.values():
        if set(sources) != set(ROLES) or len({s["physical_width_m"] for s in sources.values()}) != 1:
            raise ValueError("Incomplete or inconsistent source set")
        if sources["normal"].get("normal_convention") != "OpenGL +Y":
            raise ValueError("Explicit OpenGL +Y source required")
    if not materials:
        raise ValueError("No material source set")
    return materials


def stage(manifest_path: Path, output: Path, size: int = 1024, asset_id_only: str | None = None) -> dict:
    if size not in (128, 256, 512, 1024, 2048):
        raise ValueError("Unsupported runtime size")
    if output.exists():
        raise FileExistsError(output)
    materials = collect_materials(manifest_path)
    if asset_id_only:
        materials = {asset_id_only: materials[asset_id_only]}
    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = Path(tempfile.mkdtemp(prefix=".cc0-stage-", dir=output.parent))
    try:
        catalog = {"schema_version": 1, "provider": "Poly Haven", "license": "CC0-1.0", "license_url": "https://polyhaven.com/license",
            "source_manifest_sha256": sha256(manifest_path), "normal_convention": "OpenGL +Y", "materials": {}}
        for asset_id, sources in sorted(materials.items()):
            if asset_id_only is None:
                worker = temporary / (asset_id + "_worker")
                subprocess.run([sys.executable, str(Path(__file__).resolve()), "--manifest", str(manifest_path), "--output", str(worker), "--size", str(size), "--asset-id", asset_id], check=True)
                generated = json.loads((worker / "catalog.json").read_text())
                (worker / asset_id).rename(temporary / asset_id)
                catalog["materials"][asset_id] = generated["materials"][asset_id]
                shutil.rmtree(worker)
                continue
            normalized = temporary / (asset_id + "_normalized")
            normalized.mkdir()
            transforms = {role: normalize_source(Path(source["resolved_path"]), normalized / f"{role}.png", role, size) for role, source in sources.items()}
            albedo = sources["base_color"]
            args = WORKSHOP.parser().parse_args(["--albedo", str(normalized / "base_color.png"), "--normal-map", str(normalized / "normal.png"),
                "--roughness-map", str(normalized / "roughness.png"), "--output", str(temporary / asset_id), "--source", albedo["source_page"],
                "--license", "CC0-1.0", "--seam-width", "0", "--metallic", "0"])
            report = WORKSHOP.prepare(args)
            relief_path = temporary / asset_id / "terrain_relief.png"
            with Image.open(temporary / asset_id / "normal.png") as normal, Image.open(temporary / asset_id / "orm.png") as orm:
                Image.merge("RGB", (normal.getchannel("R"), normal.getchannel("G"), orm.getchannel("G"))).save(relief_path)
            report["files"]["terrain_relief"] = {"file": relief_path.name, "sha256": sha256(relief_path), "channels": ["normal_x", "normal_y", "roughness"]}
            report["source_assets"] = [{k: v for k, v in source.items() if k != "resolved_path"} for source in sources.values()]
            report.update(transforms=transforms, physical_width_m=albedo["physical_width_m"], originals_unchanged=all(sha256(Path(s["resolved_path"])) == s["sha256"] for s in sources.values()))
            if not report["originals_unchanged"]:
                raise RuntimeError("Original source changed")
            (temporary / asset_id / "manifest.json").write_text(json.dumps(report, indent=2) + "\n")
            catalog["materials"][asset_id] = {"path": asset_id, "physical_width_m": albedo["physical_width_m"], "resolution": size,
                "source_page": albedo["source_page"], "author": albedo.get("author", ""), "albedo": "albedo.png", "normal": "normal.png", "orm": "orm.png", "terrain_relief": "terrain_relief.png"}
            shutil.rmtree(normalized)
            print(f"CC0_MATERIAL_STAGED {asset_id} {size}px", flush=True)
        (temporary / "catalog.json").write_text(json.dumps(catalog, indent=2) + "\n")
        temporary.rename(output)
        return catalog
    finally:
        if temporary.exists():
            shutil.rmtree(temporary)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--size", type=int, default=1024)
    parser.add_argument("--asset-id")
    args = parser.parse_args()
    stage(args.manifest.resolve(), args.output.resolve(), args.size, args.asset_id)
