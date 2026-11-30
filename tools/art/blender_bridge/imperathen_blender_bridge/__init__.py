"""GPL-3.0-or-later. Continuum v0.2 data-inbox method, isolated for IMPERATHEN."""

import hashlib
import math
import queue
import ssl
import threading
import time
import urllib.request

import bpy
from bpy.props import BoolProperty, StringProperty
from mathutils import Vector

from .bridge_protocol import MAX_JOB_BYTES, parse_job

JOB_URL = (
    "https://raw.githubusercontent.com/Ullmann27/Imperathen/"
    "refs/heads/feature/imperathen-blender-production-20261130/"
    "tools/art/blender_bridge/jobs/current.json"
)
SYNC_SECONDS = 30.0
_results = queue.Queue()
_busy = False
_next_poll = 0.0


def _color(value):
    rgb = [int(value[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in rgb)


def fetch_job():
    request = urllib.request.Request(
        JOB_URL + "?v=" + str(time.time_ns()),
        headers={"User-Agent": "IMPERATHEN-Blender-Bridge/0.3", "Accept": "application/json"},
    )
    with urllib.request.urlopen(request, timeout=25, context=ssl.create_default_context()) as response:
        if not response.url.startswith("https://raw.githubusercontent.com/Ullmann27/Imperathen/"):
            raise ValueError("Unerwartetes GitHub-Ziel")
        raw = response.read(MAX_JOB_BYTES + 1)
    return parse_job(raw), hashlib.sha256(raw).hexdigest()


def _primitive(item, collection):
    kind = item["kind"]
    if kind == "cube":
        bpy.ops.mesh.primitive_cube_add(size=1)
    elif kind == "sphere":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=.5)
    elif kind == "ico":
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=.5)
    elif kind == "cylinder":
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=.5, depth=1)
    elif kind == "cone":
        bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=.5, radius2=0, depth=1)
    elif kind == "torus":
        bpy.ops.mesh.primitive_torus_add(major_segments=48, minor_segments=12, major_radius=.43, minor_radius=.07)
    elif kind == "plane":
        bpy.ops.mesh.primitive_plane_add(size=1)
    elif kind == "text":
        bpy.ops.object.text_add()
        bpy.context.object.data.body = item.get("text", item["name"])
        bpy.context.object.data.extrude = .008
    else:
        raise ValueError("Nicht implementierter Objekttyp")
    obj = bpy.context.object
    for existing in tuple(obj.users_collection):
        existing.objects.unlink(obj)
    collection.objects.link(obj)
    obj.name = item["name"]
    obj.location = item["location"]
    obj.rotation_euler = tuple(math.radians(v) for v in item["rotation"])
    obj.scale = item["size"]
    obj["bridge_item_name"] = item["name"]
    if kind == "cube" and item["bevel"]:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        bevel = obj.modifiers.new("Metric edge bevel", "BEVEL")
        bevel.width, bevel.segments = item["bevel"], 3
    mat = bpy.data.materials.new("IMPERATHEN_JOB_" + item["name"])
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*_color(item["color"]), 1)
    bsdf.inputs["Metallic"].default_value = item["metallic"]
    bsdf.inputs["Roughness"].default_value = item["roughness"]
    bsdf.inputs["Emission Color"].default_value = (*_color(item["color"]), 1)
    bsdf.inputs["Emission Strength"].default_value = item["emission"]
    obj.data.materials.append(mat)
    if item.get("spin"):
        obj.keyframe_insert(data_path="rotation_euler", frame=1)
        obj.rotation_euler.z += 2 * math.pi
        obj.keyframe_insert(data_path="rotation_euler", frame=121)
        obj.rotation_euler.z -= 2 * math.pi
    return obj


def apply_job(spec, digest):
    scene = bpy.context.scene
    for collection in bpy.data.collections:
        if collection.get("imperathen_job_id") == spec["job_id"]:
            if collection.get("imperathen_job_sha256") != digest:
                raise ValueError("job_id wiederverwendet; neuen Auftrag eindeutig benennen")
            return collection.name, False
    collection = bpy.data.collections.new("IMPERATHEN_JOB_" + spec["job_id"])
    scene.collection.children.link(collection)
    old_selection = list(bpy.context.selected_objects)
    old_active = bpy.context.view_layer.objects.active
    try:
        for item in spec["objects"]:
            _primitive(item, collection)
        for index, item in enumerate(spec["lights"]):
            data = bpy.data.lights.new("IMPERATHEN_JOB_LIGHT_" + str(index), "AREA")
            data.energy, data.color, data.size = item["power"], _color(item["color"]), 4
            obj = bpy.data.objects.new(data.name, data)
            collection.objects.link(obj)
            obj.location = item["location"]
            obj.rotation_euler = (Vector((0, 0, 1)) - obj.location).to_track_quat("-Z", "Y").to_euler()
        collection["imperathen_job_id"] = spec["job_id"]
        collection["imperathen_job_sha256"] = digest
        collection["source_url"] = JOB_URL
        scene["imperathen_last_job"] = spec["job_id"]
        return collection.name, True
    except Exception:
        for obj in list(collection.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(collection)
        raise
    finally:
        bpy.ops.object.select_all(action="DESELECT")
        for obj in old_selection:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = old_active


def _worker():
    try:
        _results.put((True, fetch_job()))
    except Exception as error:
        _results.put((False, type(error).__name__ + ": " + str(error)[:180]))


def start_fetch():
    global _busy
    if _busy:
        return False
    if not getattr(bpy.app, "online_access", True):
        bpy.context.window_manager.imperathen_bridge_status = "Blender-Onlinezugriff ist deaktiviert"
        return False
    _busy = True
    bpy.context.window_manager.imperathen_bridge_status = "GitHub-Auftrag wird geladen"
    threading.Thread(target=_worker, name="IMPERATHEN_GitHub_Read", daemon=True).start()
    return True


def poll_results():
    global _busy, _next_poll
    wm = bpy.context.window_manager
    try:
        ok, payload = _results.get_nowait()
    except queue.Empty:
        pass
    else:
        _busy = False
        try:
            if not ok:
                raise RuntimeError(payload)
            name, created = apply_job(*payload)
            wm.imperathen_bridge_status = ("Erstellt: " if created else "Bereits vorhanden: ") + name
        except Exception as error:
            wm.imperathen_bridge_status = "FEHLER: " + str(error)[:180]
    if wm and wm.imperathen_bridge_auto and time.monotonic() >= _next_poll and not _busy:
        _next_poll = time.monotonic() + SYNC_SECONDS
        start_fetch()
    return .3


class IMPERATHEN_OT_fetch(bpy.types.Operator):
    bl_idname = "imperathen_bridge.fetch_job"
    bl_label = "ChatGPT-Auftrag laden"

    def execute(self, context):
        return {"FINISHED"} if start_fetch() else {"CANCELLED"}


class IMPERATHEN_PT_bridge(bpy.types.Panel):
    bl_idname = "IMPERATHEN_PT_bridge"
    bl_label = "IMPERATHEN GitHub Bridge"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "IMPERATHEN"

    def draw(self, context):
        self.layout.operator("imperathen_bridge.fetch_job", icon="IMPORT")
        self.layout.prop(context.window_manager, "imperathen_bridge_auto", text="Alle 30 Sekunden prüfen")
        self.layout.label(text=context.window_manager.imperathen_bridge_status)


def register():
    for cls in (IMPERATHEN_OT_fetch, IMPERATHEN_PT_bridge):
        bpy.utils.register_class(cls)
    bpy.types.WindowManager.imperathen_bridge_auto = BoolProperty(default=False, options={"SKIP_SAVE"})
    bpy.types.WindowManager.imperathen_bridge_status = StringProperty(default="Bereit", options={"SKIP_SAVE"})
    bpy.app.timers.register(poll_results, first_interval=.3, persistent=True)


def unregister():
    if bpy.app.timers.is_registered(poll_results):
        bpy.app.timers.unregister(poll_results)
    for name in ("imperathen_bridge_auto", "imperathen_bridge_status"):
        delattr(bpy.types.WindowManager, name)
    for cls in (IMPERATHEN_PT_bridge, IMPERATHEN_OT_fetch):
        bpy.utils.unregister_class(cls)
