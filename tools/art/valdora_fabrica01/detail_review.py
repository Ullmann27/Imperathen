"""Neutral tight detail renders from temporary copies of the actual workshop.

The camera fits the projected hot-work/furniture bounds at 50 mm. Surrounding
floor and wall context does not enlarge the framing. Context crops affect only
temporary copies; production geometry and all export files remain unchanged.
"""
from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


def _crop_context(obj, planes) -> None:
    bm = bmesh.new()
    try:
        bm.from_mesh(obj.data)
        inverse = obj.matrix_world.inverted()
        normal_transform = obj.matrix_world.to_3x3().transposed()
        for point, normal in planes:
            bmesh.ops.bisect_plane(
                bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
                dist=1e-7, plane_co=inverse @ Vector(point),
                plane_no=(normal_transform @ Vector(normal)).normalized(),
                clear_outer=True, clear_inner=False,
            )
        if not bm.faces:
            raise RuntimeError("Detail context crop removed all geometry")
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bm.to_mesh(obj.data)
    finally:
        bm.free()
    obj.data.update()


def _camera_frame(camera, focus, direction, width: int, height: int) -> dict:
    points = [obj.matrix_world @ Vector(corner) for obj in focus for corner in obj.bound_box]
    lower = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    upper = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    centre = (lower + upper) * .5
    direction = Vector(direction).normalized()
    orientation = (-direction).to_track_quat("-Z", "Y")
    right = orientation @ Vector((1, 0, 0))
    up = orientation @ Vector((0, 1, 0))
    tan_x = 36.0 / (2.0 * 50.0)
    tan_y = tan_x * height / width
    # Solve the camera-plane centring intervals at each distance. Fitting
    # symmetrically around a world AABB can leave a large unused image margin
    # in a three-quarter perspective even when every corner is in frame.
    coordinates = [((p-centre).dot(right), (p-centre).dot(up), (p-centre).dot(direction))
                   for p in points]
    border = 1.0 / 1.06

    def intervals(distance):
        x_low = max(x - tan_x * (distance-z) * border for x,y,z in coordinates)
        x_high = min(x + tan_x * (distance-z) * border for x,y,z in coordinates)
        y_low = max(y - tan_y * (distance-z) * border for x,y,z in coordinates)
        y_high = min(y + tan_y * (distance-z) * border for x,y,z in coordinates)
        return x_low, x_high, y_low, y_high

    lower_distance = max(z for x,y,z in coordinates) + .051
    upper_distance = max(lower_distance * 2.0, 1.0)
    for _ in range(32):
        bounds = intervals(upper_distance)
        if bounds[0] <= bounds[1] and bounds[2] <= bounds[3]:
            break
        upper_distance *= 2.0
    else:
        raise RuntimeError("No finite detail-camera framing interval")
    for _ in range(64):
        candidate = (lower_distance + upper_distance) * .5
        bounds = intervals(candidate)
        if bounds[0] <= bounds[1] and bounds[2] <= bounds[3]:
            upper_distance = candidate
        else:
            lower_distance = candidate
    distance = upper_distance + 1e-6
    bounds = intervals(distance)
    centre += right * ((bounds[0]+bounds[1]) * .5) + up * ((bounds[2]+bounds[3]) * .5)
    camera.location = centre + direction * distance
    camera.rotation_euler = orientation.to_euler()
    camera.data.dof.focus_distance = distance
    projected = []
    for point in points:
        offset = point - centre
        depth = distance - offset.dot(direction)
        if depth <= .05:
            raise RuntimeError("Detail camera intersects a focus assembly")
        projected.append((offset.dot(right) / (depth * tan_x), offset.dot(up) / (depth * tan_y)))
    occupied = [(max(v[i] for v in projected)-min(v[i] for v in projected)) * .5 for i in range(2)]
    if max(occupied) < .85 or any(abs(value) > 1.0 for p in projected for value in p):
        raise RuntimeError("Detail camera failed its actual projected framing check: " + str(occupied))
    return {"focus_bounds_m": [list(lower), list(upper)],
            "projected_occupancy_fraction": occupied,
            "camera_location_blender_m": list(camera.location),
            "camera_target_blender_m": list(centre), "focus_distance_m": distance}


def render_details(source_scene, workshop, output: Path, args, shared) -> list[dict]:
    if args.render_engine == "none":
        return [{"stage": name, "status": "NOT_REQUESTED"} for name in ("hot_work_detail", "workbench_detail")]
    source_scene.frame_set(1)
    bpy.context.view_layer.update()
    hot = [obj for obj in workshop.objects if any(col.name == "08_Hot_Work" for col in obj.users_collection)
           and obj.name not in {"fabrica01_quench_trough", "fabrica01_quench_water"}]
    bench_names = {"fabrica01_workbench", "fabrica01_tool_rack", "fabrica01_folded_linen",
                   "fabrica01_nails_and_fittings", "fabrica01_workshop_jug_3"}
    cold = [obj for obj in workshop.objects if obj.name in bench_names or obj.name.startswith("fabrica01_workpiece_")]
    for root in workshop.tools:
        if root.name != "fabrica01_hearth_poker":
            cold.extend(obj for obj in root.children_recursive if obj.type == "MESH")
    contexts = [bpy.data.objects[name] for name in
                ("fabrica01_working_floor", "fabrica01_back", "fabrica01_back_socle")]
    records = []
    previous_scene = bpy.context.window.scene
    for stage, subjects, context, direction in (
        ("hot_work_detail", hot, contexts, (1.0, -1.45, .85)),
        ("workbench_detail", cold, [], (-1.0, -.45, .48)),
    ):
        scene = bpy.data.scenes.new("Fabrica01_" + stage + "_Temporary")
        cloned_objects, cloned_meshes = [], []
        lights, cameras, worlds = [], [], []
        original_state = {obj: (obj.data, obj.matrix_world.copy(), len(obj.data.vertices))
                          for obj in subjects + context}
        try:
            for original in subjects + context:
                clone = original.copy()
                clone.data = original.data.copy()
                clone.animation_data_clear()
                clone.parent = None
                clone.matrix_world = original.matrix_world.copy()
                scene.collection.objects.link(clone)
                cloned_objects.append(clone)
                cloned_meshes.append(clone.data)
                if original in context:
                    planes = [((-4.30, 0, 0), (-1, 0, 0)), ((-.95, 0, 0), (1, 0, 0))]
                    if original.name == "fabrica01_working_floor":
                        planes += [((0, -1.0, 0), (0, -1, 0)), ((0, 4.08, 0), (0, 1, 0))]
                    _crop_context(clone, planes)
            bpy.context.window.scene = scene
            scene.frame_set(1)
            bpy.context.view_layer.update()
            camera_data = bpy.data.cameras.new("Fabrica01_Detail_50mm")
            cameras.append(camera_data)
            camera = bpy.data.objects.new("Fabrica01_Detail_50mm", camera_data)
            scene.collection.objects.link(camera)
            cloned_objects.append(camera)
            camera_data.lens = 50.0
            camera_data.sensor_width = 36.0
            camera_data.sensor_fit = "HORIZONTAL"
            camera_data.clip_start = .05
            camera_data.clip_end = 500.0
            camera_data.dof.use_dof = True
            camera_data.dof.aperture_fstop = 11.0
            frame = _camera_frame(camera, cloned_objects[:len(subjects)], direction, args.width, args.height)
            scene.camera = camera
            world = bpy.data.worlds.new("Fabrica01_Detail_5500K")
            worlds.append(world)
            world.use_nodes = True
            blackbody = world.node_tree.nodes.new("ShaderNodeBlackbody")
            blackbody.inputs["Temperature"].default_value = 5500.0
            background = world.node_tree.nodes.get("Background")
            world.node_tree.links.new(blackbody.outputs["Color"], background.inputs["Color"])
            background.inputs["Strength"].default_value = .8
            scene.world = world
            light_data = bpy.data.lights.new("Fabrica01_Detail_Softbox", "AREA")
            lights.append(light_data)
            light_data.energy = 800.0
            light_data.shape = "DISK"
            light_data.size = 6.0
            light_data.use_nodes = True
            emission = light_data.node_tree.nodes.get("Emission")
            if emission is not None:
                temperature = light_data.node_tree.nodes.new("ShaderNodeBlackbody")
                temperature.inputs["Temperature"].default_value = 5500.0
                light_data.node_tree.links.new(temperature.outputs["Color"], emission.inputs["Color"])
            light = bpy.data.objects.new("Fabrica01_Detail_Softbox", light_data)
            scene.collection.objects.link(light)
            cloned_objects.append(light)
            target = Vector(frame["camera_target_blender_m"])
            light.location = target + Vector((-4, -5, 7))
            light.rotation_euler = (target - light.location).to_track_quat("-Z", "Y").to_euler()
            renderer = shared.configure_engine(scene, args.render_engine, args.samples)
            scene.render.resolution_x = args.width
            scene.render.resolution_y = args.height
            scene.render.resolution_percentage = 100
            scene.render.threads_mode = "FIXED"
            scene.render.threads = args.threads
            scene.render.image_settings.file_format = "PNG"
            scene.render.image_settings.color_mode = "RGB"
            scene.render.film_transparent = False
            scene.view_settings.view_transform = "AgX"
            path = output / ("fabrica01_" + stage + ".png")
            if path.exists():
                raise RuntimeError("Refusing to replace an existing review render")
            scene.render.filepath = str(path)
            bpy.ops.render.render(write_still=True)
            if not path.is_file() or path.stat().st_size == 0:
                raise RuntimeError("Missing actual detail render")
            records.append({"stage": stage, "view": stage, "status": "RENDERED_NOT_VISUALLY_ACCEPTED",
                            "file": path.name, "sha256": shared.sha256(path), "renderer": renderer,
                            "resolution": [args.width, args.height], "samples": args.samples,
                            "camera_lens_mm": 50.0, "f_stop": 11.0, "lighting_kelvin": 5500,
                            "focus_meshes": [obj.name for obj in subjects],
                            "context_copies_cropped": [obj.name for obj in context],
                            "production_geometry_modified": False, "framing": frame})
        finally:
            bpy.context.window.scene = previous_scene
            for obj in cloned_objects:
                bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.scenes.remove(scene)
            for mesh in cloned_meshes:
                bpy.data.meshes.remove(mesh)
            for data in cameras:
                bpy.data.cameras.remove(data)
            for data in lights:
                bpy.data.lights.remove(data)
            for world in worlds:
                bpy.data.worlds.remove(world)
            for obj, (mesh, matrix, vertices) in original_state.items():
                if obj.data != mesh or len(mesh.vertices) != vertices or any(
                    abs(a-b) > 1e-8 for row_a, row_b in zip(obj.matrix_world, matrix)
                    for a, b in zip(row_a, row_b)
                ):
                    raise RuntimeError("Temporary detail review changed a production assembly")
    return records
