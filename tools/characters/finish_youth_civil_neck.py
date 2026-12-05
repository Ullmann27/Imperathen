#!/usr/bin/env python3
"""Finish the neckline and repair the isolated brow atlas seam of the original civil youth.

Apply after outfit, arms, retarget and grounding. Only the head/neck region of
the first body primitive changes. Private input/output GLBs stay outside Git.
"""
from __future__ import annotations

from io import BytesIO

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

from build_youth_civil_outfit import Glb, rest_joints
from youth_civil_texture import rasterize_uv


def _png(glb, pixels):
    stream = BytesIO()
    Image.fromarray(pixels).save(stream, format="PNG", compress_level=6)
    return glb.append_view(stream.getvalue())


def _skin_pixels(glb, primitive, low, high):
    """Only the texels actually owned by this piece of the bound body."""
    doc = glb.d
    material = doc["materials"][primitive["material"]]["pbrMetallicRoughness"]
    image = doc["images"][doc["textures"][material["baseColorTexture"]["index"]]["source"]]
    atlas = np.asarray(Image.open(BytesIO(glb.view_bytes(image["bufferView"]))).convert("RGB"))
    uv = glb.read(primitive["attributes"]["TEXCOORD_0"])
    vertices = glb.read(primitive["attributes"]["POSITION"])
    faces = glb.read(primitive["indices"]).reshape(-1, 3)
    centres = vertices[faces].mean(axis=1)
    region = faces[(centres[:, 1] > low) & (centres[:, 1] < high) & (abs(centres[:, 0] - .015) < .105)]
    owner, weights = rasterize_uv(uv, region, atlas.shape[0])
    row, col = np.nonzero(owner >= 0)
    xyz = np.einsum("nk,nkj->nj", weights[row, col], vertices[region[owner[row, col]]])
    return atlas, image, xyz, row, col


def _neck_material(glb, primitive, centre, height):
    atlas, _, point, row, col = _skin_pixels(glb, primitive, 1.177, 1.301)
    colour = atlas[row, col].astype(float)
    red, green, blue = colour.T
    # Sample surviving neck skin on this very body. Exclude old linen,
    # shadow baked into the removed armour, and the boy's dark hair.
    skin = (red > 106) & (red > green*1.20) & (green > blue*1.08) & (red < green*1.58)
    delta = point[:, [0, 2]] - centre
    angle = np.arctan2(delta[:, 0], delta[:, 1])
    surface = np.c_[np.sin(angle)*.055, np.cos(angle)*.055, point[:, 1]]
    u, v = np.meshgrid(np.linspace(-np.pi, np.pi, 384), np.linspace(0, 1, 144))
    query = np.stack((np.sin(u)*.055, np.cos(u)*.055, height-v*.096), -1)
    nearest = cKDTree(surface[skin]).query(query.reshape(-1, 3), k=32)[1]
    pixels = np.median(colour[skin][nearest], axis=1).reshape(*u.shape, 3)
    pixels = gaussian_filter(pixels, (1.8, 2, 0), mode=("nearest", "wrap", "nearest"))
    doc = glb.d
    image = len(doc["images"])
    doc["images"].append({"name": "CivilYouthNeckSkin", "mimeType": "image/png",
                          "bufferView": _png(glb, pixels.astype("uint8"))})
    tex = len(doc["textures"])
    doc["textures"].append({"source": image})
    doc["materials"].append({"name": "CivilYouthNeckSkin", "doubleSided": True,
                             "pbrMetallicRoughness": {"baseColorTexture": {"index": tex},
                                                      "roughnessFactor": .65, "metallicFactor": 0}})
    return len(doc["materials"]) - 1


def _smooth(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)


def _brow(glb, primitive):
    """Heal one discontinuity in original albedo using adjacent forehead skin."""
    atlas, image, points, row, col = _skin_pixels(glb, primitive, 1.384, 1.435)
    x, y, z = points.T
    colours = atlas[row, col].astype(float)
    red, green, blue = colours.T
    face = (z > .105) & (abs(x-.015) < .065)
    skin = (face & (y >= 1.4165) & (y < 1.431) & (red > 125) & (green > 81) &
            (blue > 65) & (red > green*1.15) & (red < green*1.56) & (green > blue*1.07))
    sample = np.linspace(-.053, .083, 100)
    closest = cKDTree(x[skin, None]).query(sample[:, None], k=min(210, np.count_nonzero(skin)))[1]
    row_tone = gaussian_filter(np.median(colours[skin][closest], axis=1), (3, 0))
    tone = np.column_stack([np.interp(x, sample, component) for component in row_tone.T])
    bridge = np.exp(-((x-.017)/.016)**4)
    low = 1.399 - .008*bridge
    weight = (_smooth((y-low)/.004) * _smooth((1.418-y)/.004) *
              _smooth((.064-abs(x-.015))/.011) * _smooth((z-.105)/.009) *
              _smooth((red-71)/51) * _smooth((green-35)/34))[:, None]
    out = atlas.copy()
    out[row, col] = np.rint(colours*(1-weight) + tone*weight).clip(0, 255).astype("uint8")
    image.update(bufferView=_png(glb, out), mimeType="image/png")


def _four_influences(groups):
    by_bone = {}
    for joints, weights, share in groups:
        for joint, weight in zip(joints, weights):
            by_bone[int(joint)] = by_bone.get(int(joint), 0) + float(weight)*share
    greatest = sorted(by_bone.items(), key=lambda pair: -pair[1])[:4]
    greatest += [(0, 0)]*(4-len(greatest))
    joints, weights = zip(*greatest)
    return joints, np.array(weights)/sum(weights)


def _finish_skin(glb, primitive, wool, centre, cut, material):
    arrays = {key: glb.read(idx) for key, idx in primitive["attributes"].items()}
    vertex = arrays["POSITION"]
    face = glb.read(primitive["indices"]).reshape(-1, 3)
    targets = [glb.read(target["POSITION"]) for target in primitive.get("targets", [])]
    cloth = {key: glb.read(wool[key]) for key in ("POSITION", "JOINTS_0", "WEIGHTS_0")}
    tree = cKDTree(cloth["POSITION"])
    extra = {key: [] for key in arrays}
    morphs = [[] for _ in targets]
    texcoord, neck_faces = [], []
    centres = vertex[face].mean(1)
    local = (np.linalg.norm(centres[:, [0, 2]]-centre, axis=1) < .125) & (centres[:, 1] > 1.13)
    crossed = local & (vertex[face][:, :, 1].min(1) < cut)
    kept = face[~crossed].tolist()

    def seam_point(a, b, t, down):
        # The top is the exact intersection of a source triangle with the
        # undamaged neck. UV, weights and shape keys meet that triangle.
        p = (1-t)*vertex[a] + t*vertex[b]
        radial = p[[0, 2]] - centre
        radial /= np.linalg.norm(radial)
        p[[0, 2]] += radial*down**1.5*.019
        p[1] -= down*.096
        n = (1-t)*arrays["NORMAL"][a] + t*arrays["NORMAL"][b]
        n = n*(1-down) + np.array([radial[0], .05, radial[1]])*down
        near = tree.query(p)[1]
        joints, weights = _four_influences([
            (arrays["JOINTS_0"][a], arrays["WEIGHTS_0"][a], (1-t)*(1-down)),
            (arrays["JOINTS_0"][b], arrays["WEIGHTS_0"][b], t*(1-down)),
            (cloth["JOINTS_0"][near], cloth["WEIGHTS_0"][near], down)])
        extra["POSITION"].append(p)
        extra["NORMAL"].append(n/np.linalg.norm(n))
        extra["TEXCOORD_0"].append((1-t)*arrays["TEXCOORD_0"][a] + t*arrays["TEXCOORD_0"][b])
        extra["JOINTS_0"].append(joints)
        extra["WEIGHTS_0"].append(weights)
        texcoord.append(((np.arctan2(radial[0], radial[1])+np.pi)/(2*np.pi), down))
        for dest, target in zip(morphs, targets):
            dest.append(((1-t)*target[a]+t*target[b])*(1-down))
        return len(vertex) + len(texcoord) - 1

    for tri in face[crossed]:
        above = vertex[tri, 1] >= cut
        if not any(above):
            continue
        polygon, strip = [], {}
        for k in range(3):
            a, b = tri[k], tri[(k+1) % 3]
            if above[k]:
                polygon.append(int(a))
            if above[k] != above[(k+1) % 3]:
                t = (cut-vertex[a, 1])/(vertex[b, 1]-vertex[a, 1])
                chain = [seam_point(a, b, t, down) for down in (0, .3, .7, 1)]
                polygon.append(chain[0])
                strip[chain[0]] = chain
        kept.extend([polygon[0], polygon[i], polygon[i+1]] for i in range(1, len(polygon)-1))
        for a, b in zip(polygon, polygon[1:]+polygon[:1]):
            if a in strip and b in strip:
                r, s = strip[b], strip[a]
                # Unwrap the one panel crossing the UV seam at the nape.
                # Each chain belongs to this panel, so its neighbours keep
                # their original coordinates.
                if abs(texcoord[r[0]-len(vertex)][0] - texcoord[s[0]-len(vertex)][0]) > .5:
                    for n in r+s:
                        u, down = texcoord[n-len(vertex)]
                        if u < .5:
                            texcoord[n-len(vertex)] = (u+1, down)
                for i in range(len(r)-1):
                    neck_faces.extend([(r[i], s[i], s[i+1]), (r[i], s[i+1], r[i+1])])

    if len(neck_faces) < 12:
        raise ValueError("Original youth has no connected neck cross-section at this level")
    neck = {"mode": 4, "material": material, "attributes": {}}

    def replace(index, data, target):
        old = glb.d["accessors"][index]
        idx = glb.append(data, old["type"], old["componentType"], target, "min" in old)
        glb.d["accessors"][index] = glb.d["accessors"].pop(idx)

    for key, index in primitive["attributes"].items():
        original = glb.d["accessors"][index]
        data = texcoord if key == "TEXCOORD_0" else extra[key]
        neck["attributes"][key] = glb.append(data, original["type"], original["componentType"], 34962, key == "POSITION")
        replace(index, np.concatenate((arrays[key], extra[key])), 34962)
    if targets:
        neck["targets"] = []
        for original, values, added in zip(primitive["targets"], targets, morphs):
            neck["targets"].append({"POSITION": glb.append(added, "VEC3", 5126, 34962, True)})
            replace(original["POSITION"], np.concatenate((values, added)), 34962)
    replace(primitive["indices"], np.asarray(kept), 34963)
    neck["indices"] = glb.append(np.asarray(neck_faces)-len(vertex), "SCALAR", 5125, 34963, True)
    glb.d["meshes"][0]["primitives"].append(neck)


def finish_neck_and_brow(raw: bytes) -> bytes:
    glb = Glb(raw)
    if any(material.get("name") == "CivilYouthNeckSkin" for material in glb.d["materials"]):
        return raw
    if "imperathen_youth_head_front" not in glb.d["asset"].get("extras", {}):
        raise ValueError("Stage the frontal head on the original youth before fitting the collar")
    primitives = glb.d["meshes"][0]["primitives"]
    if len(primitives) != 4 or glb.d["materials"][primitives[1]["material"]]["name"] != "YouthCivilWool":
        raise ValueError("Expected the clothed original civil youth with its original arms")
    joints, _ = rest_joints(glb.d)
    centre = (joints["Head"]+joints["Neck"])[[0, 2]]/2
    height = joints["Head"][1]+.015
    material = _neck_material(glb, primitives[0], centre, height)
    _brow(glb, primitives[0])
    _finish_skin(glb, primitives[0], primitives[1]["attributes"], centre, height, material)
    glb.repack()
    return glb.encode()
