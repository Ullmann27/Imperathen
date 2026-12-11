#!/usr/bin/env python3
"""Offline source review; never edits gameplay or approves provider motion."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import sys

MAX_BYTES = 16 * 1024 * 1024
SAFE_ID = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,127}")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def read(path):
    require(path.is_file() and not path.is_symlink(), "Expected regular input file")
    with path.open("rb") as stream:
        raw = stream.read(MAX_BYTES + 1)
    require(0 < len(raw) <= MAX_BYTES, "Input outside size limit")
    return raw


def unique(pairs):
    out = {}
    for key, value in pairs:
        require(key not in out, "Duplicate JSON key")
        out[key] = value
    return out


def invalid_number(value):
    raise ValueError("Invalid JSON number: " + value)


def decode(raw):
    return json.loads(raw.decode("utf-8-sig"), object_pairs_hook=unique,
                      parse_constant=invalid_number)


# These are explicit schemas emitted by our FDX/source preparation, not
# provider object IDs or native Generic Engine packages. A custom articy
# ruleset is otherwise left uninterpreted until its provenance is reviewed.
ARTICY_IMPORT_SOURCE_SCHEMAS = frozenset({
    "imperathen.author_source_articy_staging/v1",
    "imperathen.author_source_articy_staging_index/v1",
    "imperathen.character_source_voice/v1",
    "imperathen.source_dialogues/v1",
    "imperathen.source_bundle_integrity/v1",
    "imperathen.articy.fdx-combined/v1",
    "imperathen.authoring-production-index/v1",
    "imperathen.desktop-source-preflight/v1",
    "imperathen.desktop-workspace/v1",
    "imperathen.desktop-export-transfer/v1",
})


def require_articy_export_member(name):
    require(Path(name).suffix.casefold() not in {".fdx", ".docx"},
            "FDX/DOCX authoring import source is not an articy Generic Engine export")


def require_articy_export_json(doc):
    if isinstance(doc, dict):
        schema = doc.get("schema")
        require(not (isinstance(schema, str) and schema in ARTICY_IMPORT_SOURCE_SCHEMAS)
                and doc.get("source_only") is not True
                and doc.get("native_articy_project") is not False
                and doc.get("articy_native_project_created") is not False
                and doc.get("nature") != "authoring_reference_not_a_native_articy_project",
                "Prepared authoring import source is not an articy Generic Engine export")


def stable_id(value):
    require(isinstance(value, str) and SAFE_ID.fullmatch(value), "Invalid stable ID")
    return value


def inventory(band_dir):
    """Record actual runtime indices separately from optional paths and choices."""
    index_raw = read(band_dir / "index.json")
    index = decode(index_raw)
    require(index.get("schema_version") == 1, "Unsupported index schema")
    order = index["order"]
    require(isinstance(order, list) and order and len(order) == len(set(order)),
            "Invalid mission order")
    entries, files, indexed = [], {"index.json": sha(index_raw)}, []
    keys = set()

    def add(mission, kind, step_id, step, save_index=None):
        stable_id(step_id)
        key = f"{mission}/{kind}/{step_id}"
        require(key not in keys, "Duplicate target: " + key)
        keys.add(key)
        options = [stable_id(o["id"]) for o in step.get("options", [])]
        require(len(options) == len(set(options)), "Duplicate choice ID: " + key)
        entries.append({"key": key, "save_index": save_index, "choices": options})

    for mission in order:
        stable_id(mission)
        filename = mission + ".json"
        raw = read(band_dir / filename)
        files[filename] = sha(raw)
        doc = decode(raw)
        require(doc.get("schema_version") == 1 and doc.get("mission") == mission,
                "Mission/index identity mismatch")
        for step in doc.get("steps", []):
            step_id = stable_id(step["id"])
            require(step_id not in indexed, "Duplicate save-indexed ID: " + step_id)
            add(mission, "step", step_id, step, len(indexed))
            indexed.append(step_id)
        for step in doc.get("bridges", []):
            add(mission, "bridge", step["id"], step)
        for step_id, step in doc.get("slice", {}).get("steps", {}).items():
            add(mission, "slice", step_id, step)
    return {"schema": "imperathen.authoring-targets/v1", "mission_order": order,
            "indexed_steps": indexed, "targets": entries, "files_sha256": files,
            "save_order_sha256": sha(json.dumps(indexed, separators=(",", ":")).encode())}


def pointer(doc, path):
    require(isinstance(path, str) and path.startswith("/"), "Use explicit JSON pointer")
    for token in path[1:].split("/"):
        require(not re.search(r"~(?![01])", token), "Invalid pointer escape")
        token = token.replace("~1", "/").replace("~0", "~")
        if isinstance(doc, list):
            require(re.fullmatch(r"0|[1-9][0-9]*", token) is not None, "Invalid array pointer")
            doc = doc[int(token)]
        else:
            require(isinstance(doc, dict), "Pointer traverses scalar")
            doc = doc[token]
    return doc


def review_mapping(source, mapping, targets):
    """Verify explicit IDs in one real exported JSON package; never execute conditions."""
    doc = decode(source)
    require_articy_export_json(doc)
    require(mapping.get("source_sha256") == sha(source), "Wrong export bytes")
    require(mapping.get("save_order_sha256") == targets["save_order_sha256"], "Save order changed")
    require(mapping.get("target_files_sha256") == targets["files_sha256"], "Target bytes changed")
    available = {x["key"]: x for x in targets["targets"]}
    seen_source, seen_target, approved = set(), set(), []
    for entry in mapping["bindings"]:
        source_id = entry["source_id"]
        require(isinstance(source_id, str) and source_id.strip() and len(source_id) <= 256,
                "Invalid source object ID")
        require(pointer(doc, entry["id_pointer"]) == source_id, "Source ID does not match export")
        target = entry["target"]
        require(target in available, "Unknown gameplay target")
        require(source_id not in seen_source and target not in seen_target, "Ambiguous duplicate binding")
        seen_source.add(source_id)
        seen_target.add(target)
        approved.append({"source_id": source_id, "target": target,
                         "save_index": available[target]["save_index"]})
    require(approved, "No explicit bindings")
    return {"schema": "imperathen.authoring-mapping-review/v1", "source_sha256": sha(source),
            "save_order_sha256": targets["save_order_sha256"], "verified_bindings": approved,
            "unmapped_target_count": len(available) - len(seen_target),
            "conditions_verified": False, "connections_verified": False,
            "provider_provenance_verified": False, "runtime_approved": False}


def review_bvh(raw, meters_per_unit):
    """Inspect full BVH samples, not a header or provider preview."""
    require(math.isfinite(meters_per_unit) and 0 < meters_per_unit <= 10, "Explicit unit scale required")
    text = raw.decode("utf-8-sig")
    parts = re.split(r"(?m)^\s*MOTION\s*$", text)
    require(len(parts) == 2, "Expected one MOTION section")
    tokens = iter(re.findall(r"[^\s{}]+|[{}]", parts[0]))
    bones, names, channels = [], set(), []

    def take(expected=None):
        value = next(tokens, None)
        require(value is not None and (expected is None or value == expected), "Invalid BVH hierarchy")
        return value

    def finite(value):
        x = float(value)
        require(math.isfinite(x) and abs(x) <= 1e8, "Invalid BVH number")
        return x

    def joint(kind, parent, depth):
        require(depth <= 64 and len(bones) < 256, "BVH skeleton exceeds bounds")
        name = take()
        require(name not in names and name not in ("{", "}"), "Duplicate/invalid bone name")
        names.add(name)
        take("{")
        take("OFFSET")
        offset = [finite(take()) for _ in range(3)]
        take("CHANNELS")
        count = int(take())
        require(0 <= count <= 6, "Invalid channel count")
        axes = [take() for _ in range(count)]
        allowed = {axis + suffix for axis in "XYZ" for suffix in ("position", "rotation")}
        require(set(axes) <= allowed and len(set(axes)) == count, "Invalid/duplicate channels")
        index = len(bones)
        bones.append({"name": name, "parent": parent, "offset_m": [x * meters_per_unit for x in offset],
                      "channels": axes, "end_sites": []})
        channels.extend((index, axis) for axis in axes)
        while True:
            token = take()
            if token == "}":
                break
            if token == "JOINT":
                joint(token, index, depth + 1)
            elif token == "End":
                take("Site")
                take("{")
                take("OFFSET")
                bones[index]["end_sites"].append([finite(take()) * meters_per_unit for _ in range(3)])
                take("}")
            else:
                raise ValueError("Unexpected BVH hierarchy token")

    take("HIERARCHY")
    take("ROOT")
    joint("ROOT", None, 0)
    require(next(tokens, None) is None and channels, "Invalid hierarchy/channel inventory")
    lines = [line.strip() for line in parts[1].splitlines() if line.strip()]
    require(len(lines) >= 3, "Missing frame data")
    m1 = re.fullmatch(r"Frames:\s*([0-9]+)", lines[0])
    m2 = re.fullmatch(r"Frame Time:\s*(\S+)", lines[1])
    require(m1 and m2, "Invalid frame metadata")
    frames, dt = int(m1[1]), finite(m2[1])
    require(2 <= frames <= 20000 and 0.0001 <= dt <= 1 and len(lines) == frames + 2,
            "Frame count or time mismatch")
    require(frames * len(channels) <= 4_000_000, "Too many motion values")
    low = [math.inf] * len(channels)
    high = [-math.inf] * len(channels)
    first, prev, root_path = None, None, 0.0
    root_axes = {axis[0]: i for i, (bone, axis) in enumerate(channels)
                 if bone == 0 and axis.endswith("position")}
    require(set(root_axes) == set("XYZ"), "Root must have XYZ position channels")
    for line in lines[2:]:
        values = [finite(x) for x in line.split()]
        require(len(values) == len(channels), "Frame channel count mismatch")
        for i, x in enumerate(values):
            low[i], high[i] = min(low[i], x), max(high[i], x)
        pos = [values[root_axes[a]] * meters_per_unit for a in "XYZ"]
        if first is None:
            first = pos
        if prev is not None:
            root_path += math.dist(prev, pos)
        prev = pos
    ranges = [{"bone": bones[bone]["name"], "channel": axis,
               "min": lo, "max": hi} for (bone, axis), lo, hi in zip(channels, low, high)]
    animated_rotation = sum(x["channel"].endswith("rotation") and x["max"] - x["min"] > 1e-4 for x in ranges)
    require(animated_rotation > 0, "No varying skeletal rotation channels")
    return {"schema": "imperathen.bvh-source-review/v1", "source_sha256": sha(raw),
            "meters_per_unit": meters_per_unit, "frames": frames, "frame_time_s": dt,
            "sample_span_s": (frames - 1) * dt, "fps": 1 / dt, "bones": bones,
            "channel_ranges_source_units": ranges, "varying_rotation_channels": animated_rotation,
            "root_path_m": root_path, "root_displacement_m": math.dist(first, prev),
            "provider_provenance_verified": False, "foot_contacts_verified": False,
            "retargeted": False, "runtime_approved": False}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest="command", required=True)
    inv = sub.add_parser("inventory")
    inv.add_argument("--band-dir", type=Path, required=True)
    mp = sub.add_parser("mapping")
    mp.add_argument("--band-dir", type=Path, required=True)
    mp.add_argument("--source", type=Path, required=True)
    mp.add_argument("--mapping", type=Path, required=True)
    bv = sub.add_parser("bvh")
    bv.add_argument("--source", type=Path, required=True)
    bv.add_argument("--meters-per-unit", type=float, required=True)
    for parser in (inv, mp, bv):
        parser.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    try:
        if args.command == "inventory":
            report = inventory(args.band_dir)
        elif args.command == "mapping":
            report = review_mapping(read(args.source), decode(read(args.mapping)), inventory(args.band_dir))
        else:
            report = review_bvh(read(args.source), args.meters_per_unit)
        prototype = Path(__file__).resolve().parents[2] / "prototype"
        require(not args.output.resolve().is_relative_to(prototype), "No output inside gameplay project")
        with args.output.open("x", encoding="utf-8") as stream:
            json.dump(report, stream, indent=2, ensure_ascii=False, allow_nan=False)
            stream.write("\n")
    except (ValueError, KeyError, TypeError, IndexError, OSError, AttributeError) as error:
        print("AUTHORING_REVIEW_BLOCKED: " + str(error), file=sys.stderr)
        return 2
    print("AUTHORING_REVIEW_COMPLETE: source review only; runtime unchanged")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
