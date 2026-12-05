#!/usr/bin/env python3
"""Build the four runtime tiers of a named story figure from its recorded Meshy original.

The static original is checked against its recorded SHA-256. The skeleton,
skin and motion clips come from Meshy's own rigging and animation of that same
original; this tool only checks that the rigged body is the same surface,
renames the joints to the names the game addresses, collects the clips on one
skeleton and writes reduced tiers. Nothing here invents a body or a face.

Private inputs and the built GLBs stay out of the public repository.
Run with Blender 4.3+:
  blender -b -P tools/characters/build_story_parent.py -- --person julia \
      --original ORIGINAL.glb --rigged RIGGED.glb --clip idle=IDLE.glb --clip march=WALK.glb ...
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Quaternion, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "prototype/assets/meshy/characters"
PEOPLE = {
    # Individual port and school originals commissioned for these named roles.
    "terentia": {"asset": "story_terentia_r2", "texture_sha256": "681c9f63ac8150e6141cff9cfbe364a23352d0754b3c6033e477b8b5559fcee6", "height": 1.63,
                "sha256": "da3453c8011dbd38599f82712b7e66fb76e15678bc08069c154fe28aaab06bde"},
    "philon": {"asset": "story_philon", "height": 1.74,
                "sha256": "9ed80bfe18c864c729ceda481eaff08a5b1e261a65cb22e318952d990ef15914"},
    "rutilus": {"asset": "story_rutilus", "height": 1.81,
                "sha256": "16ec3c87ad50ca4a1b45e2b46ac6f82bfb8d4a64e2e88e051121b3e8e401b175"},
    "malchio": {"asset": "story_malchio", "height": 1.77,
                "sha256": "24c7e5f89f8b4461f0e6efb263c2929d9860c4e8cc4004f8e5275249885ceea9"},
    "julia": {"asset": "story_julia", "height": 1.63,
              "sha256": "c9b8706dfab6ece30eca8b0df4f12a25ae9b68c62a28859eb54dbe49c6c7d1b8"},
    "silvanus": {"asset": "story_silvanus", "height": 1.76,
                 "sha256": "d5210b5ca478593d06b6539e4d390d433f3266a4a2202dbce1e6290983885657"},
    "aurelia": {"asset": "story_aurelia", "height": 1.58,
                "sha256": "1ddc262a20169d636b77645ca67eabee1f95fd84c34db4197f2911d9dd61530d"},
    "decimus": {"asset": "story_decimus", "height": 1.80,
                "sha256": "ffbe3ee057cfaf618846c64d4ba80fac2feeea969f01acb6367ba850c4c49d89"},
    # Regenerated on 03.12.2026: the first Cassia was rejected for facial hair.
    "cassia": {"asset": "story_cassia", "height": 1.70,
               "sha256": "fa0f501063466ad98d9310c2c4ad4f7397fd03fdd11e422d861056f38f170068"},
    # Generated on 03.12.2026 for the gate watchman; not yet seen by the owner.
    # A wide mail sleeve and a cloak hang on his forearm joint: only the arm
    # itself turns with the hand, not what is worn over it.
    "severus": {"asset": "story_severus", "height": 1.74, "forearm_reach": (0.045, 0.06),
                "sha256": "97f0fecbab450b5e1cd839ff289e6cecd52140101227d3757ba738ccc258df35"},
    # The village boy Marcus, generated on 03.12.2026 from a photorealistic
    # reference picture after the owner rejected the doll-like face and the
    # fingerless hands of the earlier boy. Not the arena Marcus.
    "marcus": {"asset": "story_marcus", "height": 1.48, "stand_tall": 0.75, "hair_spike_m": 0.010,
               "sha256": "9ec2322ba23f2a5ae39deb6d1a674b1ee6469fc67423a7d32f26a6e9db48f66e"},
    # Generated on 03.12.2026 as the village's drill master, a discharged
    # veteran in a short sleeveless tunic, so that a trainer moves freely in
    # every fighting move. Not yet seen by the owner. His bare legs show
    # the bent knees of Meshy's standing clips, so they are taken out; his
    # quiet stand is Meshy's upright idle (action 244), not the ready stance
    # of action 0.
    "titus": {"asset": "story_titus", "height": 1.76, "stand_tall": 0.75,
              "sha256": "ed04e600805d185136fd8b634e2ae059cad31cce7ee8ea6fe936d01962bdf2fb"},
    # Residents of Valdora, generated on 03.12.2026 from text, each one person
    # with a face of their own. Meshy did not keep to sex and age in every
    # order, so a figure plays the resident it fits, and a figure that fits
    # nobody, or whose hands came without finger joints, is not built. Not yet
    # seen by the owner.
    "gaius": {"asset": "story_gaius", "height": 1.70, "stand_tall": 0.75,
              "sha256": "73b1f47bc2174ac058e17aad07afe072abac33c61c508f4a201736c805c152f7"},
    "felix": {"asset": "story_felix", "height": 1.72, "stand_tall": 0.75,
              "sha256": "fe87e5bfc302d204807645f36b2be1a33248e14c9f52b3f4b4b188fcc1a725ae"},
    "octavia": {"asset": "story_octavia", "height": 1.58,
                "sha256": "d8dee4a1aa64d248a530852d9bdc53c62499c5c4910bbdb2d0cd93f1981f7c96"},
    # The combat cast commissioned on 04.12.2026 (MeshyCharacters.COMBAT_CAST):
    # the adult player hero, a Roman legionary and a Suebian raider, each one
    # person generated from text with bare or trousered legs, so the standing
    # clips are straightened like the trainer's. Not yet seen by the owner.
    # The hero is the second order (younger face); its grey hair and beard and
    # the legionary's bare chest under the armour were repainted locally on
    # Meshy's own texture layout (dark brown hair; ring mail), pinned below.
    "combat_hero": {"asset": "combat_hero", "height": 1.74, "stand_tall": 0.75,
                    "texture_sha256": "75f8a23cf2387ca757157afb06df9e059173a12e378e49e70c092b0f4bc6a82d",
                    "sha256": "a3461f9eea9b630410810f8dd8f440b9de8bf6f589d48d948a86acf9d332999a"},
    "combat_legionary": {"asset": "combat_legionary", "height": 1.72, "stand_tall": 0.75,
                         "texture_sha256": "cc5df9d2aed51cb673e402bacdd4b2745c4eac4d56e4a4db67070513a35e4eb2",
                         "sha256": "2673ecb270ff652b51fa51079428585086ae150e7ec51bda4832a4cba384f578"},
    "combat_raider": {"asset": "combat_raider", "height": 1.80, "stand_tall": 0.75,
                      "sha256": "7b3dac0ac9c907ceac43e3452931d6b6e3ab81d19c6a5ebc59d474c31e3a6331"},
    # Roman soldier roles of the same commission (bow, spear, officer).
    "combat_archer": {"asset": "combat_archer", "height": 1.70, "stand_tall": 0.75,
                      "sha256": "31913ca35f938bf80cf4db8711515bee6d76cdc9ef169635f2b3b2e0983bd939"},
    "combat_spearman": {"asset": "combat_spearman", "height": 1.73, "stand_tall": 0.75,
                        "sha256": "5f07112c3c85dab06a727baa51caa4cbbdac26ded86109bc138372d585a482e9"},
    "combat_officer": {"asset": "combat_officer", "height": 1.76, "stand_tall": 0.75,
                       "sha256": "5f8234e12ce9775e792fcae2be4e4f13dcbd94f65e34975d057f0a72cb6b9977"},
    # Town pool commissioned on 04.12.2026: twelve people of a Roman town, each
    # generated from text, refined, rigged by Meshy with finger joints and given
    # four Meshy actions (Idle 4, Talk with Hands Open, Short Breathe and Look
    # Around, Male Bend Over Pick Up; walking and running come with the rig).
    # Seven are built. Not built: the old woman and the market woman (a man's
    # beard on a woman's face), the dock porter (thumb and one finger chain per
    # hand). The matron and the potter wait for the owner's eye (matron's face
    # reads as a man's; red patches on the potter's cheeks). Not yet seen by the
    # owner. Meshy did not keep to age: a figure plays the age it shows.
    "town_freedman": {"asset": "story_town_freedman", "height": 1.71, "stand_tall": 0.75,
                      "sha256": "c4446e5d03cbebe5f282ed4af9735261c0e08477d49db06219b17ab921b62835"},
    "town_servant": {"asset": "story_town_servant", "height": 1.70, "stand_tall": 0.75,
                     "sha256": "f052990f2b1751bf0a3f721e3289d78e8f54e36155fb6d2a837df35a69796b86"},
    "town_farmer": {"asset": "story_town_farmer", "height": 1.73, "stand_tall": 0.75,
                    "sha256": "7c5feacbf4e6969ebfd930e15b143f48bf3fb8ff945a6863fa6a30043869bd50"},
    "town_greying_man": {"asset": "story_town_greying_man", "height": 1.68, "stand_tall": 0.75,
                         "sha256": "5cd0090712c4d7a27823961dcd34279563cf1b260162e94ace2413dbfdf4c045"},
    "town_cloth_merchant": {"asset": "story_town_cloth_merchant", "height": 1.72, "stand_tall": 0.75,
                            "sha256": "6b3a1ad97ee34cfa9890dad06e82264bc8ce6d32d3e4fe789f4a430efbaf1c8b"},
    "town_townsman": {"asset": "story_town_townsman", "height": 1.77, "stand_tall": 0.75,
                      "sha256": "e7fdf73e21414868e04015a668d3c03190f05f90637e29b988ea9ecb057cbe24"},
    "town_woman": {"asset": "story_town_woman", "height": 1.63,
                   "sha256": "7babc6b74626ca9efd9d55ccb033ddbdae3a2c7a85bda814fa6fb8d5ea62823a"},
    # The player as a village boy, generated on 05.12.2026 (Meshy model
    # 01a245b8) after the earlier rig of the boy broke his texture and bent his
    # legs; rigged by Meshy with finger joints (01a245c8). His clips are Meshy
    # animations of this rig. Not yet seen by the owner in the game.
    "player_youth": {"asset": "story_player_youth", "height": 1.50, "stand_tall": 0.75,
                     "sha256": "9cf36639367c8ddf80e11f820affe09e1e46b622c444c3e411cf0a4dbc0d44c1"},
}
TIERS = ((0, 32000, 2048), (1, 12000, 1024), (2, 4000, 512), (3, 1400, 256))
# The nearest tier keeps the hands as delivered; the others are never seen close.
HANDS_WHOLE = (0,)
# Clips that travel are kept on the spot: the game moves the figure itself.
IN_PLACE = ("march", "run")
# Clips in which the figure stands. Meshy's standing clips keep the knees bent
# by some twenty degrees; under a long tunic that is hidden, on bare legs it
# reads as a crouch.
STANDING = ("idle", "talk", "look", "idle2", "talk2", "talk3", "listen", "agree", "wave")
STANCE_JOINTS = ("Pelvis", "Spine", "Chest", "UpperChest", "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R")
# The game bends "Spine" at the waist (leaning in, turning to look): that is
# Meshy's lowest spine joint, not its middle one.
JOINTS = {"Hips": "Pelvis", "Spine02": "Spine", "Spine01": "Chest", "Spine": "UpperChest", "neck": "Neck"}
for _side, _letter in (("Left", "L"), ("Right", "R")):
    JOINTS.update({_side + "Shoulder": "Clavicle_" + _letter, _side + "Arm": "Arm_" + _letter,
                   _side + "ForeArm": "Forearm_" + _letter, _side + "Hand": "Hand_" + _letter,
                   _side + "UpLeg": "Thigh_" + _letter, _side + "Leg": "Shin_" + _letter,
                   _side + "Foot": "Foot_" + _letter, _side + "ToeBase": "Toe_" + _letter})
REQUIRED = ["Pelvis", "Spine", "Head", "Arm_L", "Forearm_L", "Hand_L", "Arm_R", "Forearm_R", "Hand_R",
            "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R"]


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def surface(objects) -> dict:
    """Measured on the body as it stands in its rest pose, skin applied."""
    graph = bpy.context.evaluated_depsgraph_get()
    points = []
    for obj in objects:
        shown = obj.evaluated_get(graph)
        mesh = shown.to_mesh()
        points += [shown.matrix_world @ vertex.co for vertex in mesh.vertices]
        shown.to_mesh_clear()
    lower = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    upper = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    span = upper - lower
    return {"triangles": sum(len(obj.data.loop_triangles) or sum(len(p.vertices) - 2 for p in obj.data.polygons) for obj in objects),
            "width_per_height": span.x / span.z, "depth_per_height": span.y / span.z, "height": span.z, "floor": lower.z}


def open_edges(mesh) -> int:
    """Edges with a face on one side only: the rims of holes and of real openings."""
    probe = bmesh.new()
    probe.from_mesh(mesh)
    count = sum(1 for edge in probe.edges if len(edge.link_faces) == 1)
    probe.free()
    return count


def weld(obj) -> dict:
    """Meshy stores the rim of every texture island twice. Reduced as it is,
    the surface tears open along those rims; the doubled points are one point."""
    mesh = obj.data
    before = open_edges(mesh)
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.remove_doubles(work, verts=work.verts, dist=0.00002)
    work.to_mesh(mesh)
    work.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.update()
    return {"open_edges_as_delivered": before, "open_edges_welded": open_edges(mesh), "vertices": len(mesh.vertices)}


def hand_group_vertices(obj) -> set:
    """Vertices that mostly follow a hand or finger joint."""
    names = {group.index: group.name for group in obj.vertex_groups}
    return {vertex.index for vertex in obj.data.vertices
            if sum(entry.weight for entry in vertex.groups if "Hand" in names.get(entry.group, "")) > 0.5}


def hand_triangles(mesh, vertices: set) -> int:
    return sum(1 for polygon in mesh.polygons if all(index in vertices for index in polygon.vertices))


def spare_hands(obj):
    """A vertex group that lets the reduction take everything but the hands."""
    hands = hand_group_vertices(obj)
    group = obj.vertex_groups.new(name="ReduceElsewhere")
    group.add([vertex.index for vertex in obj.data.vertices if vertex.index not in hands], 1.0, "REPLACE")
    return group, hands


def painted_images(material) -> dict:
    """The images behind the colour, the roughness and the normal of a material."""
    found = {}
    shader = next((node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED"), None)
    if shader is None:
        return found
    for socket in ("Base Color", "Roughness", "Normal"):
        pending = [link.from_node for link in shader.inputs[socket].links]
        while pending:
            node = pending.pop()
            if node.type == "TEX_IMAGE" and node.image is not None:
                found[socket] = node
                break
            pending += [link.from_node for entry in node.inputs for link in entry.links]
    return found


def repaint(bodies, texture: Path) -> None:
    """Meshy repainted the same model on the same texture layout: the rigged
    body takes the new images and keeps its surface, skin and joints."""
    loaded = load(texture)
    source = next(obj for obj in loaded if obj.type == "MESH" and len(obj.data.materials))
    fresh = painted_images(source.data.materials[0])
    if "Base Color" not in fresh:
        raise SystemExit("The repainted model carries no colour image")
    for body in bodies:
        if len(body.data.vertices) and abs(len(source.data.polygons) - len(body.data.polygons)) > len(body.data.polygons) * .005:
            raise SystemExit("The repainted model is not the rigged surface")
        for material in body.data.materials:
            for socket, node in painted_images(material).items():
                if socket in fresh:
                    node.image = fresh[socket].image
    for image in [node.image for node in fresh.values()]:
        image.use_fake_user = True
    discard(loaded)


FINGERS = ("Index", "Middle", "Ring", "Pinky")
# How far a finger joint turns from its rest: knuckle, middle joint, tip; thumb.
FINGER_LIMITS = {1: 95.0, 2: 110.0, 3: 80.0}
THUMB_LIMIT = 70.0


def fused_fingers(obj) -> dict:
    """Sides on which neighbouring fingers are one piece of surface.

    Meshy often models a hand with the fingers closed and no gap between
    them. Its skeleton still gives each finger joints; bent one by one, the
    shared skin between them stretches into lumps. Counted here: edges that
    join the outer joints of two different fingers."""
    names = {group.index: group.name for group in obj.vertex_groups}
    owner = {}
    for vertex in obj.data.vertices:
        best = max(vertex.groups, key=lambda entry: entry.weight, default=None)
        if best is None:
            continue
        name = names.get(best.group, "")
        for side in ("Left", "Right"):
            for finger in FINGERS:
                if name in (side + "Hand" + finger + "2", side + "Hand" + finger + "3"):
                    owner[vertex.index] = (side, finger)
    bridges = {"Left": 0, "Right": 0}
    for edge in obj.data.edges:
        first, second = owner.get(edge.vertices[0]), owner.get(edge.vertices[1])
        if first and second and first[0] == second[0] and first[1] != second[1]:
            bridges[first[0]] += 1
    return bridges


def finger_curves(action, bone: str) -> list:
    path = 'pose.bones["%s"].rotation_quaternion' % bone
    found = [action.fcurves.find(path, index=index) for index in range(4)]
    return found if all(found) else []


def tend_fingers(action, arm, together: set) -> dict:
    """Finger joints within what a finger can do; on a hand whose fingers are
    one piece of surface the four fingers follow the middle finger, so the
    hand opens and closes as a whole instead of pulling its skin apart."""
    start, end = (int(round(value)) for value in action.frame_range)
    frames = range(start, end + 1)
    limited = 0
    followed = 0

    def read(curves, frame):
        return Quaternion([curve.evaluate(frame) for curve in curves]).normalized()

    def write(bone, values):
        path = 'pose.bones["%s"].rotation_quaternion' % bone
        for index in range(4):
            old = action.fcurves.find(path, index=index)
            if old is not None:
                action.fcurves.remove(old)
            curve = action.fcurves.new(path, index=index, action_group=bone)
            curve.keyframe_points.add(len(values))
            for point, (frame, value) in zip(curve.keyframe_points, values):
                point.co = (frame, value[index])
                point.interpolation = "LINEAR"
            curve.update()

    for side in ("Left", "Right"):
        for joint in (1, 2, 3):
            lead = side + "HandMiddle%d" % joint
            lead_curves = finger_curves(action, lead) if lead in arm.data.bones else []
            lead_rest = arm.data.bones[lead].matrix_local.to_quaternion() if lead_curves else None
            lead_values = [read(lead_curves, frame) for frame in frames] if lead_curves else []
            for finger in FINGERS + ("Thumb",):
                bone = side + "Hand%s%d" % (finger, joint)
                if bone not in arm.data.bones:
                    continue
                curves = finger_curves(action, bone)
                if side in together and finger not in ("Middle", "Thumb") and lead_curves:
                    # The middle finger's turn, carried over in the space of the hand at rest.
                    rest = arm.data.bones[bone].matrix_local.to_quaternion()
                    values = [(rest.inverted() @ lead_rest @ value @ lead_rest.inverted() @ rest).normalized() for value in lead_values]
                    followed += 1
                elif curves:
                    values = [read(curves, frame) for frame in frames]
                else:
                    continue
                limit = math.radians(THUMB_LIMIT if finger == "Thumb" else FINGER_LIMITS[joint])
                kept = []
                for frame, value in zip(frames, values):
                    if value.w < 0.0:
                        value = -value
                    angle = 2.0 * math.acos(max(-1.0, min(1.0, value.w)))
                    if angle > limit:
                        value = Quaternion().slerp(value, limit / angle)
                        limited += 1
                    kept.append((frame, value))
                write(bone, kept)
    return {"keys_limited": limited, "joints_following_the_middle_finger": followed}


# Meshy's skeleton has one forearm joint and turns the hand about the forearm's
# axis at the wrist alone (up to 120 degrees in its own clips): the skin is
# wrung in one ring. A forearm turns along its whole length. Two more joints on
# the forearm's axis take half and all of the hand's turn; the forearm's skin
# is handed to them gradually from elbow to wrist. The game turns them from
# the hand's pose in every frame (prototype/scripts/visuals/forearm_twist.gd),
# so this holds for the figure's own clips and for the motion library alike.
FOREARM_TWIST = (("ForearmTwist1", 0.5), ("ForearmTwist2", 1.0))
# Metres from the forearm's line: within the first everything turns with the
# arm, beyond the second nothing does (a forearm is 4 to 5 cm thick from its line).
FOREARM_REACH = (0.065, 0.095)
# What a wrist can bend away from the forearm's line.
WRIST_BEND_LIMIT = 80.0


def forearm_twist(arm, body, reach=None) -> dict:
    reach = reach or FOREARM_REACH
    report = {}
    span = {}
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for side in ("L", "R"):
        forearm = arm.data.edit_bones["Forearm_" + side]
        hand = arm.data.edit_bones["Hand_" + side]
        start, end = forearm.head.copy(), hand.head.copy()
        span[side] = (start, end)
        for name, at in FOREARM_TWIST:
            bone = arm.data.edit_bones.new("%s_%s" % (name, side))
            # The forearm's own frame, moved along its axis: turned about that
            # axis the joint turns the skin about the forearm's line.
            bone.head = forearm.head
            bone.tail = forearm.tail
            bone.roll = forearm.roll
            bone.matrix = forearm.matrix.copy()
            bone.length = max(0.02, (end - start).length * 0.2)
            bone.translate(start.lerp(end, min(at, 0.9)) - bone.head)
            bone.parent = forearm
            bone.use_connect = False
            bone.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")
    to_arm = arm.matrix_world.inverted() @ body.matrix_world
    for side in ("L", "R"):
        start, end = span[side]
        line = end - start
        length = line.length
        source = body.vertex_groups.get("Forearm_" + side)
        if source is None or length < 0.05:
            raise SystemExit("No forearm to hand the turn of the hand to on side " + side)
        groups = [body.vertex_groups.new(name="%s_%s" % (name, side)) for name, _ in FOREARM_TWIST]
        moved = 0
        for vertex in body.data.vertices:
            weight = next((entry.weight for entry in vertex.groups if entry.group == source.index), 0.0)
            if weight <= 0.0:
                continue
            offset = (to_arm @ vertex.co) - start
            along = max(0.0, min(1.0, offset.dot(line) / (length * length)))
            # Only what lies on the arm turns with it: a cloak or a wide sleeve
            # that Meshy hung on the forearm joint stays where it hangs.
            away = (offset - line * (offset.dot(line) / (length * length))).length
            along *= max(0.0, min(1.0, (reach[1] - away) / (reach[1] - reach[0])))
            if along <= 0.5:
                shares = (1.0 - 2.0 * along, 2.0 * along, 0.0)
            else:
                shares = (0.0, 2.0 - 2.0 * along, 2.0 * along - 1.0)
            source.add([vertex.index], weight * shares[0], "REPLACE")
            for group, share in zip(groups, shares[1:]):
                if share > 0.0:
                    group.add([vertex.index], weight * share, "REPLACE")
            moved += 1
        report[side] = {"forearm_m": round(length, 3), "vertices_shared_along_the_forearm": moved}
    return report


def tend_wrists(action, arm) -> dict:
    """The hand's bend away from the forearm's line within what a wrist can
    do; its turn about that line is left as Meshy animated it (the forearm
    joints take it up)."""
    start, end = (int(round(value)) for value in action.frame_range)
    frames = range(start, end + 1)
    limit = math.radians(WRIST_BEND_LIMIT)
    limited = 0
    widest = 0.0
    for side in ("L", "R"):
        bone = "Hand_" + side
        curves = finger_curves(action, bone)
        if not curves:
            continue
        hand = arm.data.bones[bone]
        forearm = arm.data.bones["Forearm_" + side]
        # The forearm's line as the resting hand sees it.
        axis = (hand.matrix_local.to_3x3().inverted() @ (hand.head_local - forearm.head_local)).normalized()
        kept = []
        for frame in frames:
            value = Quaternion([curve.evaluate(frame) for curve in curves]).normalized()
            if value.w < 0.0:
                value = -value
            along = Vector((value.x, value.y, value.z)).dot(axis)
            twist = Quaternion((value.w, along * axis.x, along * axis.y, along * axis.z))
            twist = twist.normalized() if twist.magnitude > 1e-6 else Quaternion()
            swing = value @ twist.inverted()
            if swing.w < 0.0:
                swing = -swing
            angle = 2.0 * math.acos(max(-1.0, min(1.0, swing.w)))
            widest = max(widest, math.degrees(angle))
            if angle > limit:
                value = (Quaternion().slerp(swing, limit / angle) @ twist).normalized()
                limited += 1
            kept.append((frame, value))
        path = 'pose.bones["%s"].rotation_quaternion' % bone
        for index in range(4):
            action.fcurves.remove(action.fcurves.find(path, index=index))
            curve = action.fcurves.new(path, index=index, action_group=bone)
            curve.keyframe_points.add(len(kept))
            for point, (frame, value) in zip(curve.keyframe_points, kept):
                point.co = (frame, value[index])
                point.interpolation = "LINEAR"
            curve.update()
    return {"keys_limited": limited, "widest_bend_delivered_degrees": round(widest, 1)}


def load(path: Path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return [obj for obj in bpy.data.objects if obj not in before]


def discard(objects) -> None:
    for obj in objects:
        bpy.data.objects.remove(obj, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.images):
        for item in list(block):
            if item.users == 0:
                block.remove(item)


def ground_stride(action, arm, feet=("Foot_L", "Foot_R")) -> float:
    """Metres one cycle of a walking or running clip covers, read from the feet:
    a sole on the ground moves backwards under the body as fast as the body
    travels. The game moves the figure that far per cycle, or the feet slide."""
    arm.animation_data_create()
    held = arm.animation_data.action
    arm.animation_data.action = action
    scene = bpy.context.scene
    start, end = int(action.frame_range[0]), int(action.frame_range[1])
    tracks = {foot: [] for foot in feet}
    for frame in range(start, end + 1):
        scene.frame_set(frame)
        for foot in feet:
            tracks[foot].append(arm.matrix_world @ arm.pose.bones[foot].head)
    arm.animation_data.action = held
    speeds = []
    for points in tracks.values():
        floor = min(point.z for point in points)
        for index in range(1, len(points)):
            if max(points[index].z, points[index - 1].z) <= floor + 0.025:
                step = points[index] - points[index - 1]
                speeds.append(Vector((step.x, step.y)).length)
    if not speeds:
        return 0.0
    speeds.sort()
    return speeds[len(speeds) // 2] * (end - start)


def keep_in_place(action, arm, joint: str = "Pelvis") -> float:
    """Remove the root joint's horizontal travel and drift; keep its rise and fall.
    Returns the metres the clip's root travelled before that."""
    root = arm.data.bones[joint]
    axes = arm.matrix_world.to_3x3() @ root.matrix_local.to_3x3()
    curves = [action.fcurves.find('pose.bones["%s"].location' % joint, index=i) for i in range(3)]
    if any(curve is None for curve in curves):
        return 0.0
    frames = sorted({point.co.x for curve in curves for point in curve.keyframe_points})
    first = None
    travelled = 0.0
    for frame in frames:
        local = Vector([curve.evaluate(frame) for curve in curves])
        world = axes @ local
        if first is None:
            first = world.copy()
        travelled = max(travelled, (Vector((world.x, world.y, 0.0)) - Vector((first.x, first.y, 0.0))).length)
        world.x = first.x
        world.y = first.y
        local = axes.inverted() @ world
        for index, curve in enumerate(curves):
            curve.keyframe_points.insert(frame, local[index], options={"REPLACE"})
    return travelled


def root_travel(action, arm, joint: str = "Pelvis") -> list:
    """How far the clip carries the root over the ground: [furthest from its
    first frame, where it ends], in metres. The game places a figure itself, so
    a clip that ends away from where it began would slide the figure back."""
    root = arm.data.bones[joint]
    axes = arm.matrix_world.to_3x3() @ root.matrix_local.to_3x3()
    curves = [action.fcurves.find('pose.bones["%s"].location' % joint, index=i) for i in range(3)]
    if any(curve is None for curve in curves):
        return [0.0, 0.0]
    frames = sorted({point.co.x for curve in curves for point in curve.keyframe_points})
    flat = []
    for frame in frames:
        world = axes @ Vector([curve.evaluate(frame) for curve in curves])
        flat.append(Vector((world.x, world.y, 0.0)))
    return [round(max((point - flat[0]).length for point in flat), 3), round((flat[-1] - flat[0]).length, 3)]


def stand_tall(action, arm, amount: float) -> dict:
    """Take the standing clip's constant bend out of legs, pelvis and trunk.
    Only each joint's average turn is reduced (by `amount`); the clip's own
    movement around it stays. The pelvis is then carried so that the ankles
    stand where they stood. Returns the degrees taken out per joint."""
    arm.animation_data_create()
    held = arm.animation_data.action
    arm.animation_data.action = action
    scene = bpy.context.scene
    start, end = int(action.frame_range[0]), int(action.frame_range[1])

    def ankles() -> Vector:
        return arm.matrix_world @ ((arm.pose.bones["Foot_L"].head + arm.pose.bones["Foot_R"].head) * 0.5)

    before = {}
    for frame in range(start, end + 1):
        scene.frame_set(frame)
        before[frame] = ankles().copy()
    taken = {}
    for joint in STANCE_JOINTS:
        curves = [action.fcurves.find('pose.bones["%s"].rotation_quaternion' % joint, index=i) for i in range(4)]
        if any(curve is None for curve in curves):
            continue
        frames = sorted({point.co.x for curve in curves for point in curve.keyframe_points})
        keys = [Quaternion([curve.evaluate(frame) for curve in curves]).normalized() for frame in frames]
        total = [0.0, 0.0, 0.0, 0.0]
        for key in keys:
            sign = -1.0 if key.dot(keys[0]) < 0.0 else 1.0
            for index in range(4):
                total[index] += key[index] * sign
        mean = Quaternion(total).normalized()
        if mean.w < 0.0:
            mean.negate()
        offset = Quaternion().slerp(mean, amount)
        undo = offset.inverted()
        for frame, key in zip(frames, keys):
            fixed = undo @ key
            for index, curve in enumerate(curves):
                curve.keyframe_points.insert(frame, fixed[index], options={"REPLACE"})
        taken[joint] = round(math.degrees(offset.angle), 1)
    root = arm.data.bones["Pelvis"]
    axes = arm.matrix_world.to_3x3() @ root.matrix_local.to_3x3()
    place = [action.fcurves.find('pose.bones["Pelvis"].location', index=i) for i in range(3)]
    if all(curve is not None for curve in place):
        # Meshy's standing clips carry the ankles a little below where the
        # rigged body stands: the soles then sink into the floor. The lower
        # ankle's usual height is brought back to its standing height.
        stand = min((arm.matrix_world @ arm.data.bones[foot].head_local).z for foot in ("Foot_L", "Foot_R"))
        lows = []
        for frame in range(start, end + 1):
            scene.frame_set(frame)
            lows.append(min((arm.matrix_world @ arm.pose.bones[foot].head).z for foot in ("Foot_L", "Foot_R")) + (before[frame] - ankles()).z)
        lift = Vector((0.0, 0.0, stand - sorted(lows)[len(lows) // 2]))
        taken["floor_lift_m"] = round(lift.z, 4)
        moved = {}
        for frame in range(start, end + 1):
            scene.frame_set(frame)
            moved[frame] = Vector([curve.evaluate(frame) for curve in place]) + axes.inverted() @ (before[frame] - ankles() + lift)
        for frame, local in moved.items():
            for index, curve in enumerate(place):
                curve.keyframe_points.insert(frame, local[index], options={"REPLACE"})
    arm.animation_data.action = held
    return taken


def lay_hair_spikes(body, arm, limit: float) -> int:
    """Generated hair may carry a few needle-thin spikes standing off the head.
    Above the brow each vertex is compared with the hair around it (same
    direction from the middle of the head); what stands off by more than
    `limit` metres is laid back onto the hair. Returns the vertices moved."""
    world = body.matrix_world
    neck = (arm.matrix_world @ arm.data.bones["Head"].head_local).z
    mesh = body.data
    head = [vertex for vertex in mesh.vertices if (world @ vertex.co).z > neck + 0.03]
    if len(head) < 100:
        return 0
    middle = Vector((0.0, 0.0, 0.0))
    for vertex in head:
        middle += world @ vertex.co
    middle /= len(head)
    bins = {}
    polar = {}
    for vertex in head:
        ray = world @ vertex.co - middle
        radius = ray.length
        if radius < 0.01 or ray.z / radius < 0.10:
            continue
        key = (int(math.degrees(math.asin(ray.z / radius)) // 12), int(math.degrees(math.atan2(ray.y, ray.x)) // 15))
        bins.setdefault(key, []).append(radius)
        polar[vertex.index] = (key, ray, radius)
    medians = {key: sorted(values)[len(values) // 2] for key, values in bins.items()}
    moved = 0
    inverse = world.inverted()
    for index, (key, ray, radius) in polar.items():
        if radius > medians[key] + limit:
            mesh.vertices[index].co = inverse @ (middle + ray * (medians[key] / radius))
            moved += 1
    mesh.update()
    return moved


def fit_rutilus_smile(tier) -> int:
    """Raise the two mouth corners of this specific closed-mouth original.

    Landmarks and radii are metres on the authenticated 1.81 m model.
    Only soft tissue at the commissures and adjacent cheeks may move.
    """
    tier.shape_key_add(name="Basis")
    key = tier.shape_key_add(name="Smile")
    to_local = tier.matrix_world.to_3x3().inverted()
    count = 0
    for point in key.data:
        x, depth, height = tier.matrix_world @ point.co
        forward = min(1.0, max(0.0, (-depth - .021) / .024))
        if height < 1.57 or height > 1.69 or abs(x) > .079 or forward == 0:
            continue
        forward *= forward * (3.0 - 2.0 * forward)
        delta = Vector((0, 0, 0))
        for side in (-1, 1):
            corner = math.exp(-((x-side*.025)/.016)**2 - ((height-1.6175)/.011)**2) * forward
            cheek = math.exp(-((x-side*.0305)/.017)**2 - ((height-1.630)/.014)**2) * forward
            delta += Vector((side*.0032*corner, .00165*corner-.0010*cheek, .0059*corner+.0014*cheek))
        if delta.length >= .000045:
            point.co += to_local @ delta
            count += 1
    if count < 30:
        raise ValueError("Rutilus near tier has insufficient original lip-corner geometry")
    return count


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--person", choices=sorted(PEOPLE), required=True)
    parser.add_argument("--original", type=Path, required=True)
    parser.add_argument("--rigged", type=Path, required=True)
    parser.add_argument("--texture", type=Path, help="GLB of the same model with the approved repainted texture (same texture layout)")
    parser.add_argument("--clip", action="append", default=[], help="NAME=FILE.glb")
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    person = PEOPLE[args.person]
    if digest(args.original) != person["sha256"]:
        raise SystemExit("Original differs from the approved model of " + args.person)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    original = load(args.original)
    approved = surface([obj for obj in original if obj.type == "MESH"])
    discard(original)

    rigged = load(args.rigged)
    arm = next(obj for obj in rigged if obj.type == "ARMATURE")
    # The importer adds a helper shape for the joints; only skinned meshes are the body.
    bodies = [obj for obj in rigged if obj.type == "MESH" and obj.find_armature() == arm]
    if person.get("texture_sha256"):
        if args.texture is None or digest(args.texture) != person["texture_sha256"]:
            raise SystemExit("The approved repainted texture of " + args.person + " is missing or differs")
        repaint(bodies, args.texture)
    elif args.texture is not None:
        raise SystemExit(args.person + " has no approved repainted texture")
    built = surface(bodies)
    # Meshy's rigging may split or weld a few seam vertices; it may not reshape the body.
    if abs(built["triangles"] - approved["triangles"]) > approved["triangles"] * .005 or abs(built["width_per_height"] - approved["width_per_height"]) > .01 \
            or abs(built["depth_per_height"] - approved["depth_per_height"]) > .01:
        raise SystemExit("Rigged body is not the approved surface: %s against %s" % (built, approved))
    if abs(built["height"] - person["height"]) > .03 or abs(built["floor"]) > .02:
        raise SystemExit("Rigged body does not stand %.2f m tall on the floor: %s" % (person["height"], built))

    clips = {}
    for entry in args.clip:
        name, _, file = entry.partition("=")
        loaded = load(Path(file))
        source = next(obj for obj in loaded if obj.type == "ARMATURE")
        action = source.animation_data.action
        action.name = name
        action.use_fake_user = True
        clips[name] = action
        discard(loaded)

    # Meshy's Mixamo export names its lumbar-to-thoracic chain consecutively.
    # The other supported Meshy rig has a different hierarchy and spellings.
    joints = JOINTS
    if "mixamorig:Hips" in arm.data.bones:
        basic = dict(JOINTS, Spine="Spine", Spine1="Chest", Spine2="UpperChest", Neck="Neck")
        joints = {bone.name: basic.get(bone.name.split(":", 1)[1], bone.name.split(":", 1)[1])
                  for bone in arm.data.bones if bone.name.startswith("mixamorig:")}
    # "Spine" is both an old and a new name: rename by way of unused names, and
    # translate every curve path in one pass.
    for old in joints:
        arm.data.bones[old].name = "renaming_" + old
    for old, new in joints.items():
        arm.data.bones["renaming_" + old].name = new
    for obj in bodies:
        for old in joints:
            group = obj.vertex_groups.get("renaming_" + old) or obj.vertex_groups.get(old)
            if group is not None:
                group.name = "renaming_" + old
        for old, new in joints.items():
            group = obj.vertex_groups.get("renaming_" + old)
            if group is not None:
                group.name = new
    path = re.compile(r'pose\.bones\["([^"]+)"\]')
    for action in clips.values():
        for curve in action.fcurves:
            curve.data_path = path.sub(lambda found: 'pose.bones["%s"]' % joints.get(found.group(1), found.group(1)), curve.data_path)
        names = [group.name for group in action.groups]
        for group, name in zip(action.groups, names):
            group.name = "renaming_" + name
        for group, name in zip(action.groups, names):
            group.name = joints.get(name, name)
    missing = [name for name in REQUIRED if name not in arm.data.bones]
    if missing:
        raise SystemExit("Joints the game addresses are missing: " + ", ".join(missing))

    arm.animation_data_create()
    arm.animation_data.action = None
    lengths = {}
    strides = {}
    stance = {}
    travel = {}
    for name, action in clips.items():
        if name not in IN_PLACE:
            travel[name] = root_travel(action, arm)
        if name in IN_PLACE:
            keep_in_place(action, arm)
            strides[name] = round(ground_stride(action, arm), 3)
        if name in STANDING and person.get("stand_tall"):
            stance[name] = stand_tall(action, arm, float(person["stand_tall"]))
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, int(action.frame_range[0]), action)
        strip.name = name
        lengths[name] = round((action.frame_range[1] - action.frame_range[0]) / bpy.context.scene.render.fps, 3)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in bodies:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = bodies[0]
    if len(bodies) > 1:
        bpy.ops.object.join()
    body = bpy.context.object
    body.name = "Body"
    for material in body.data.materials:
        material.name = "Meshy_" + person["asset"]
    welded = weld(body)
    laid = lay_hair_spikes(body, arm, float(person["hair_spike_m"])) if person.get("hair_spike_m") else 0
    bridges = fused_fingers(body)
    # A handful of shared edges is a web at the knuckles; a closed hand has hundreds.
    together = {side for side, count in bridges.items() if count >= 40}
    fingers = {name: tend_fingers(action, arm, together) for name, action in clips.items()}
    wrists = {name: tend_wrists(action, arm) for name, action in clips.items()}
    forearms = forearm_twist(arm, body, person.get("forearm_reach"))
    full = len(body.data.polygons)
    spare, hand_vertices = spare_hands(body)
    hands_full = hand_triangles(body.data, hand_vertices)
    images = [image for image in bpy.data.images if image.size[0] > 0]
    sizes = {image.name: tuple(image.size) for image in images}
    args.out.mkdir(parents=True, exist_ok=True)
    files = []
    for level, triangles, texture in TIERS:
        bpy.ops.object.select_all(action="DESELECT")
        body.select_set(True)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.duplicate()
        tier = bpy.context.object
        modifier = tier.modifiers.new("Reduce", "DECIMATE")
        modifier.ratio = min(1.0, triangles / full)
        if level in HANDS_WHOLE:
            # Seen from near, fingers need every triangle Meshy gave them.
            modifier.vertex_group = spare.name
            modifier.vertex_group_factor = 1000.0
        # Reduce before the skin so every remaining vertex keeps its weights.
        bpy.ops.object.modifier_move_to_index(modifier=modifier.name, index=0)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        torn = open_edges(tier.data)
        # A reduced tier may not open rims the welded body does not have.
        if torn > welded["open_edges_welded"] + max(24, len(tier.data.polygons) // 400):
            raise SystemExit("Tier %d is torn: %d open edges against %d on the welded body" % (level, torn, welded["open_edges_welded"]))
        for image in images:
            if max(image.size) > texture:
                image.scale(texture, texture)
        body.hide_set(True)
        bpy.ops.object.select_all(action="DESELECT")
        tier.select_set(True)
        arm.select_set(True)
        if args.person == "rutilus" and level < 2:
            fit_rutilus_smile(tier)
        path = args.out / ("%s_%d.glb" % (person["asset"], level))
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=False,
                                  export_animations=True, export_animation_mode="NLA_TRACKS", export_skins=True,
                                  export_image_format="JPEG", export_jpeg_quality=90, export_yup=True,
                                  export_force_sampling=True, export_optimize_animation_size=True)
        kept = hand_triangles(tier.data, hand_group_vertices(tier))
        if level in HANDS_WHOLE and kept < hands_full * 0.9:
            raise SystemExit("Tier %d lost its fingers: %d of %d hand triangles left" % (level, kept, hands_full))
        files.append({"name": path.name, "bytes": path.stat().st_size, "sha256": digest(path),
                      "triangles": len(tier.data.polygons), "hand_triangles": kept, "open_edges": torn, "texture": texture})
        body.hide_set(False)
        bpy.data.objects.remove(tier, do_unlink=True)
    report = {"schema": "imperathen.story-parent-build/v1", "person": args.person, "asset": person["asset"],
              "hand_triangles_as_delivered": hands_full,
              "edges_joining_two_fingers": bridges, "hands_moved_as_a_whole": sorted(together), "finger_care": fingers,
              "wrist_care": wrists, "forearm_turn_joints": forearms,
              "original_sha256": person["sha256"], "rigged_sha256": digest(args.rigged),
              "approved_surface": approved, "rigged_surface": built, "source_textures": sizes, "weld": welded,
              "joints": len(arm.data.bones), "clips": lengths, "strides_m": strides, "root_travel_m": travel, "stance_degrees_taken": stance,
              "hair_spike_vertices_laid": laid, "files": files,
              "note": "Skeleton, skin and clips are Meshy's rigging and animation of the approved original."}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=1) + "\n")
    print("STORY_PARENT_BUILD", json.dumps({"person": args.person, "clips": lengths, "files": [f["name"] for f in files]}))


if __name__ == "__main__":
    main()
