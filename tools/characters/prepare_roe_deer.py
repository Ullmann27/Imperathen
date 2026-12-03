#!/usr/bin/env python3
"""Build a mobile doe GLB from the matching Meshy rig, idle, walk and run GLBs.

Usage: python tools/characters/prepare_roe_deer.py source_dir destination.glb
The source directory contains rig.glb, idle.glb, walking.glb and running.glb.
The output retains the original mesh, weights and poses; three clips share one skin.
"""
import argparse
import copy
import io
import json
import struct
from pathlib import Path

from PIL import Image


def read_glb(path):
    raw = path.read_bytes()
    magic, version, total, length, kind = struct.unpack_from("<4sIIII", raw)
    if (magic, version, total, kind) != (b"glTF", 2, len(raw), 0x4E4F534A):
        raise ValueError(f"Invalid GLB: {path.name}")
    doc = json.loads(raw[20:20 + length])
    return doc, raw[28 + length:]


def view_bytes(doc, binary, index):
    view = doc["bufferViews"][index]
    offset = view.get("byteOffset", 0)
    return binary[offset:offset + view["byteLength"]]


def append_view(doc, binary, description, data):
    binary.extend(b"\0" * (-len(binary) % 4))
    view = dict(description, buffer=0, byteOffset=len(binary), byteLength=len(data))
    binary.extend(data)
    doc["bufferViews"].append(view)
    return len(doc["bufferViews"]) - 1


def build(source, destination):
    doc, original = read_glb(source / "rig.glb")
    binary = bytearray()
    textures = {im["bufferView"]: im for im in doc["images"]}
    views, doc["bufferViews"] = doc["bufferViews"], []
    for index, view in enumerate(views):
        offset = view.get("byteOffset", 0)
        data = original[offset:offset + view["byteLength"]]
        if index in textures:
            image = Image.open(io.BytesIO(data))
            image.thumbnail((1024, 1024), Image.Resampling.LANCZOS)
            encoded = io.BytesIO()
            image.convert("RGB").save(encoded, "JPEG", quality=90, subsampling=0)
            textures[index]["mimeType"] = "image/jpeg"
            data = encoded.getvalue()
        append_view(doc, binary, view, data)
    doc["animations"] = []
    for filename, name in [("idle", "Idle"), ("walking", "Walk"), ("running", "Run")]:
        clip, payload = read_glb(source / (filename + ".glb"))
        if clip["nodes"] != doc["nodes"] or clip["skins"] != doc["skins"]:
            raise ValueError(f"Rig mismatch in {filename}")
        [action] = clip["animations"]
        action = copy.deepcopy(action)
        action["name"] = name
        remapped = {}
        for sampler in action["samplers"]:
            for key in ["input", "output"]:
                index = sampler[key]
                if index not in remapped:
                    accessor = dict(clip["accessors"][index])
                    view_index = accessor["bufferView"]
                    accessor["bufferView"] = append_view(doc, binary, clip["bufferViews"][view_index],
                                                        view_bytes(clip, payload, view_index))
                    remapped[index] = len(doc["accessors"])
                    doc["accessors"].append(accessor)
                sampler[key] = remapped[index]
        doc["animations"].append(action)
    doc["buffers"] = [{"byteLength": len(binary)}]
    binary.extend(b"\0" * (-len(binary) % 4))
    text = json.dumps(doc, separators=(",", ":"), allow_nan=False).encode()
    text += b" " * (-len(text) % 4)
    output = struct.pack("<4sIIII", b"glTF", 2, 28 + len(text) + len(binary), len(text), 0x4E4F534A)
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(output + text + struct.pack("<II", len(binary), 0x004E4942) + binary)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    build(args.source, args.destination)
