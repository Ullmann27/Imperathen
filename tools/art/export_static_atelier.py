#!/usr/bin/env python3
"""Make a static production GLB from an atelier export without rebaking it.

Camera/light components and their now-empty leaf nodes are removed. An optional
source-hash-bound layout patch translates explicitly named root mesh assemblies.
Mesh, material, accessor, image and BIN bytes are preserved. Named markers and
parent transforms survive. Animated, skinned and unknown scenes are rejected.
The original and an existing destination are never overwritten.
"""
from __future__ import annotations

import argparse
from copy import deepcopy
import hashlib
import json
import math
import os
from pathlib import Path
import struct
import tempfile
from typing import Any

from validate_visual_assets import (
    Inspection, InvalidAsset, SUPPORTED_REQUIRED_EXTENSIONS, read_glb, require,
)

LIGHT_EXTENSION = "KHR_lights_punctual"
SUPPORTED_EXTENSIONS = SUPPORTED_REQUIRED_EXTENSIONS | {LIGHT_EXTENSION}


def production_document(source: dict[str, Any]) -> tuple[dict[str, Any], dict[str, Any]]:
    """Strip studio components, preserving static scene hierarchy and markers."""
    doc = deepcopy(source)
    require(not doc.get("skins") and not doc.get("animations"),
            "This exporter is for static assets; skin/animation indices must not be rewritten")
    used = doc.get("extensionsUsed", [])
    required = doc.get("extensionsRequired", [])
    require(isinstance(used, list) and isinstance(required, list)
            and all(isinstance(item, str) for item in used + required),
            "Malformed extension declarations")
    require(not (set(used) | set(required)) - SUPPORTED_EXTENSIONS,
            "Unknown extensions may contain node references; export with the original authoring tool")
    nodes = doc.get("nodes", [])
    scenes = doc.get("scenes", [])
    require(isinstance(nodes, list) and nodes and all(isinstance(n, dict) for n in nodes),
            "Static atelier requires a non-empty node array")
    require(isinstance(scenes, list) and scenes and all(isinstance(s, dict) for s in scenes),
            "Static atelier requires an explicit scene")
    removed: set[int] = set()
    camera_count = 0
    light_count = 0
    for i, node in enumerate(nodes):
        require("skin" not in node, f"nodes[{i}] references a skin")
        extensions = node.get("extensions", {})
        require(isinstance(extensions, dict), f"nodes[{i}].extensions must be an object")
        require(not set(extensions) - {LIGHT_EXTENSION},
                f"nodes[{i}] has an unsupported node extension")
        children = node.get("children", [])
        require(isinstance(children, list) and all(type(c) is int and 0 <= c < len(nodes) for c in children),
                f"nodes[{i}] has an invalid child reference")
        has_camera = "camera" in node
        has_light = LIGHT_EXTENSION in extensions
        camera_count += int(has_camera)
        light_count += int(has_light)
        node.pop("camera", None)
        extensions.pop(LIGHT_EXTENSION, None)
        if not extensions:
            node.pop("extensions", None)
        # Keep explicit markers and parents whose transforms affect children.
        extras = node.get("extras", {})
        studio_metadata_only = isinstance(extras, dict) and not set(extras) - {"hf_id"}
        if (has_camera or has_light) and "mesh" not in node and not children and studio_metadata_only:
            removed.add(i)
    remap = {old: new for new, old in enumerate(i for i in range(len(nodes)) if i not in removed)}
    require(remap, "Removing studio nodes would leave an empty scene")
    retained: list[dict[str, Any]] = []
    for i, node in enumerate(nodes):
        if i in removed:
            continue
        if "children" in node:
            children = [remap[c] for c in node["children"] if c in remap]
            if children:
                node["children"] = children
            else:
                node.pop("children")
        retained.append(node)
    for i, scene in enumerate(scenes):
        roots = scene.get("nodes", [])
        require(isinstance(roots, list) and all(type(n) is int and 0 <= n < len(nodes) for n in roots),
                f"scenes[{i}] has an invalid root reference")
        scene["nodes"] = [remap[n] for n in roots if n in remap]
    doc["nodes"] = retained
    doc.pop("cameras", None)
    root_extensions = doc.get("extensions", {})
    require(isinstance(root_extensions, dict), "Root extensions must be an object")
    require(not set(root_extensions) - {LIGHT_EXTENSION},
            "Unsupported root extension may reference a removed node")
    root_extensions.pop(LIGHT_EXTENSION, None)
    if not root_extensions:
        doc.pop("extensions", None)
    for key in ("extensionsUsed", "extensionsRequired"):
        values = [value for value in doc.get(key, []) if value != LIGHT_EXTENSION]
        if values:
            doc[key] = values
        else:
            doc.pop(key, None)
    receipt = {"removed_camera_components": camera_count,
               "removed_light_components": light_count,
               "removed_nodes": [{"index": i, "name": source["nodes"][i].get("name", "")}
                                 for i in sorted(removed)],
               "retained_nodes": len(retained),
               "preserved_meshes": len(doc.get("meshes", []))}
    return doc, receipt


def encode_glb(doc: dict[str, Any], binary: bytes) -> bytes:
    encoded = json.dumps(doc, ensure_ascii=False, separators=(",", ":"), allow_nan=False).encode("utf-8")
    encoded += b" " * (-len(encoded) % 4)
    require(len(binary) % 4 == 0, "Input BIN chunk is not aligned")
    chunks = struct.pack("<I4s", len(encoded), b"JSON") + encoded
    if binary:
        chunks += struct.pack("<I4s", len(binary), b"BIN\x00") + binary
    return struct.pack("<4sII", b"glTF", 2, 12 + len(chunks)) + chunks


def apply_layout(doc: dict[str, Any], patch: dict[str, Any], source_sha256: str) -> list[dict[str, Any]]:
    """Apply explicit translations only to root meshes of this exact source."""
    require(patch.get("source_sha256") == source_sha256, "Layout patch source SHA-256 mismatch")
    entries = patch.get("translations")
    require(isinstance(entries, list) and entries, "Layout patch requires explicit translations")
    nodes = doc["nodes"]
    by_name: dict[str, list[int]] = {}
    for i, node in enumerate(nodes):
        by_name.setdefault(node.get("name", ""), []).append(i)
    roots = set(doc["scenes"][doc.get("scene", 0)].get("nodes", []))
    children = {child for node in nodes for child in node.get("children", [])}
    staged: list[tuple[int, list[float], dict[str, Any]]] = []
    seen: set[str] = set()
    for entry in entries:
        require(isinstance(entry, dict), "Translation must be an object")
        name = entry.get("node")
        require(isinstance(name, str) and name not in seen and len(by_name.get(name, [])) == 1,
                f"Missing, duplicated or repeated layout node: {name}")
        seen.add(name)
        i = by_name[name][0]
        node = nodes[i]
        require(i in roots and i not in children and "mesh" in node and "matrix" not in node,
                f"Layout target must be a root mesh with TRS: {name}")
        delta = entry.get("delta_m_gltf")
        require(isinstance(delta, list) and len(delta) == 3
                and all(type(v) in (int, float) and math.isfinite(v) for v in delta),
                f"Layout offset must be three finite meter values: {name}")
        previous = node.get("translation", [0, 0, 0])
        require(isinstance(previous, list) and len(previous) == 3
                and all(type(v) in (int, float) and math.isfinite(v) for v in previous),
                f"Invalid original translation: {name}")
        updated = [previous[axis] + delta[axis] for axis in range(3)]
        require(all(math.isfinite(v) for v in updated), f"Non-finite result: {name}")
        staged.append((i, updated, {"node": name, "from_m_gltf": previous.copy(),
                                    "to_m_gltf": updated.copy(), "delta_m_gltf": delta.copy()}))
    for i, updated, _ in staged:
        nodes[i]["translation"] = updated
    return [receipt for _, _, receipt in staged]


def write_new(path: Path, data: bytes) -> None:
    """Publish completely written bytes exclusively, including racing writers."""
    path.parent.mkdir(parents=True, exist_ok=True)
    descriptor, temp_name = tempfile.mkstemp(prefix=".atelier-", dir=path.parent)
    temporary = Path(temp_name)
    try:
        with os.fdopen(descriptor, "wb") as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
        os.link(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def export_asset(source: Path, output: Path, layout_patch: dict[str, Any] | None = None) -> dict[str, Any]:
    source, output = source.resolve(), output.absolute()
    require(source != output.resolve(), "Source and destination must differ")
    if output.exists() or output.is_symlink():
        raise FileExistsError(output)
    raw = source.read_bytes()
    doc, binary, warnings = read_glb(raw)
    require(not warnings, "Unknown GLB chunks must be retained by the original authoring tool")
    production, receipt = production_document(doc)
    source_hash = hashlib.sha256(raw).hexdigest()
    layout_changes = apply_layout(production, layout_patch, source_hash) if layout_patch is not None else []
    exported = encode_glb(production, binary)
    checked_doc, checked_binary, checked_warnings = read_glb(exported)
    inspection = Inspection(checked_doc, checked_binary, checked_warnings).run()
    require(checked_binary == binary, "Binary payload changed")
    for key in ("meshes", "accessors", "bufferViews", "buffers", "images", "materials", "textures", "samplers"):
        require(production.get(key) == doc.get(key), f"Unexpected change to {key}")
    require(source.read_bytes() == raw, "Source changed during export")
    write_new(output, exported)
    return {"schema_version": 1, "source_name": source.name, "output_name": output.name,
            "source_sha256": source_hash,
            "output_sha256": hashlib.sha256(exported).hexdigest(),
            "binary_sha256": hashlib.sha256(binary).hexdigest(),
            "binary_payload_unchanged": True, "source_bytes": len(raw), "output_bytes": len(exported),
            **receipt, "layout_changes": layout_changes, "static_inspection": inspection, "warnings": checked_warnings,
            "godot_acceptance": "NOT_PERFORMED", "visual_acceptance": "NOT_PERFORMED",
            "device_acceptance": "NOT_PERFORMED"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--layout-patch", type=Path, help="Explicit translations bound to the exact original GLB SHA-256")
    args = parser.parse_args()
    if args.report.exists() or args.report.is_symlink():
        parser.error("Report already exists")
    try:
        require(args.report.resolve() not in (args.source.resolve(), args.output.resolve()),
                "Report must not overwrite the input or output")
        layout_patch = json.loads(args.layout_patch.read_text(encoding="utf-8")) if args.layout_patch else None
        require(layout_patch is None or isinstance(layout_patch, dict), "Layout patch must be an object")
        report = export_asset(args.source, args.output, layout_patch)
        write_new(args.report, (json.dumps(report, ensure_ascii=False, indent=2, allow_nan=False) + "\n").encode("utf-8"))
    except (InvalidAsset, OSError, ValueError) as exc:
        parser.exit(1, f"ATELIER_EXPORT_FAILED: {exc}\n")
    print(f"ATELIER_EXPORT_PASS {args.output.name}: {report['preserved_meshes']} unchanged meshes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
