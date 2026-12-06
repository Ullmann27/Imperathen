#!/usr/bin/env python3
"""Turn the civil youth's sculpted head to the front, in the model itself.

The Meshy original was sculpted with the head turned to the boy's left while
the head joint points straight ahead, so every clip showed him looking aside
and every gaze was computed from a joint the face did not follow. This bakes
the turn that makes the face frontal (head 27 degrees, neck skin 18 degrees,
about the vertical through each joint) into the rest shape: vertices and
normals follow their skin weights, the face joints under the head (jaw, brows)
move with the face, and their clip keys are carried along. The skeleton's body
joints, every other vertex and all body motion stay byte-identical.

Pure Python and numpy on the GLB container; no re-export through an editor.
  python3 tools/characters/straighten_youth_head.py IN.glb OUT.glb
"""
from __future__ import annotations

import json
import math
import struct
import sys
from pathlib import Path

import numpy as np

HEAD_DEGREES = -27.0
NECK_DEGREES = -18.0
FACE_JOINTS = ("Jaw", "Brow_L", "Brow_R")
MARK = "imperathen_youth_head_front"
COMPONENT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def quaternion_matrix(q) -> np.ndarray:
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]], dtype=np.float64)


def matrix_quaternion(m: np.ndarray) -> np.ndarray:
    trace = m[0, 0] + m[1, 1] + m[2, 2]
    if trace > 0:
        s = math.sqrt(trace + 1.0) * 2
        q = [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, .25 * s]
    elif m[0, 0] > m[1, 1] and m[0, 0] > m[2, 2]:
        s = math.sqrt(1.0 + m[0, 0] - m[1, 1] - m[2, 2]) * 2
        q = [.25 * s, (m[0, 1] + m[1, 0]) / s, (m[0, 2] + m[2, 0]) / s, (m[2, 1] - m[1, 2]) / s]
    elif m[1, 1] > m[2, 2]:
        s = math.sqrt(1.0 + m[1, 1] - m[0, 0] - m[2, 2]) * 2
        q = [(m[0, 1] + m[1, 0]) / s, .25 * s, (m[1, 2] + m[2, 1]) / s, (m[0, 2] - m[2, 0]) / s]
    else:
        s = math.sqrt(1.0 + m[2, 2] - m[0, 0] - m[1, 1]) * 2
        q = [(m[0, 2] + m[2, 0]) / s, (m[1, 2] + m[2, 1]) / s, .25 * s, (m[1, 0] - m[0, 1]) / s]
    q = np.array(q, dtype=np.float64)
    return q / np.linalg.norm(q)


def local_matrix(node: dict) -> np.ndarray:
    if "matrix" in node:
        return np.array(node["matrix"], dtype=np.float64).reshape(4, 4).T
    m = np.eye(4)
    m[:3, :3] = quaternion_matrix(node.get("rotation", [0, 0, 0, 1])) * np.array(node.get("scale", [1, 1, 1]), dtype=np.float64)
    m[:3, 3] = node.get("translation", [0, 0, 0])
    return m


def yaw_about(point: np.ndarray, degrees: float) -> np.ndarray:
    a = math.radians(degrees)
    m = np.eye(4)
    m[:3, :3] = [[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]]
    m[:3, 3] = point - m[:3, :3] @ point
    return m


class Glb:
    def __init__(self, path: Path):
        raw = path.read_bytes()
        magic, version, length = struct.unpack_from("<4sII", raw, 0)
        if magic != b"glTF" or version != 2 or length != len(raw):
            raise SystemExit("Not a GLB 2 container: %s" % path)
        size, kind = struct.unpack_from("<II", raw, 12)
        if kind != 0x4E4F534A:
            raise SystemExit("GLB has no JSON chunk first")
        self.doc = json.loads(raw[20:20 + size])
        offset = 20 + size
        bin_size, bin_kind = struct.unpack_from("<II", raw, offset)
        if bin_kind != 0x004E4942 or offset + 8 + bin_size != len(raw):
            raise SystemExit("GLB must carry exactly one binary chunk")
        self.bin = bytearray(raw[offset + 8:offset + 8 + bin_size])

    def view(self, index: int) -> np.ndarray:
        accessor = self.doc["accessors"][index]
        if "sparse" in accessor:
            raise SystemExit("Sparse accessors are not supported")
        buffer_view = self.doc["bufferViews"][accessor["bufferView"]]
        kind = np.dtype(COMPONENT[accessor["componentType"]]).newbyteorder("<")
        width = WIDTH[accessor["type"]]
        start = buffer_view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        stride = buffer_view.get("byteStride", 0)
        if stride and stride != kind.itemsize * width:
            raise SystemExit("Interleaved buffers are not supported")
        return np.frombuffer(self.bin, dtype=kind, count=accessor["count"] * width, offset=start).reshape(accessor["count"], width)

    def write(self, path: Path) -> None:
        text = json.dumps(self.doc, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        text += b" " * (-len(text) % 4)
        body = bytes(self.bin)
        total = 12 + 8 + len(text) + 8 + len(body)
        path.write_bytes(struct.pack("<4sII", b"glTF", 2, total) + struct.pack("<II", len(text), 0x4E4F534A) + text
                         + struct.pack("<II", len(body), 0x004E4942) + body)


def main() -> int:
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    source, target = Path(sys.argv[1]), Path(sys.argv[2])
    glb = Glb(source)
    doc = glb.doc
    if doc.get("asset", {}).get("extras", {}).get(MARK):
        raise SystemExit("Head is already turned to the front: %s" % source)
    nodes = doc["nodes"]
    if len(doc.get("skins", [])) != 1:
        raise SystemExit("Expected exactly one skin")
    skin = doc["skins"][0]
    joints = skin["joints"]
    name_of = {index: nodes[index].get("name", "") for index in joints}
    parent = {child: index for index, node in enumerate(nodes) for child in node.get("children", [])}

    def world(index: int) -> np.ndarray:
        m = local_matrix(nodes[index])
        while index in parent:
            index = parent[index]
            m = local_matrix(nodes[index]) @ m
        return m

    rest = {index: world(index) for index in joints}
    by_name = {name: index for index, name in name_of.items()}
    for needed in ("Head", "Neck") + FACE_JOINTS:
        if needed not in by_name:
            raise SystemExit("Joint missing: " + needed)
    head, neck = by_name["Head"], by_name["Neck"]
    for name in FACE_JOINTS:
        if parent.get(by_name[name]) != head:
            raise SystemExit(name + " is not a child of Head")
    inverse_binds = glb.view(skin["inverseBindMatrices"])
    for slot, index in enumerate(joints):
        bind = inverse_binds[slot].astype(np.float64).reshape(4, 4).T
        if not np.allclose(bind @ rest[index], np.eye(4), atol=2e-4):
            raise SystemExit("Bind pose differs from the rest pose at " + name_of[index])
    mesh_nodes = [node for node in nodes if "mesh" in node and node.get("skin") == 0]
    if any(key in node for node in mesh_nodes for key in ("translation", "rotation", "scale", "matrix")):
        raise SystemExit("Skinned mesh node carries its own transform")

    head_turn = yaw_about(rest[head][:3, 3], HEAD_DEGREES)
    neck_turn = yaw_about(rest[neck][:3, 3], NECK_DEGREES)
    turn = np.repeat(np.eye(4)[None], len(joints), axis=0)
    for slot, index in enumerate(joints):
        name = name_of[index]
        if name == "Head" or name in FACE_JOINTS:
            turn[slot] = head_turn
        elif name == "Neck":
            turn[slot] = neck_turn

    done = set()
    moved = 0
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            attributes = primitive["attributes"]
            if "JOINTS_0" not in attributes or attributes["POSITION"] in done:
                continue
            done.add(attributes["POSITION"])
            if "JOINTS_1" in attributes:
                raise SystemExit("More than four influences are not supported")
            bones = glb.view(attributes["JOINTS_0"]).astype(np.int64)
            weights = glb.view(attributes["WEIGHTS_0"]).astype(np.float64)
            if doc["accessors"][attributes["WEIGHTS_0"]]["componentType"] != 5126:
                weights /= float(np.iinfo(COMPONENT[doc["accessors"][attributes["WEIGHTS_0"]]["componentType"]]).max)
            weights /= np.maximum(weights.sum(axis=1, keepdims=True), 1e-12)
            blend = np.einsum("vk,vkij->vij", weights, turn[bones])
            touched = np.abs(blend - np.eye(4)).reshape(len(blend), -1).max(axis=1) > 1e-9
            moved += int(touched.sum())
            positions = glb.view(attributes["POSITION"])
            placed = np.einsum("vij,vj->vi", blend[:, :3, :3], positions.astype(np.float64)) + blend[:, :3, 3]
            positions[touched] = placed[touched].astype(np.float32)
            accessor = doc["accessors"][attributes["POSITION"]]
            accessor["min"] = [float(value) for value in positions.min(axis=0)]
            accessor["max"] = [float(value) for value in positions.max(axis=0)]
            directions = [attributes[key] for key in ("NORMAL", "TANGENT") if key in attributes]
            deltas = [target[key] for target in primitive.get("targets", []) for key in ("POSITION", "NORMAL", "TANGENT") if key in target]
            for index in directions + deltas:
                if index in done:
                    continue
                done.add(index)
                values = glb.view(index)
                turned = np.einsum("vij,vj->vi", blend[:, :3, :3], values[:, :3].astype(np.float64))
                if index in directions:
                    turned /= np.maximum(np.linalg.norm(turned, axis=1, keepdims=True), 1e-12)
                values[touched, :3] = turned[touched].astype(np.float32)
                if index in deltas and "min" in doc["accessors"][index]:
                    doc["accessors"][index]["min"] = [float(value) for value in values.min(axis=0)]
                    doc["accessors"][index]["max"] = [float(value) for value in values.max(axis=0)]

    # The face joints move with the face: same turn, expressed under the head joint.
    carry = np.linalg.inv(rest[head]) @ head_turn @ rest[head]
    carry_turn = matrix_quaternion(carry[:3, :3])

    def multiply(a: np.ndarray, b: np.ndarray) -> np.ndarray:
        ax, ay, az, aw = a
        bx, by, bz, bw = b[..., 0], b[..., 1], b[..., 2], b[..., 3]
        return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                         aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], axis=-1)

    face = {by_name[name] for name in FACE_JOINTS}
    for index in face:
        node = nodes[index]
        if "matrix" in node:
            raise SystemExit("Face joint uses a matrix transform")
        local = carry @ local_matrix(node)
        node["translation"] = [float(value) for value in local[:3, 3]]
        node["rotation"] = [float(value) for value in multiply(carry_turn, np.array(node.get("rotation", [0, 0, 0, 1]), dtype=np.float64))]
        slot = joints.index(index)
        inverse_binds[slot] = np.linalg.inv(head_turn @ rest[index]).T.reshape(16).astype(np.float32)
    keyed = set()
    others = {animation["samplers"][channel["sampler"]]["output"] for animation in doc.get("animations", [])
              for channel in animation["channels"]
              if channel["target"].get("node") not in face or channel["target"]["path"] not in ("translation", "rotation")}
    for animation in doc.get("animations", []):
        for channel in animation["channels"]:
            output = animation["samplers"][channel["sampler"]]["output"]
            node = channel["target"].get("node")
            path = channel["target"]["path"]
            if node not in face or path not in ("translation", "rotation"):
                continue
            if output in others:
                raise SystemExit("A face joint shares its keys with another track")
            if animation["samplers"][channel["sampler"]].get("interpolation", "LINEAR") == "CUBICSPLINE":
                raise SystemExit("Cubic spline face keys are not supported")
            if output in keyed:
                continue
            keyed.add(output)
            values = glb.view(output)
            if path == "translation":
                values[:] = (np.einsum("ij,vj->vi", carry[:3, :3], values.astype(np.float64)) + carry[:3, 3]).astype(np.float32)
            else:
                values[:] = multiply(carry_turn, values.astype(np.float64)).astype(np.float32)
    doc.setdefault("asset", {}).setdefault("extras", {})[MARK] = {
        "schema": 1, "tool": "tools/characters/straighten_youth_head.py", "head_degrees": HEAD_DEGREES,
        "neck_degrees": NECK_DEGREES, "vertices_moved": moved, "face_joints": list(FACE_JOINTS)}
    glb.write(target)
    print("YOUTH_HEAD_FRONT", json.dumps({"file": target.name, "vertices_moved": moved, "keyed_outputs": len(keyed)}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
