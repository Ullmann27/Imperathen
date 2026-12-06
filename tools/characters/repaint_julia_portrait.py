"""Transfer Meshy's same-surface repaint to Julia's existing skinned runtime tiers.

Only image payloads change. Compare the authenticated source UVs, vertices and
triangles before using its head region. Give separate input and output folders.
"""
import argparse
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import struct
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "art"))
from inspect_meshy_glb import _parse_glb

SOURCE = "c9b8706dfab6ece30eca8b0df4f12a25ae9b68c62a28859eb54dbe49c6c7d1b8"
REPAINT = "a1cb646c5bf40dd81adf348bdbe3f1d7db9c186ec1c818bfd4e203194da30f02"


def view(doc, data, index):
    item = doc["bufferViews"][index]
    start = item.get("byteOffset", 0)
    return data[start:start + item["byteLength"]]


def accessor(doc, data, index):
    a = doc["accessors"][index]
    dtype = {5123:"<u2", 5125:"<u4", 5126:"<f4"}[a["componentType"]]
    width = {"VEC3":3, "VEC2":2, "SCALAR":1}[a["type"]]
    return np.frombuffer(view(doc, data, a["bufferView"]), dtype, a["count"] * width, a.get("byteOffset", 0)).reshape(-1,width)


def images(doc, data):
    material = doc["materials"][0]
    pbr = material["pbrMetallicRoughness"]
    sources = [pbr["baseColorTexture"], pbr["metallicRoughnessTexture"], material["normalTexture"]]
    result = []
    for slot in sources:
        image = doc["images"][doc["textures"][slot["index"]]["source"]]
        result.append((image, Image.open(BytesIO(view(doc, data, image["bufferView"]))).convert("RGB")))
    return result


def head_mask(doc, data, size, start):
    mesh = doc["meshes"][0]["primitives"][0]
    pos = accessor(doc, data, mesh["attributes"]["POSITION"])
    uv = accessor(doc, data, mesh["attributes"]["TEXCOORD_0"])
    tris = accessor(doc, data, mesh["indices"]).reshape(-1,3)
    height = (pos[:,1]-pos[:,1].min()) / np.ptp(pos[:,1])
    mask = Image.new("L", size)
    draw = ImageDraw.Draw(mask)
    coords = np.rint(uv * (np.array(size)-1)).astype(int)
    weights = np.clip((height[tris].mean(axis=1)-start)/.045, 0, 1)
    for tri, value in zip(tris[weights>0], weights[weights>0]):
        draw.polygon(coords[tri].flatten().tolist(),fill=round(255*value))
    # Pad UV island borders before sampling lower-resolution mip levels.
    return mask.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1))


def paint(original, repaint, source, output):
    if source.resolve() == output.resolve():
        raise ValueError("Keep the original tier directory separate")
    for path, expected in [(original,SOURCE),(repaint,REPAINT)]:
        if sha256(path.read_bytes()).hexdigest() != expected:
            raise ValueError("Source receipt mismatch: "+path.name)
    doc, raw = _parse_glb(original)
    new, fresh = _parse_glb(repaint)
    for index in range(len(doc["accessors"])):
        if not np.array_equal(accessor(doc,raw,index),accessor(new,fresh,index)):
            raise ValueError("Repaint changed the original mapping")
    replacement = images(new,fresh)
    size = (4096,4096)
    head = head_mask(doc,raw,size,.85)
    upper_body = head_mask(doc,raw,size,.66)
    # Match the exposed neck down to the neckline without recolouring the tunic.
    base = np.asarray(images(doc,raw)[0][1].resize(size),dtype=np.int16)
    redness = np.clip((base[:,:,0] - base[:,:,1] - 5) * 10, 0, 255)
    warmth = np.clip((base[:,:,1] - base[:,:,2] - 2) * 14, 0, 255)
    skin = Image.fromarray(np.minimum(redness,warmth).astype("uint8")).filter(ImageFilter.GaussianBlur(2))
    mask = ImageChops.lighter(head,ImageChops.multiply(skin,upper_body))
    output.mkdir(parents=True,exist_ok=True)
    for tier, width in enumerate((4096,1024,512,256)):
        name = "story_julia_%d.glb" % tier
        obj, binary = _parse_glb(source / name)
        patches = {}
        for (dest,old),(_,recent) in zip(images(obj,binary),replacement):
            canvas = (width,width)
            base = old.resize(canvas,Image.Resampling.LANCZOS)
            merged = Image.composite(recent.resize(canvas,Image.Resampling.LANCZOS),base,mask.resize(canvas,Image.Resampling.LANCZOS))
            encoded = BytesIO()
            merged.save(encoded,"JPEG",quality=95,subsampling=0)
            patches[dest["bufferView"]] = encoded.getvalue()
            # A pre-existing extracted image wins over the embedded copy on reimport.
            # Deliver identical bytes through both Godot import paths.
            texture_name = Path(name).stem + "_" + dest["name"] + ".jpg"
            (output / texture_name).write_bytes(encoded.getvalue())
        packed = bytearray()
        for index, chunk in enumerate(obj["bufferViews"]):
            part = patches.get(index)
            if part is None:
                part = view(obj,binary,index)
            chunk["byteOffset"] = len(packed)
            chunk["byteLength"] = len(part)
            packed.extend(part)
            packed.extend(bytes(-len(packed)%4))
        obj["buffers"][0]["byteLength"] = len(packed)
        meta = json.dumps(obj,separators=(",",":")).encode()
        meta += b" " * (-len(meta)%4)
        contents = struct.pack("<I4s",len(meta),b"JSON")+meta+struct.pack("<I4s",len(packed),b"BIN\0")+packed
        (output/name).write_bytes(struct.pack("<4sII",b"glTF",2,len(contents)+12)+contents)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ["original","repaint","source","output"]:
        parser.add_argument(key,type=Path)
    paint(**vars(parser.parse_args()))
