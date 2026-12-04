import bpy, sys
from mathutils import Vector
src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
print("OBJECTS", [(o.name, o.type) for o in bpy.context.scene.objects])
body = meshes[0]
arm.data.pose_position = "REST"
bpy.context.view_layer.update()
for mod in list(body.modifiers):
    body.modifiers.remove(mod)
world = body.matrix_world.copy()
body.parent = None
body.matrix_world = world
body.vertex_groups.clear()
pts = [body.matrix_world @ v.co for v in body.data.vertices]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
print("BOUNDS", [round(v, 3) for v in lo], [round(v, 3) for v in hi], "tris", sum(len(p.vertices) - 2 for p in body.data.polygons), "materials", [m.name for m in body.data.materials])
for o in list(bpy.context.scene.objects):
    if o is not body:
        bpy.data.objects.remove(o)
bpy.ops.object.select_all(action="DESELECT"); body.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_skins=False, export_image_format="JPEG", export_jpeg_quality=90)
import os; print("WROTE", os.path.getsize(out))
