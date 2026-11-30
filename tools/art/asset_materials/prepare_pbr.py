#!/usr/bin/env python3
"""Prepare opaque, tileable PBR source maps; never overwrite existing assets."""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import math
from pathlib import Path
import shutil
import tempfile

import numpy as np
from PIL import Image, ImageCms


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_map(path: Path, color: bool) -> np.ndarray:
    with Image.open(path) as im:
        w, h = im.size
        if w != h or w not in (128, 256, 512, 1024, 2048):
            raise ValueError(f"{path.name}: expected square 128–2048 power-of-two image")
        if im.mode not in ("RGB", "RGBA", "L", "LA"):
            raise ValueError(f"{path.name}: unsupported mode {im.mode}; supply 8-bit RGB or grayscale")
        if "A" in im.getbands() and im.getchannel("A").getextrema() != (255, 255):
            raise ValueError(f"{path.name}: transparency is not supported by this opaque pipeline")
        icc = im.info.get("icc_profile")
        if color:
            rgb = im.convert("RGB")
            if icc:
                rgb = ImageCms.profileToProfile(rgb, ImageCms.ImageCmsProfile(io.BytesIO(icc)), ImageCms.createProfile("sRGB"), outputMode="RGB")
            a = np.asarray(rgb, dtype=np.float32) / 255.0
            return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)
        a = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
        if np.any(a[:, :, 0] != a[:, :, 1]) or np.any(a[:, :, 1] != a[:, :, 2]):
            raise ValueError(f"{path.name}: data map must be grayscale, not a color image")
        return a[:, :, 0].copy()


def blend_seams(a: np.ndarray, width: int) -> np.ndarray:
    """Match opposite boundary pixels; retain all pixels outside the seam bands."""
    out = a.copy()
    if width == 0:
        return out
    if not 2 <= width <= min(a.shape[:2]) // 4:
        raise ValueError("seam width must be zero or 2..size/4")
    for axis in (0, 1):
        b = np.moveaxis(out, axis, 0)
        for k in range(width):
            t = k / (width - 1)
            weight = 1.0 - t * t * (3.0 - 2.0 * t)
            left, right = b[k].copy(), b[-1-k].copy()
            mean = (left + right) * 0.5
            if k == 0:
                b[k] = b[-1-k] = mean
            else:
                b[k] = left + (mean - left) * weight
                b[-1-k] = right + (mean - right) * weight
    return out


def normal_map(height: np.ndarray, relief: float) -> np.ndarray:
    """Periodic tangent-space normal; OpenGL +Y; relief relative to tile width."""
    n = height.shape[0]
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * (0.5 * n * relief)
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * (0.5 * n * relief)
    v = np.stack((-dx, dy, np.ones_like(dx)), axis=2)
    v /= np.linalg.norm(v, axis=2, keepdims=True)
    return v * 0.5 + 0.5


def read_normal_map(path: Path, convention: str = "opengl") -> np.ndarray:
    """Read an authored tangent normal as data, without an sRGB conversion."""
    with Image.open(path) as im:
        w, h = im.size
        if w != h or w not in (128, 256, 512, 1024, 2048):
            raise ValueError(f"{path.name}: expected square 128–2048 power-of-two image")
        if im.mode not in ("RGB", "RGBA"):
            raise ValueError(f"{path.name}: tangent normals require RGB or opaque RGBA")
        if "A" in im.getbands() and im.getchannel("A").getextrema() != (255, 255):
            raise ValueError(f"{path.name}: transparency is not supported")
        vector = np.asarray(im.convert("RGB"), dtype=np.float32) / 127.5 - 1.0
    if convention not in ("opengl", "directx"):
        raise ValueError("normal convention must be opengl or directx")
    if convention == "directx":
        vector[:, :, 1] *= -1.0
    length = np.linalg.norm(vector, axis=2, keepdims=True)
    if np.any(length < .9) or np.any(length > 1.1) or np.any(vector[:, :, 2] < -.02):
        raise ValueError(f"{path.name}: invalid tangent-space unit vectors")
    return vector / length


def pack_orm(ao: np.ndarray, roughness: np.ndarray, metallic: np.ndarray) -> np.ndarray:
    """Pack already linear scalar maps without modifying albedo or baking AO twice."""
    maps = (ao, roughness, metallic)
    if ao.ndim != 2 or any(a.shape != ao.shape for a in maps):
        raise ValueError("ORM maps require matching two-dimensional shapes")
    if any(not np.all(np.isfinite(a)) or np.any(a < 0) or np.any(a > 1) for a in maps):
        raise ValueError("ORM channels must contain finite values in [0,1]")
    return np.stack(maps, axis=2)


def write_png(path: Path, a: np.ndarray) -> None:
    if not np.all(np.isfinite(a)):
        raise ValueError("nonfinite texture values")
    Image.fromarray(np.rint(np.clip(a, 0, 1) * 255).astype(np.uint8)).save(path, format="PNG")


def bounded(value: float, name: str, high: float = 1.0) -> float:
    if not math.isfinite(value) or not 0 <= value <= high:
        raise ValueError(f"{name} must be in [0,{high}]")
    return value


def prepare(args: argparse.Namespace) -> dict:
    if args.output.exists():
        raise FileExistsError(f"Output already exists: {args.output}")
    rough = bounded(args.roughness, "roughness")
    metal = bounded(args.metallic, "metallic")
    relief = bounded(args.relief, "relief", .1)
    if not args.source.strip() or not args.license.strip():
        raise ValueError("source and license are required provenance")
    if args.height and args.infer_relief:
        raise ValueError("height and infer-relief are mutually exclusive")
    if args.roughness_map and args.infer_roughness:
        raise ValueError("roughness-map and infer-roughness are mutually exclusive")
    supplied_normal = getattr(args, "normal_map", None)
    normal_convention = getattr(args, "normal_convention", "opengl")
    if supplied_normal and (args.height or args.infer_relief):
        raise ValueError("normal-map cannot be combined with height or infer-relief")
    paths = {"albedo": args.albedo, "height": args.height, "normal": supplied_normal,
             "ao": args.ao, "roughness": args.roughness_map, "metallic": args.metallic_map}
    input_hashes = {k: digest(v) for k, v in paths.items() if v is not None}
    raw = read_map(args.albedo, True)
    shape = raw.shape[:2]
    albedo = blend_seams(raw, args.seam_width)
    luma = albedo @ np.array([.2126, .7152, .0722], dtype=np.float32)

    def data(path: Path | None, default: float) -> np.ndarray:
        if path is None:
            return np.full(shape, default, dtype=np.float32)
        a = read_map(path, False)
        if a.shape != shape:
            raise ValueError(f"{path.name}: dimensions differ from albedo")
        return blend_seams(a, args.seam_width)

    height = data(args.height, 0.0) if not args.infer_relief else luma
    r = data(args.roughness_map, rough)
    if args.infer_roughness:
        # Explicit heuristic, not a measured physical roughness map.
        r = np.clip(rough + .25 * (.5 - luma), .05, 1.0)
    orm = pack_orm(data(args.ao, 1.0), r, data(args.metallic_map, metal))
    if supplied_normal:
        vector = read_normal_map(supplied_normal, normal_convention)
        if vector.shape[:2] != shape:
            raise ValueError("normal-map dimensions differ from albedo")
        vector = blend_seams(vector, args.seam_width)
        lengths = np.linalg.norm(vector, axis=2, keepdims=True)
        if np.any(lengths < 1e-6):
            raise ValueError("opposed seam normals cannot be averaged safely")
        normal = vector / lengths * .5 + .5
    else:
        normal = normal_map(height, relief)
    srgb = np.where(albedo <= .0031308, albedo * 12.92, 1.055 * albedo ** (1 / 2.4) - .055)
    maps = {"albedo": srgb, "normal": normal, "orm": orm}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix=".pbr-", dir=args.output.parent))
    try:
        files = {}
        for name, a in maps.items():
            path = tmp / f"{name}.png"
            write_png(path, a)
            files[name] = {"file": path.name, "sha256": digest(path), "bytes": path.stat().st_size}
        if any(digest(v) != input_hashes[k] for k, v in paths.items() if v is not None):
            raise RuntimeError("An input changed during processing")
        report = {"version": 1, "source": args.source, "license": args.license, "input_sha256": input_hashes,
                  "resolution": list(shape), "seam_width": args.seam_width, "relief": relief,
                  "normal_source": "supplied_normal_map" if supplied_normal else "height_map" if args.height else "albedo_luma_heuristic" if args.infer_relief else "flat",
                  "normal_input_convention": normal_convention if supplied_normal else None,
                  "roughness_source": "map" if args.roughness_map else "albedo_heuristic" if args.infer_roughness else "constant",
                  "roughness_default": rough, "metallic_source": "map" if args.metallic_map else "constant", "metallic_default": metal,
                  "ao_source": "map" if args.ao else "neutral_white_not_baked", "orm_channels": ["AO", "roughness", "metallic"],
                  "normal_convention": "OpenGL +Y", "albedo_color_space": "sRGB", "data_color_space": "linear",
                  "edge_error_albedo_before": float(max(np.max(abs(raw[0]-raw[-1])), np.max(abs(raw[:,0]-raw[:,-1])))),
                  "edge_error_albedo_after": float(max(np.max(abs(albedo[0]-albedo[-1])), np.max(abs(albedo[:,0]-albedo[:,-1])))),
                  "visual_acceptance": "NOT_TESTED", "godot_acceptance": "NOT_TESTED", "files": files}
        (tmp / "manifest.json").write_text(json.dumps(report, indent=2, allow_nan=False) + "\n", encoding="utf-8")
        if args.output.exists():
            raise FileExistsError(args.output)
        tmp.rename(args.output)
        return report
    finally:
        if tmp.exists():
            shutil.rmtree(tmp)


def parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--albedo", required=True, type=Path)
    p.add_argument("--output", required=True, type=Path)
    p.add_argument("--source", required=True)
    p.add_argument("--license", required=True)
    for name in ("height", "ao", "roughness-map", "metallic-map", "normal-map"):
        p.add_argument(f"--{name}", type=Path)
    p.add_argument("--normal-convention", choices=("opengl", "directx"), default="opengl")
    p.add_argument("--roughness", type=float, default=.78)
    p.add_argument("--metallic", type=float, default=0.0)
    p.add_argument("--relief", type=float, default=.003)
    p.add_argument("--seam-width", type=int, default=16)
    p.add_argument("--infer-relief", action="store_true")
    p.add_argument("--infer-roughness", action="store_true")
    return p


if __name__ == "__main__":
    print(json.dumps(prepare(parser().parse_args()), indent=2, allow_nan=False))
