#!/usr/bin/env python3
"""Give a built story figure the face shapes the game already drives.

The game moves five glTF face shapes on every figure that has them
(prototype/scripts/visuals/facial_motion.gd): Blink_L, Blink_R, JawOpen,
Smile and BrowDown. Meshy delivers a still face. This tool finds the lids,
the mouth line, the mouth corners and the brows on the figure's own head and
writes the five shapes as offsets of the figure's own vertices. The surface
is only divided more finely along the lids and the lips, where a delivered
face has a handful of vertices per eye; its form, its texture and its skin
weights stay as delivered, and nothing of another face is used.

How the features are found: the head is drawn from the front with its own
texture, a face landmark model reads that picture, and every landmark is taken
back to the point of the surface it was drawn from.

Needs numpy, Pillow and mediapipe, and the public landmark model
"face_landmarker.task". The figures and everything drawn from them are
private and stay out of the public repository.

  python3 tools/characters/add_face_shapes.py --model face_landmarker.task \
      --glb story_julia_0.glb --out story_julia_0.glb --sheet julia_face.jpg
"""
from __future__ import annotations

import argparse
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SHAPES = ["Blink_L", "Blink_R", "JawOpen", "Smile", "BrowDown"]
SIZE = 1024

# Landmark numbers of the face mesh model. "Left" is the figure's own left.
EYES = {
    "L": {"upper": [362, 398, 384, 385, 386, 387, 388, 466, 263],
          "lower": [362, 382, 381, 380, 374, 373, 390, 249, 263]},
    "R": {"upper": [33, 246, 161, 160, 159, 158, 157, 173, 133],
          "lower": [33, 7, 163, 144, 145, 153, 154, 155, 133]},
}
BROWS = {"L": [336, 296, 334, 293, 300], "R": [107, 66, 105, 63, 70]}
MOUTH_LOWER = [61, 78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308, 291]
CORNERS = {"L": 291, "R": 61}
CHIN = 152
JAW_ANGLES = (172, 397)
FACE_SIDES = (234, 454)
NOSE_BRIDGE = 168
EYE_CENTRES = {"L": [362, 263], "R": [33, 133]}

# How far a full shape moves, at a distance of 63 mm between the eyes.
LID_CLOSES = 0.9          # share of the open eye the upper lid covers
# How far below the lower lid's landmark line a closed lid still reaches. 0 for
# the figures built on 03.12.2026; the boy's light eye showed its painted white
# under the closed lid as a bright crescent (10.12.2026): --lid-closes 1.0
# --lower-rim-mm 0.8 covers it.
LOWER_RIM_M = 0.0
JAW_TURN_DEG = 6.0        # the jaw's turn about its hinge; there is no mouth behind the lips to show
SMILE_OUT_M = 0.0025
SMILE_UP_M = 0.0035
BROW_DOWN_M = 0.003
# The surface is divided once within the first distance of lids and lips, again within the second.
FINE_MARGINS_M = (0.006, 0.004, 0.0025)
COMPONENTS = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    def __init__(self, path: Path):
        data = path.read_bytes()
        magic, version, _length = struct.unpack_from("<4sII", data, 0)
        if magic != b"glTF" or version != 2:
            raise SystemExit("%s is not a binary glTF 2 file" % path)
        offset, self.doc, self.bin = 12, None, bytearray()
        while offset < len(data):
            size, kind = struct.unpack_from("<I4s", data, offset)
            chunk = data[offset + 8:offset + 8 + size]
            if kind == b"JSON":
                self.doc = json.loads(chunk)
            elif kind == b"BIN\x00":
                self.bin = bytearray(chunk)
            offset += 8 + size

    def view(self, index: int) -> bytes:
        view = self.doc["bufferViews"][index]
        start = view.get("byteOffset", 0)
        return bytes(self.bin[start:start + view["byteLength"]])

    def read(self, index: int) -> np.ndarray:
        accessor = self.doc["accessors"][index]
        if "sparse" in accessor:
            raise SystemExit("sparse accessors are not read by this tool")
        view = self.doc["bufferViews"][accessor["bufferView"]]
        code = COMPONENTS[accessor["componentType"]]
        width = WIDTHS[accessor["type"]]
        item = np.dtype("<" + code).itemsize * width
        stride = view.get("byteStride", item)
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        count = accessor["count"]
        raw = np.frombuffer(bytes(self.bin[start:start + stride * (count - 1) + item]), dtype=np.uint8)
        if stride != item:
            rows = np.lib.stride_tricks.as_strided(raw, shape=(count, item), strides=(stride, 1))
            raw = np.ascontiguousarray(rows).reshape(-1)
        values = np.frombuffer(raw.tobytes(), dtype="<" + code).reshape(count, width).astype(np.float64)
        if accessor.get("normalized"):
            values /= float(np.iinfo(np.dtype(code)).max)
        return values

    def append(self, payload: bytes) -> int:
        while len(self.bin) % 4:
            self.bin.append(0)
        start = len(self.bin)
        self.bin.extend(payload)
        self.doc["bufferViews"].append({"buffer": 0, "byteOffset": start, "byteLength": len(payload)})
        return len(self.doc["bufferViews"]) - 1

    def store(self, values: np.ndarray, component: int, kind: str, bounds: bool = False, normalized: bool = False) -> int:
        packed = np.ascontiguousarray(values).astype("<" + COMPONENTS[component])
        view = self.append(packed.tobytes())
        accessor = {"bufferView": view, "componentType": component, "count": len(packed), "type": kind}
        if normalized:
            accessor["normalized"] = True
        if bounds:
            accessor["min"] = [float(v) for v in packed.reshape(len(packed), -1).min(axis=0)]
            accessor["max"] = [float(v) for v in packed.reshape(len(packed), -1).max(axis=0)]
        self.doc["accessors"].append(accessor)
        return len(self.doc["accessors"]) - 1

    def drop_unused(self) -> None:
        """Leaves out the data no accessor and no image points to any more."""
        primitives = [p for mesh in self.doc["meshes"] for p in mesh["primitives"]]
        used = set()
        for primitive in primitives:
            used.update(primitive["attributes"].values())
            if "indices" in primitive:
                used.add(primitive["indices"])
            for target in primitive.get("targets", []):
                used.update(target.values())
        for skin in self.doc.get("skins", []):
            if "inverseBindMatrices" in skin:
                used.add(skin["inverseBindMatrices"])
        for animation in self.doc.get("animations", []):
            for sampler in animation["samplers"]:
                used.update((sampler["input"], sampler["output"]))
        order = sorted(used)
        renumber = {old: new for new, old in enumerate(order)}
        self.doc["accessors"] = [self.doc["accessors"][old] for old in order]
        for primitive in primitives:
            primitive["attributes"] = {k: renumber[v] for k, v in primitive["attributes"].items()}
            if "indices" in primitive:
                primitive["indices"] = renumber[primitive["indices"]]
            for target in primitive.get("targets", []):
                for key in target:
                    target[key] = renumber[target[key]]
        for skin in self.doc.get("skins", []):
            if "inverseBindMatrices" in skin:
                skin["inverseBindMatrices"] = renumber[skin["inverseBindMatrices"]]
        for animation in self.doc.get("animations", []):
            for sampler in animation["samplers"]:
                sampler["input"], sampler["output"] = renumber[sampler["input"]], renumber[sampler["output"]]
        holders = [a for a in self.doc["accessors"] if "bufferView" in a] + \
                  [i for i in self.doc.get("images", []) if "bufferView" in i]
        kept, fresh, views = {}, bytearray(), []
        for holder in holders:
            old = holder["bufferView"]
            if old not in kept:
                view = dict(self.doc["bufferViews"][old])
                start = view.get("byteOffset", 0)
                while len(fresh) % 4:
                    fresh.append(0)
                view["byteOffset"] = len(fresh)
                fresh.extend(self.bin[start:start + view["byteLength"]])
                kept[old] = len(views)
                views.append(view)
            holder["bufferView"] = kept[old]
        self.doc["bufferViews"], self.bin = views, fresh

    def write(self, path: Path) -> None:
        self.drop_unused()
        while len(self.bin) % 4:
            self.bin.append(0)
        self.doc["buffers"][0]["byteLength"] = len(self.bin)
        text = json.dumps(self.doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        total = 12 + 8 + len(text) + 8 + len(self.bin)
        path.write_bytes(struct.pack("<4sII", b"glTF", 2, total) + struct.pack("<I4s", len(text), b"JSON") + text
                         + struct.pack("<I4s", len(self.bin), b"BIN\x00") + bytes(self.bin))


def head_joint(glb: Glb) -> np.ndarray:
    """Where the joint named Head sits in the space of the bound vertices."""
    for skin in glb.doc.get("skins", []):
        for slot, node in enumerate(skin["joints"]):
            if glb.doc["nodes"][node].get("name") == "Head":
                bind = glb.read(skin["inverseBindMatrices"])[slot].reshape(4, 4).T
                return np.linalg.inv(bind)[:3, 3]
    raise SystemExit("no joint named Head")


def body_mesh(glb: Glb) -> int:
    best, most = -1, 0
    for index, mesh in enumerate(glb.doc["meshes"]):
        count = sum(glb.doc["accessors"][p["attributes"]["POSITION"]]["count"] for p in mesh["primitives"])
        if count > most:
            best, most = index, count
    return best


def texture_of(glb: Glb, primitive: dict) -> np.ndarray | None:
    material = glb.doc["materials"][primitive["material"]] if "material" in primitive else {}
    info = material.get("pbrMetallicRoughness", {}).get("baseColorTexture")
    if info is None:
        return None
    image = glb.doc["images"][glb.doc["textures"][info["index"]]["source"]]
    if "bufferView" not in image:
        return None
    return np.asarray(Image.open(io.BytesIO(glb.view(image["bufferView"]))).convert("RGB"), dtype=np.float64)


def draw(parts: list, centre: np.ndarray, span: float, moved: list | None = None):
    """Front view of the head. Returns the picture and, per pixel, the surface point drawn there."""
    colour = np.full((SIZE, SIZE, 3), 128.0)
    depth = np.full((SIZE, SIZE), -np.inf)
    where = np.full((SIZE, SIZE, 3), np.nan)
    light = np.array([0.3, 0.4, 0.85]) / np.linalg.norm([0.3, 0.4, 0.85])
    for number, part in enumerate(parts):
        rest = part["positions"]
        shown = rest if moved is None else rest + moved[number]
        sx = ((shown[:, 0] - centre[0]) / span + 0.5) * SIZE
        sy = (0.5 - (shown[:, 1] - centre[1]) / span) * SIZE
        texture = part["texture"]
        for a, b, c in part["head_triangles"]:
            xs, ys = sx[[a, b, c]], sy[[a, b, c]]
            x0, x1 = int(max(np.floor(xs.min()), 0)), int(min(np.ceil(xs.max()), SIZE - 1))
            y0, y1 = int(max(np.floor(ys.min()), 0)), int(min(np.ceil(ys.max()), SIZE - 1))
            if x1 < x0 or y1 < y0:
                continue
            area = (xs[1] - xs[0]) * (ys[2] - ys[0]) - (xs[2] - xs[0]) * (ys[1] - ys[0])
            if abs(area) < 1e-9:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            w0 = ((xs[1] - gx) * (ys[2] - gy) - (xs[2] - gx) * (ys[1] - gy)) / area
            w1 = ((xs[2] - gx) * (ys[0] - gy) - (xs[0] - gx) * (ys[2] - gy)) / area
            w2 = 1.0 - w0 - w1
            inside = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
            if not inside.any():
                continue
            z = w0 * shown[a, 2] + w1 * shown[b, 2] + w2 * shown[c, 2]
            window = depth[y0:y1 + 1, x0:x1 + 1]
            closer = inside & (z > window)
            if not closer.any():
                continue
            window[closer] = z[closer]
            weights = np.stack([w0[closer], w1[closer], w2[closer]], axis=1)
            where[y0:y1 + 1, x0:x1 + 1][closer] = weights @ rest[[a, b, c]]
            normal = weights @ part["normals"][[a, b, c]]
            normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-9)
            shade = 0.55 + 0.45 * np.clip(normal @ light, 0.0, 1.0)
            if texture is None:
                tint = np.full((len(weights), 3), 190.0)
            else:
                uv = weights @ part["uvs"][[a, b, c]]
                tx = np.clip((uv[:, 0] % 1.0) * texture.shape[1], 0, texture.shape[1] - 1).astype(int)
                ty = np.clip((uv[:, 1] % 1.0) * texture.shape[0], 0, texture.shape[0] - 1).astype(int)
                tint = texture[ty, tx]
            colour[y0:y1 + 1, x0:x1 + 1][closer] = tint * shade[:, None]
    return np.clip(colour, 0, 255).astype(np.uint8), where


def landmarks_of(picture: np.ndarray, model: Path):
    import mediapipe as mp
    from mediapipe.tasks import python as tasks
    from mediapipe.tasks.python import vision
    options = vision.FaceLandmarkerOptions(base_options=tasks.BaseOptions(model_asset_path=str(model)), num_faces=1,
                                           min_face_detection_confidence=0.3)
    with vision.FaceLandmarker.create_from_options(options) as reader:
        found = reader.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(picture)))
    if not found.face_landmarks:
        return None
    return np.array([[p.x * SIZE, p.y * SIZE] for p in found.face_landmarks[0]])


def on_surface(pixels: np.ndarray, where: np.ndarray) -> np.ndarray:
    """The surface point under each landmark; the nearest drawn pixel if it fell beside the head."""
    drawn = np.argwhere(~np.isnan(where[:, :, 0]))
    points = np.zeros((len(pixels), 3))
    for index, (px, py) in enumerate(pixels):
        x, y = int(np.clip(px, 0, SIZE - 1)), int(np.clip(py, 0, SIZE - 1))
        if np.isnan(where[y, x, 0]):
            y, x = drawn[np.argmin((drawn[:, 0] - py) ** 2 + (drawn[:, 1] - px) ** 2)]
        points[index] = where[y, x]
    return points


def divide(part: dict, wanted: np.ndarray) -> int:
    """Divides the wanted triangles in four; their neighbours are divided along the shared edges, so no gap opens."""
    positions, triangles = part["positions"], part["triangles"]
    _, same = np.unique(np.round(positions, 6), axis=0, return_inverse=True)
    same = same.reshape(-1)

    def key(a: int, b: int):
        return (same[a], same[b]) if same[a] < same[b] else (same[b], same[a])

    marked = set()
    for a, b, c in triangles[wanted]:
        marked.update((key(a, b), key(b, c), key(c, a)))
    fresh, pairs, result = {}, [], []

    def middle(a: int, b: int) -> int:
        pair = (a, b) if a < b else (b, a)
        if pair not in fresh:
            fresh[pair] = len(positions) + len(pairs)
            pairs.append(pair)
        return fresh[pair]

    for a, b, c in triangles:
        split = [key(a, b) in marked, key(b, c) in marked, key(c, a) in marked]
        count = sum(split)
        if count == 0:
            result.append((a, b, c))
            continue
        # Turn the corners so that the divided edges come first.
        if count == 1:
            while not split[0]:
                a, b, c = b, c, a
                split = split[1:] + split[:1]
            m = middle(a, b)
            result += [(a, m, c), (m, b, c)]
        elif count == 2:
            while split[2]:
                a, b, c = b, c, a
                split = split[1:] + split[:1]
            m, n = middle(a, b), middle(b, c)
            result += [(m, b, n), (a, m, n), (a, n, c)]
        else:
            m, n, o = middle(a, b), middle(b, c), middle(c, a)
            result += [(a, m, o), (m, b, n), (o, n, c), (m, n, o)]
    if not pairs:
        return 0
    first, second = np.array(pairs).T
    for name, values in part["attributes"].items():
        if name == "JOINTS_0":
            continue
        between = 0.5 * (values[first] + values[second])
        if name in ("NORMAL", "TANGENT"):
            between[:, :3] /= np.maximum(np.linalg.norm(between[:, :3], axis=1, keepdims=True), 1e-9)
            if name == "TANGENT":
                between[:, 3] = values[first][:, 3]
        part["attributes"][name] = np.vstack([values, between])
    if "JOINTS_0" in part["attributes"]:
        joints, weights = part["attributes"]["JOINTS_0"], part["attributes"]["WEIGHTS_0"][:len(positions)]
        new_joints, new_weights = np.zeros((len(pairs), 4)), np.zeros((len(pairs), 4))
        for row, (a, b) in enumerate(pairs):
            share = {}
            for vertex in (a, b):
                for joint, weight in zip(joints[vertex], weights[vertex]):
                    if weight > 0.0:
                        share[int(joint)] = share.get(int(joint), 0.0) + 0.5 * weight
            strongest = sorted(share.items(), key=lambda item: -item[1])[:4]
            total = sum(weight for _, weight in strongest) or 1.0
            for slot, (joint, weight) in enumerate(strongest):
                new_joints[row, slot], new_weights[row, slot] = joint, weight / total
        part["attributes"]["JOINTS_0"] = np.vstack([joints, new_joints])
        part["attributes"]["WEIGHTS_0"] = np.vstack([weights, new_weights])
    part["positions"] = part["attributes"]["POSITION"]
    part["normals"] = part["attributes"]["NORMAL"]
    part["uvs"] = part["attributes"]["TEXCOORD_0"]
    part["triangles"] = np.array(result, dtype=int)
    return len(pairs)


def fine_zone(positions: np.ndarray, marks: np.ndarray, head: np.ndarray, margin: float) -> np.ndarray:
    """Where the lids travel and where the lips part."""
    scale = np.linalg.norm(marks[EYE_CENTRES["L"]].mean(axis=0) - marks[EYE_CENTRES["R"]].mean(axis=0)) / 0.063
    front = positions[:, 2] > head[2] - 0.01 * scale
    zone = distance_to_line(positions[:, :2], marks[MOUTH_LOWER][:, :2]) < margin
    for side in EYES:
        rim = marks[EYES[side]["upper"] + EYES[side]["lower"]]
        brow = marks[BROWS[side]][:, 1].mean()
        near = np.abs(positions[:, 2] - rim[:, 2].mean()) < 0.03 * scale
        zone |= near & (positions[:, 0] > rim[:, 0].min() - margin) & (positions[:, 0] < rim[:, 0].max() + margin) \
            & (positions[:, 1] > rim[:, 1].min() - margin) & (positions[:, 1] < min(brow, rim[:, 1].max() + 3 * margin))
    return zone & front


def smooth(value):
    value = np.clip(value, 0.0, 1.0)
    return value * value * (3.0 - 2.0 * value)


def line_height(xs: np.ndarray, line: np.ndarray) -> np.ndarray:
    order = np.argsort(line[:, 0])
    return np.interp(xs, line[order, 0], line[order, 1])


def distance_to_line(points: np.ndarray, line: np.ndarray) -> np.ndarray:
    best = np.full(len(points), np.inf)
    for start, end in zip(line[:-1], line[1:]):
        along = end - start
        share = np.clip(((points - start) @ along) / max(along @ along, 1e-12), 0.0, 1.0)
        best = np.minimum(best, np.linalg.norm(points - (start + share[:, None] * along), axis=1))
    return best


def shapes_for(positions: np.ndarray, marks: np.ndarray, head: np.ndarray,
               lid_closes: float = LID_CLOSES, lower_rim: float = LOWER_RIM_M) -> dict:
    """Offsets of every vertex for the five shapes."""
    eyes = {side: marks[EYE_CENTRES[side]].mean(axis=0) for side in EYES}
    scale = np.linalg.norm(eyes["L"] - eyes["R"]) / 0.063
    front = positions[:, 2] > head[2] - 0.01 * scale
    out = {name: np.zeros_like(positions) for name in SHAPES}
    x, y = positions[:, 0], positions[:, 1]

    for side in EYES:
        upper, lower = marks[EYES[side]["upper"]][:, :2], marks[EYES[side]["lower"]][:, :2]
        left, right = min(upper[:, 0].min(), lower[:, 0].min()), max(upper[:, 0].max(), lower[:, 0].max())
        top, bottom = line_height(x, upper), line_height(x, lower)
        open_by = np.maximum(top - bottom, 0.0)
        brow = marks[BROWS[side]][:, 1].mean()
        between = front & (x > left) & (x < right)
        near = np.abs(positions[:, 2] - marks[EYES[side]["upper"]][:, 2].mean()) < 0.03 * scale
        moved = np.zeros(len(positions))
        # The eye itself is gathered at the lower lid, the lid above it comes down.
        # A closed lid may reach a little below the landmark line, over the painted rim of the eye.
        rim = lower_rim * scale
        inside = between & near & (y >= bottom - rim) & (y <= top)
        moved[inside] = -(y[inside] - (bottom[inside] - rim)) * lid_closes
        above = between & near & (y > top)
        reach = np.maximum(brow - top, 0.004 * scale)
        moved[above] = -(open_by[above] + rim) * lid_closes * (1.0 - smooth((y[above] - top[above]) / reach[above]))
        out["Blink_" + side][:, 1] = moved

    lower_lip = marks[MOUTH_LOWER]
    corner_l, corner_r = marks[CORNERS["L"]], marks[CORNERS["R"]]
    middle = 0.5 * (corner_l[0] + corner_r[0])
    half_mouth = 0.5 * abs(corner_l[0] - corner_r[0])
    chin = marks[CHIN]
    half_jaw = 0.5 * abs(marks[JAW_ANGLES[0]][0] - marks[JAW_ANGLES[1]][0])
    hinge = np.array([middle, marks[list(FACE_SIDES)][:, 1].mean() - 0.005 * scale,
                      marks[NOSE_BRIDGE][2] - 0.085 * scale])
    # The mouth opens at the lower lip's inner edge: painted teeth stay with the upper jaw.
    mouth_y = line_height(x, lower_lip[:, :2])
    below = mouth_y - y
    off_middle = np.abs(x - middle)
    # The lips part in the middle and stay joined at the corners; further down the whole jaw goes.
    parting = 1.0 - smooth((off_middle / max(half_mouth, 1e-6) - 0.45) / 0.5)
    under = smooth(below / (0.012 * scale))
    weight = np.where(below > 0.0, np.maximum(parting * smooth(below / (0.001 * scale)), under), 0.0)
    weight *= 1.0 - smooth((off_middle / max(half_jaw, 1e-6) - 0.55) / 0.45)
    weight *= 1.0 - smooth((chin[1] - y) / (0.035 * scale))
    weight *= smooth((positions[:, 2] - hinge[2]) / (0.03 * scale))
    weight[~front] = 0.0
    angle = np.radians(JAW_TURN_DEG)
    arm_y, arm_z = y - hinge[1], positions[:, 2] - hinge[2]
    # Turning about the hinge's axis (left to right) takes the chin down and back.
    turned_y = arm_y * np.cos(angle) + arm_z * np.sin(-angle)
    turned_z = arm_z * np.cos(angle) - arm_y * np.sin(-angle)
    out["JawOpen"][:, 1] = (turned_y - arm_y) * weight
    out["JawOpen"][:, 2] = (turned_z - arm_z) * weight

    for side, corner in (("L", corner_l), ("R", corner_r)):
        outward = 1.0 if corner[0] > middle else -1.0
        share = 1.0 - smooth(np.linalg.norm(positions - corner, axis=1) / (0.028 * scale))
        share[~front] = 0.0
        out["Smile"][:, 0] += outward * SMILE_OUT_M * scale * share
        out["Smile"][:, 1] += SMILE_UP_M * scale * share
        out["Smile"][:, 2] -= 0.001 * scale * share

    for side in BROWS:
        brow = marks[BROWS[side]]
        share = 1.0 - smooth(distance_to_line(positions, brow) / (0.014 * scale))
        share[~front] = 0.0
        inner = 1.0 - smooth(np.abs(x - middle) / (0.05 * scale))
        out["BrowDown"][:, 1] -= BROW_DOWN_M * scale * share * (0.7 + 0.3 * inner)
        out["BrowDown"][:, 0] -= np.sign(x - middle) * 0.001 * scale * share * inner
    return out


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--glb", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--model", type=Path, required=True, help="face_landmarker.task")
    parser.add_argument("--sheet", type=Path, help="private picture: landmarks and every shape at full weight")
    parser.add_argument("--report", type=Path)
    parser.add_argument("--lid-closes", type=float, default=LID_CLOSES,
                        help="share of the open eye a closed lid covers (default %(default)s)")
    parser.add_argument("--lower-rim-mm", type=float, default=LOWER_RIM_M * 1000.0,
                        help="how far below the lower lid line a closed lid reaches, at 63 mm between the eyes")
    args = parser.parse_args()

    glb = Glb(args.glb)
    mesh = glb.doc["meshes"][body_mesh(glb)]
    earlier = list(mesh.get("extras", {}).get("targetNames", []))
    if set(earlier) & set(SHAPES):
        raise SystemExit("%s already has face shapes; start from the figure as it was built" % args.glb)
    head = head_joint(glb)
    parts = []
    for primitive in mesh["primitives"]:
        attributes = {name: glb.read(index) for name, index in primitive["attributes"].items()}
        count = len(attributes["POSITION"])
        attributes.setdefault("NORMAL", np.tile([0.0, 0.0, 1.0], (count, 1)))
        attributes.setdefault("TEXCOORD_0", np.zeros((count, 2)))
        # Shapes the figure already has (a tunic's hem) are carried along with the divided surface.
        for number, target in enumerate(primitive.get("targets", [])):
            if set(target) != {"POSITION"}:
                raise SystemExit("an earlier shape of %s moves more than positions" % args.glb)
            attributes["_TARGET_%d" % number] = glb.read(target["POSITION"])
        parts.append({"attributes": attributes, "positions": attributes["POSITION"], "normals": attributes["NORMAL"],
                      "uvs": attributes["TEXCOORD_0"], "texture": texture_of(glb, primitive),
                      "joint_type": glb.doc["accessors"][primitive["attributes"]["JOINTS_0"]]["componentType"]
                      if "JOINTS_0" in primitive["attributes"] else 5121,
                      "triangles": glb.read(primitive["indices"]).astype(int).reshape(-1, 3)})

    def head_only() -> None:
        for part in parts:
            high = part["positions"][:, 1] > head[1] - 0.04
            part["head_triangles"] = part["triangles"][high[part["triangles"]].all(axis=1)]

    head_only()
    top = max(part["positions"][:, 1].max() for part in parts)
    span = 1.5 * (top - head[1])
    centre = np.array([head[0], head[1] + 0.5 * (top - head[1])])
    picture, where = draw(parts, centre, span)
    pixels = landmarks_of(picture, args.model)
    if pixels is None:
        if args.sheet:
            Image.fromarray(picture).save(args.sheet, quality=92)
        raise SystemExit("no face found on %s; nothing written" % args.glb)
    marks = on_surface(pixels, where)
    added = 0
    for margin in FINE_MARGINS_M:
        for part in parts:
            zone = fine_zone(part["positions"], marks, head, margin)
            centres = part["positions"][part["triangles"]].mean(axis=1)
            wanted = zone[part["triangles"]].any(axis=1) | fine_zone(centres, marks, head, margin)
            added += divide(part, wanted)
    head_only()
    if added:
        picture, where = draw(parts, centre, span)

    offsets = [shapes_for(part["positions"], marks, head, args.lid_closes, args.lower_rim_mm / 1000.0)
               for part in parts]
    report = {"glb": args.glb.name, "eye_distance_m": round(float(np.linalg.norm(
        marks[EYE_CENTRES["L"]].mean(axis=0) - marks[EYE_CENTRES["R"]].mean(axis=0))), 4), "shapes": {}}
    if args.lid_closes != LID_CLOSES or args.lower_rim_mm != LOWER_RIM_M * 1000.0:
        report["lids"] = {"closes": args.lid_closes, "lower_rim_mm": args.lower_rim_mm}
    for name in SHAPES:
        length = np.concatenate([np.linalg.norm(part_offsets[name], axis=1) for part_offsets in offsets])
        report["shapes"][name] = {"vertices_moved": int((length > 1e-5).sum()),
                                  "furthest_mm": round(float(length.max()) * 1000.0, 2)}
    report["vertices_added"] = added
    for primitive, part, part_offsets in zip(mesh["primitives"], parts, offsets):
        if added:
            for name, values in part["attributes"].items():
                if name not in primitive["attributes"]:
                    continue
                if name == "JOINTS_0":
                    primitive["attributes"][name] = glb.store(values, part["joint_type"], "VEC4")
                else:
                    kind = {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4"}[values.shape[1]]
                    primitive["attributes"][name] = glb.store(values, 5126, kind, bounds=name == "POSITION")
            primitive["indices"] = glb.store(part["triangles"].reshape(-1, 1), 5125, "SCALAR")
        kept = list(primitive.get("targets", []))
        if added:
            kept = [{"POSITION": glb.store(part["attributes"]["_TARGET_%d" % number], 5126, "VEC3", bounds=True)}
                    for number in range(len(kept))]
        primitive["targets"] = kept + [{"POSITION": glb.store(part_offsets[name], 5126, "VEC3", bounds=True)}
                                       for name in SHAPES]
    mesh["weights"] = list(mesh.get("weights", [0.0] * len(earlier))) + [0.0] * len(SHAPES)
    mesh.setdefault("extras", {})["targetNames"] = earlier + list(SHAPES)
    glb.write(args.out)

    if args.sheet:
        marked = Image.fromarray(picture)
        pen = ImageDraw.Draw(marked)
        for px, py in pixels:
            pen.ellipse([px - 1.5, py - 1.5, px + 1.5, py + 1.5], fill=(0, 255, 0))
        tiles = [("landmarks", marked), ("rest", Image.fromarray(picture))]
        for name in SHAPES:
            tiles.append((name, Image.fromarray(draw(parts, centre, span, [o[name] for o in offsets])[0])))
        both = [o["Blink_L"] + o["Blink_R"] for o in offsets]
        tiles.append(("both lids", Image.fromarray(draw(parts, centre, span, both)[0])))
        sheet = Image.new("RGB", (SIZE * 4, SIZE * 2), (0, 0, 0))
        for index, (label, tile) in enumerate(tiles):
            ImageDraw.Draw(tile).text((12, 12), label, fill=(255, 255, 0))
            sheet.paste(tile, ((index % 4) * SIZE, (index // 4) * SIZE))
        sheet.save(args.sheet, quality=92)
    if args.report:
        args.report.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report))


if __name__ == "__main__":
    sys.exit(main())
