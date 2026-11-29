"""Build, test and render the standalone Fabrica01 in a clean Blender process.

blender --background --factory-startup --python-exit-code 1 --python \
  tools/art/valdora_fabrica01/build.py -- --output /absolute/new/fabrica01

An output must not exist. Existing sources, world buildings and previous
revisions are never opened or overwritten. The first engine test uses complete
render-mesh collision through the existing CharacterCore asset gate.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import math
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE))
from geometry import ASSET_ID, Workshop, engine_contract
from materials import TABERNA_SOURCE, create_materials
from polish import apply as apply_polish
from detail_review import render_details

spec = importlib.util.spec_from_file_location("imperathen_taberna_export_contract", HERE.parent / "valdora_taberna01/build.py")
shared = importlib.util.module_from_spec(spec)
spec.loader.exec_module(shared)
sys.path.insert(0, str(HERE.parent))
from inspect_meshy_glb import _parse_glb


def arguments() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--render-engine", choices=("cycles", "none"), default="cycles")
    parser.add_argument("--views", default="front,rear,side,three_quarter,cutaway,rear_cutaway")
    parser.add_argument("--width", type=int, default=1100)
    parser.add_argument("--height", type=int, default=820)
    parser.add_argument("--samples", type=int, default=32)
    parser.add_argument("--threads", type=int, default=4)
    parser.add_argument("--texture-size", type=int, choices=(256,512,1024,2048), default=1024)
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    views=args.views.split(",")
    if not views or len(set(views)) != len(views) or any(view not in shared.REVIEW_VIEWS for view in views):
        parser.error("Choose unique front,rear,side,three_quarter,cutaway views")
    if not 128 <= args.width <= 4096 or not 128 <= args.height <= 4096:
        parser.error("Image size must be 128..4096")
    if not 1 <= args.samples <= 4096 or not 1 <= args.threads <= 128:
        parser.error("Invalid render budget")
    args.include_blockout=False
    return args


def select_objects(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.hide_set(False)
        obj.select_set(True)
    bpy.context.view_layer.objects.active=next((obj for obj in objects if obj.type=="MESH"),objects[0])


def export_glb(path: Path, objects, *, animate=False) -> dict:
    select_objects(objects)
    options=dict(filepath=str(path), export_format="GLB", use_selection=True,
                 export_normals=True, export_tangents=True, export_texcoords=True,
                 export_yup=True, export_apply=False, export_animations=animate,
                 export_skins=False, export_cameras=False, export_lights=False,
                 export_morph=True, export_extras=True)
    if animate:
        properties=bpy.ops.export_scene.gltf.get_rna_type().properties
        if "export_animation_mode" not in properties or "export_anim_scene_split_object" not in properties:
            raise RuntimeError("Exporter lacks the tested combined scene-animation contract")
        options.update(export_animation_mode="SCENE", export_anim_scene_split_object=False,
                       export_frame_range=True, export_morph_animation=True)
    if "FINISHED" not in bpy.ops.export_scene.gltf(**options):
        raise RuntimeError("GLB export failed: "+path.name)
    report=shared.validate_glb(path)
    report["path"]=path.name
    return report


def evaluated_vertices(obj):
    evaluated=obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh=evaluated.to_mesh()
    try:
        return [evaluated.matrix_world @ vertex.co for vertex in mesh.vertices]
    finally:
        evaluated.to_mesh_clear()


def authoring_tests(workshop: Workshop) -> dict:
    tests=[]
    def check(name, passed, **evidence):
        tests.append({"id":name,"passed":bool(passed),**evidence})
        if not passed:
            raise RuntimeError("Fabrica authoring test failed: "+name)
    check("no_duplicate_asset_ids",len({obj["asset_id"] for obj in workshop.objects})==len(workshop.objects))
    check("separate_interactive_tools",len(workshop.tools)==8 and all(root.type=="EMPTY" for root in workshop.tools))
    for root in workshop.tools:
        children=list(root.children_recursive)
        meshes=[obj for obj in children if obj.type=="MESH"]
        socket=[obj for obj in children if obj.get("canonical_marker")=="SOCKET_RIGHT_HAND"]
        check(root.name+"_socket",len(socket)==1 and socket[0].parent==root and socket[0].location.length<1e-8,
              socket="SOCKET_RIGHT_HAND",frame="Blender Z-up, glTF/Godot Y-up; authored grip at local origin")
        check(root.name+"_independent_geometry",bool(meshes) and all(obj in root.children_recursive for obj in meshes),
              mesh_nodes=len(meshes))
    invalid=[]
    nonfinite=[]
    for obj in workshop.objects:
        mesh=obj.data
        if not mesh.uv_layers:
            invalid.append(obj.name)
        if any(not all(math.isfinite(v) for v in vertex.co) for vertex in mesh.vertices):
            nonfinite.append(obj.name)
        mesh.calc_loop_triangles()
        mesh.calc_tangents(uvmap=mesh.uv_layers.active.name)
        if any(not all(math.isfinite(v) for v in loop.tangent) or loop.tangent.length < .5 for loop in mesh.loops):
            invalid.append(obj.name)
        mesh.free_tangents()
    check("finite_geometry_and_tangents",not invalid and not nonfinite,bad_tangents=invalid,nonfinite=nonfinite)
    foundation=bpy.data.objects["fabrica01_foundation"]
    floor=bpy.data.objects["fabrica01_working_floor"]
    foundation_top=max((foundation.matrix_world@vertex.co).z for vertex in foundation.data.vertices)
    mortar_points=[floor.matrix_world@floor.data.vertices[index].co for poly in floor.data.polygons
                   if floor.data.materials[poly.material_index].name in {"FAB_mortar","FAB_mortar_SurfaceWear"}
                   for index in poly.vertices]
    mortar_top=max(point.z for point in mortar_points)
    check("floor_layers_do_not_z_fight",foundation_top < mortar_top-.02 and mortar_top < -.02,
          foundation_top_m=foundation_top,mortar_top_m=mortar_top,paving_top_design_m=0.0)
    for name,at in (("fabrica01_roof_boarding",(2.5,-2.6,1.65)),
                    ("fabrica01_roof_boarding",(-2.5,-2.6,1.65)),
                    ("fabrica01_roof_boarding",(1.5,2.5,1.65)),
                    ("fabrica01_vent_boarding",(-2.6,2.0,3.70))):
        obj=bpy.data.objects[name]
        hit,point,normal,index=obj.ray_cast(Vector(at),Vector((0,0,1)),distance=4.0)
        check("roof_underside_"+name+"_"+str(at),hit and normal.z<-.5,
              origin_blender=list(at),hit=bool(hit),normal=list(normal),point=list(point))
    opening_from=Vector((-2.6,2.3,3.45))
    blocked=[]
    for name in ("fabrica01_roof_boarding","fabrica01_tiled_roof","fabrica01_roof_rafters"):
        if bpy.data.objects[name].ray_cast(opening_from,Vector((0,0,1)),distance=.80)[0]:
            blocked.append(name)
    check("smoke_aperture_remains_physically_open",not blocked,blocked_by=blocked)
    bags=[obj for obj in workshop.objects if obj.data.shape_keys]
    check("two_real_bellows_shape_keys",len(bags)==2 and all("Bellows_Open" in obj.data.shape_keys.key_blocks for obj in bags))
    bpy.context.scene.frame_set(1)
    start={obj.name:evaluated_vertices(obj) for obj in bags}
    bpy.context.scene.frame_set(13)
    middle={obj.name:evaluated_vertices(obj) for obj in bags}
    displacements={name:max((a-b).length for a,b in zip(points,middle[name])) for name,points in start.items()}
    check("bellows_deformation_measured",all(.10 < value < .40 for value in displacements.values()),maximum_displacement_m=displacements)
    bpy.context.scene.frame_set(49)
    closing={obj.name:evaluated_vertices(obj) for obj in bags}
    errors={name:max((a-b).length for a,b in zip(points,closing[name])) for name,points in start.items()}
    check("bellows_cycle_returns_to_start",all(value < 1e-6 for value in errors.values()),closing_error_m=errors)
    for frame in range(1,50):
        bpy.context.scene.frame_set(frame)
        check_values=[obj.data.shape_keys.key_blocks["Bellows_Open"].value for obj in bags]
        if any(value < -1e-6 or value > 1+1e-6 for value in check_values):
            raise RuntimeError("Bellows animation overshoots its authored envelope")
    check("bellows_no_keyframe_overshoot",True,sampled_frames=49)
    bpy.context.scene.frame_set(1)
    return {"tests":len(tests),"failures":0,"records":tests,
            "collision_acceptance":"SEPARATE_REAL_CHARACTERCORE_GATE_REQUIRED"}


def individual_asset(root, output: Path, *, animated=False):
    objects=[root,*root.children_recursive]
    original_matrix=root.matrix_world.copy()
    names={obj:obj.name for obj in objects}
    try:
        root.matrix_world=Matrix.Identity(4)
        for obj in objects:
            canonical=obj.get("canonical_marker")
            if canonical:
                obj.name=canonical
                if obj.name != canonical:
                    raise RuntimeError("Socket name collision: "+canonical)
        bpy.context.view_layer.update()
        result=export_glb(output,objects,animate=animated)
        doc,_=_parse_glb(output)
        result["named_markers"]=[node["name"] for node in doc["nodes"] if node.get("name","").startswith(("SOCKET_","Handle_","Secondary_"))]
        if not animated and result["named_markers"].count("SOCKET_RIGHT_HAND") != 1:
            raise RuntimeError("Individual tool export lost the actual equipment socket")
        if animated:
            channels=[channel for animation in doc.get("animations",[]) for channel in animation.get("channels",[])]
            paths={channel["target"]["path"] for channel in channels}
            if not {"rotation","weights"} <= paths or len(doc.get("animations",[])) != 1:
                raise RuntimeError("Bellows export did not contain one combined rotation/morph clip")
            result["animation_channels"]=len(channels)
            result["animation_paths"]=sorted(paths)
        return result
    finally:
        root.matrix_world=original_matrix
        for obj,name in names.items():
            obj.name=name
        bpy.context.view_layer.update()
        if max(abs(a-b) for row_a,row_b in zip(root.matrix_world,original_matrix) for a,b in zip(row_a,row_b)) > 1e-6:
            raise RuntimeError("Individual export changed the building placement")


def save_studio(scene):
    world=bpy.data.worlds.new("Fabrica01 Neutral 5500K")
    world.use_nodes=True
    temperature=world.node_tree.nodes.new("ShaderNodeBlackbody")
    temperature.inputs["Temperature"].default_value=5500
    background=world.node_tree.nodes.get("Background")
    world.node_tree.links.new(temperature.outputs["Color"],background.inputs["Color"])
    background.inputs["Strength"].default_value=.8
    scene.world=world
    camera_data=bpy.data.cameras.new("Fabrica01_50mm")
    camera=bpy.data.objects.new("Fabrica01_50mm",camera_data)
    scene.collection.objects.link(camera)
    camera.location=(16,-20,13)
    camera.rotation_euler=(Vector((0,0,2))-camera.location).to_track_quat("-Z","Y").to_euler()
    camera_data.lens=50
    camera_data.dof.use_dof=True
    camera_data.dof.aperture_fstop=11
    camera_data.dof.focus_distance=(camera.location-Vector((0,0,2))).length
    scene.camera=camera


def verify_surface_colors(path: Path, required: list[str]) -> list[dict]:
    """Check actual exported COLOR_0 bytes, never Blender preview metadata."""
    doc, binary = _parse_glb(path)
    meshes = {node["name"]: doc["meshes"][node["mesh"]]
              for node in doc["nodes"] if "mesh" in node}
    result = []
    for name in required:
        if name not in meshes:
            raise RuntimeError("Weathered mesh missing from GLB: " + name)
        values = []
        corner_count = 0
        for primitive in meshes[name]["primitives"]:
            if "COLOR_0" not in primitive["attributes"]:
                raise RuntimeError("GLB lost a required COLOR_0 attribute: " + name)
            accessor = doc["accessors"][primitive["attributes"]["COLOR_0"]]
            if "sparse" in accessor or accessor["type"] not in {"VEC3", "VEC4"}:
                raise RuntimeError("Unsupported color accessor in production export")
            components = 3 if accessor["type"] == "VEC3" else 4
            kind = accessor["componentType"]
            if kind == 5126:
                code, size, divisor = "f", 4, 1.0
            elif kind in {5121, 5123} and accessor.get("normalized"):
                code, size, divisor = ("B", 1, 255.0) if kind == 5121 else ("H", 2, 65535.0)
            else:
                raise RuntimeError("Invalid glTF vertex color component encoding")
            view = doc["bufferViews"][accessor["bufferView"]]
            start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
            stride = view.get("byteStride", components * size)
            for i in range(accessor["count"]):
                rgba = struct.unpack_from("<" + code * components, binary, start + i * stride)
                values.extend(value / divisor for value in rgba[:3])
            corner_count += accessor["count"]
        if not values or any(not math.isfinite(value) or value < 0 or value > 1 for value in values):
            raise RuntimeError("Invalid actual GLB surface colors: " + name)
        if max(values) - min(values) < .025 or min(values) > .93:
            raise RuntimeError("GLB surface colors are white or have no intended variation: " + name)
        result.append({"mesh": name, "attribute": "COLOR_0", "vertices": corner_count,
                       "minimum": min(values), "maximum": max(values), "encoding": "linear"})
    return result


def main():
    args=arguments()
    if not bpy.app.background or bpy.data.filepath or "--factory-startup" not in sys.argv:
        raise RuntimeError("A fresh --background --factory-startup Blender process is mandatory")
    if not (4,3,0) <= bpy.app.version < (6,0,0):
        raise RuntimeError("Requires Blender 4.3+ or 5.x; this run records its actual version")
    output=args.output.resolve()
    output.mkdir(parents=True,exist_ok=False)
    sources=[HERE/"build.py",HERE/"geometry.py",HERE/"materials.py",HERE/"polish.py",HERE/"detail_review.py",HERE/"surface_orientation.py",TABERNA_SOURCE,
             HERE.parent/"valdora_taberna01/build.py",ROOT/"art/architecture/valdora_family/family_kit.py",
             ROOT/"art/architecture/valdora_family/family_forge.py"]
    hashes={str(path.relative_to(ROOT)):shared.sha256(path) for path in sources}
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj,do_unlink=True)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)
    scene=bpy.context.scene
    scene.name="Fabrica01_Bellows_Pump"
    scene.unit_settings.system="METRIC"
    scene.unit_settings.scale_length=1
    materials,material_report=create_materials(output/"textures",args.texture_size)
    workshop=Workshop(materials)
    geometry=workshop.build()
    polish=apply_polish(workshop,output/"textures")
    material_report.extend(polish["materials"])
    geometry["assemblies"]=len(workshop.objects)
    authoring=authoring_tests(workshop)
    objects=list(scene.objects)
    glb=output/(ASSET_ID+".glb")
    binary=export_glb(glb,objects)
    exported_colors=verify_surface_colors(glb,polish["required_vertex_color_meshes"])
    contract=engine_contract(binary)
    contract["required_vertex_color_meshes"]=polish["required_vertex_color_meshes"]
    (output/"engine_contract.json").write_text(json.dumps(contract,indent=2)+"\n")
    print("FABRICA01_ENGINE_ASSET_READY "+str(glb),flush=True)
    tool_directory=output/"reusable_assets"
    tool_directory.mkdir()
    reusable=[]
    for root in workshop.tools:
        reusable.append(individual_asset(root,tool_directory/(root.name+".glb")))
    bellows=individual_asset(workshop.bellows_root,tool_directory/"fabrica01_double_bellows.glb",animated=True)
    review=shared.TechnicalReview(output,args)
    review(scene,"textured")
    for record in review.records:
        if record.get("file"):
            old=output/record["file"]
            name=record["file"].replace("taberna01_textured_","fabrica01_")
            old.rename(output/name)
            record["file"]=name
    review.records.extend(render_details(scene,workshop,output,args,shared))
    save_studio(scene)
    bpy.context.preferences.filepaths.save_version=0
    blend=output/(ASSET_ID+".blend")
    if "FINISHED" not in bpy.ops.wm.save_as_mainfile(filepath=str(blend),compress=True):
        raise RuntimeError("Editable Blender save failed")
    if any(shared.sha256(path)!=hashes[str(path.relative_to(ROOT))] for path in sources):
        raise RuntimeError("An authoring source changed during the build; keep this output as an unaccepted diagnostic")
    report={"schema":"imperathen-fabrica01-production-1","asset_id":ASSET_ID,
            "revision":3,"reconstruction_run":"r6_authored_surface_orientation_fix",
            "blender_version":bpy.app.version_string,"source_sha256":hashes,
            "geometry":geometry,"materials":material_report,"authoring_tests":authoring,
            "polish":polish,"exported_vertex_colors":exported_colors,
            "final_export":binary,"reusable_tools":reusable,"animated_bellows":bellows,
            "review_renders":review.records,"blend_sha256":shared.sha256(blend),
            "scope":"New standalone workshop family; existing placed village buildings unchanged",
            "provenance":"Original IMPERATHEN procedural authoring and existing project-owned geometry helpers; no external scan, generation, upload or purchased asset",
            "acceptance":{"historical":"REVIEW_REQUIRED","geometry":"PASS","uv_tangents":"PASS",
                          "pbr_channels":"PASS","individual_tool_export":"PASS","bellows_deformation":"PASS",
                          "linear_vertex_color_export":"PASS","workbench_grain_direction":"PASS",
                          "godot":"SEPARATE_GATE_REQUIRED","android":"NOT_TESTED","visual":"NOT_ACCEPTED",
                          "gameplay_inventory_reservations":"NOT_INTEGRATED","lod":"NOT_YET_AUTHORED"}}
    (output/"build_report.json").write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
    (output/"SHA256SUMS.txt").write_text("".join(f"{shared.sha256(path)}  {path.relative_to(output)}\n" for path in sorted(output.rglob("*")) if path.is_file()))
    print("FABRICA01_BUILD_PASS "+json.dumps({key:binary[key] for key in ("triangles","meshes","materials","primitives","sha256")}),flush=True)


if __name__=="__main__":
    main()
