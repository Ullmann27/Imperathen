"""Refine the hash-bound R3 source without rebuilding its meshes or animation."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import struct
import sys
from types import SimpleNamespace

import bpy
import numpy as np
from mathutils import Vector

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
spec=importlib.util.spec_from_file_location('fabrica_production',HERE/'build.py')
production=importlib.util.module_from_spec(spec)
spec.loader.exec_module(production)
shared=production.shared
SOURCE_SHA='a67d8fe67c26d8c75939ad6bce459399a736376627810816f3c417f0c47b57a8'
WOOD={'FAB_oak','FAB_oak_SurfaceWear','FAB_oak_contact_wear_SurfaceWear'}
U_ALIGNED={'fabrica01_workbench','fabrica01_roof_boarding','fabrica01_vent_boarding'}


def snapshot():
    records={}
    for obj in sorted(bpy.context.scene.objects,key=lambda o:o.name):
        if obj.type not in {'MESH','EMPTY'}:
            continue
        item={'type':obj.type,'parent':obj.parent.name if obj.parent else None,
              'matrix':[list(row) for row in obj.matrix_world],
              'marker':obj.get('canonical_marker')}
        if obj.type=='MESH':
            mesh=obj.data
            data=np.empty(len(mesh.vertices)*3,dtype=np.float32)
            mesh.vertices.foreach_get('co',data)
            geometry=hashlib.sha256(data.tobytes())
            for face in mesh.polygons:
                geometry.update(struct.pack('<III',face.loop_start,face.loop_total,face.material_index))
            vertices=np.empty(len(mesh.loops),dtype=np.int32)
            mesh.loops.foreach_get('vertex_index',vertices)
            geometry.update(vertices.tobytes())
            item['geometry_sha256']=geometry.hexdigest()
            item['materials']=[m.name for m in mesh.materials]
            item['colors']={a.name:hashlib.sha256(np.array([list(v.color) for v in a.data],dtype=np.float32).tobytes()).hexdigest() for a in mesh.color_attributes}
            item['shape_keys']={k.name:hashlib.sha256(np.array([list(v.co) for v in k.data],dtype=np.float32).tobytes()).hexdigest() for k in mesh.shape_keys.key_blocks} if mesh.shape_keys else {}
        records[obj.name]=item
    actions={a.name:[{'path':f.data_path,'index':f.array_index,
                      'keys':[[*k.co,*k.handle_left,*k.handle_right,k.interpolation] for k in f.keyframe_points]}
                     for f in a.fcurves] for a in bpy.data.actions}
    return {'objects':records,'actions':actions}


def grain_checks():
    results=[]
    for name,axis,selector in (
        ('fabrica01_tool_rack',Vector((0,1,0)),lambda p,n:abs(n.x)>.99),
        ('fabrica01_workbench',Vector((0,1,0)),lambda p,n:p.z>.94 and n.z>.99),
    ):
        obj=bpy.data.objects[name]
        mesh=obj.data
        mesh.calc_tangents(uvmap=mesh.uv_layers.active.name)
        values=[]
        for face in mesh.polygons:
            if mesh.materials[face.material_index].name not in WOOD:
                continue
            p=obj.matrix_world@face.center
            n=(obj.matrix_world.to_3x3()@face.normal).normalized()
            if selector(p,n):
                values.extend(abs((obj.matrix_world.to_3x3()@mesh.loops[i].tangent).normalized().dot(axis)) for i in face.loop_indices)
        assert values and min(values)>.97,(name,min(values) if values else None)
        results.append({'mesh':name,'corners':len(values),'minimum_alignment':min(values)})
        mesh.free_tangents()
    return results


def export_individual_preserved(root, path, animated=False):
    fields=('location','rotation_euler','rotation_quaternion','rotation_axis_angle','scale')
    transform={name:tuple(getattr(root,name)) for name in fields}
    try:
        return production.individual_asset(root,path,animated=animated)
    finally:
        for name,value in transform.items():
            setattr(root,name,value)
        bpy.context.view_layer.update()


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--source',required=True,type=Path)
    parser.add_argument('--textures',required=True,type=Path)
    parser.add_argument('--output',required=True,type=Path)
    parser.add_argument('--samples',type=int,default=96)
    parser.add_argument('--width',type=int,default=1600)
    parser.add_argument('--height',type=int,default=1200)
    parser.add_argument('--threads',type=int,default=8)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    source=args.source.resolve(strict=True)
    assert shared.sha256(source)==SOURCE_SHA,'Unexpected source revision'
    out=args.output.resolve()
    out.mkdir(parents=True,exist_ok=False)
    shutil.copytree(source.parent/'textures',out/'textures')
    for path in args.textures.iterdir():
        shutil.copy2(path,out/'textures'/path.name)
    provenance=json.loads((out/'textures/wood_provenance.json').read_text())
    bpy.ops.wm.open_mainfile(filepath=str(source))
    scene=bpy.context.scene
    scene.frame_set(1)
    bpy.context.view_layer.update()
    before=snapshot()
    images={}
    for channel,record in provenance['files'].items():
        path=out/'textures'/record['file']
        assert shared.sha256(path)==record['sha256']
        image=bpy.data.images.load(str(path),check_existing=False)
        image.name='FAB_R4_Wood_'+channel
        image.colorspace_settings.name='sRGB' if 'albedo' in channel else 'Non-Color'
        image.pack()
        assert image.packed_file
        images[channel]=image
    for name in WOOD:
        material=bpy.data.materials[name]
        for node in material.node_tree.nodes:
            if node.type=='TEX_IMAGE' and node.image:
                old=node.image.name
                channel='albedo' if old.endswith('_albedo') else 'normal' if old.endswith('_normal') else 'orm'
                if channel=='albedo' and 'contact_wear' in name:
                    channel='contact_albedo'
                node.image=images[channel]
        material['source_material']=provenance['source']
        material['source_license']='CC0-1.0'
        material['refinement_revision']=4
    uv_changes=[]
    for obj in scene.objects:
        if obj.type!='MESH' or not any(m.name in WOOD for m in obj.data.materials):
            continue
        uv=obj.data.uv_layers.active.data
        offset=hashlib.sha256(obj.name.encode()).digest()
        shift=(offset[0]/255,offset[1]/255)
        changed=0
        for face in obj.data.polygons:
            if obj.data.materials[face.material_index].name not in WOOD:
                continue
            for index in face.loop_indices:
                u,v=uv[index].uv
                if obj.name not in U_ALIGNED:
                    u,v=v,u
                uv[index].uv=(u/provenance['texture_width_m']+shift[0],v/provenance['texture_width_m']+shift[1])
                changed+=1
        uv_changes.append({'mesh':obj.name,'wood_corners':changed,'swapped':obj.name not in U_ALIGNED,
                           'repeat_width_m':provenance['texture_width_m'],'offset':shift})
    assert before==snapshot(),'Geometry, transforms, color masks or animation changed'
    workshop=SimpleNamespace(objects=[o for o in scene.objects if o.type=='MESH'],
        tools=[o for o in scene.objects if o.type=='EMPTY' and any(c.name=='11_Tools' for c in o.users_collection) and o.parent is None],
        bellows_root=bpy.data.objects['fabrica01_bellows'])
    authoring=production.authoring_tests(workshop)
    grain=grain_checks()
    export_objects=[o for o in scene.objects if o.type in {'MESH','EMPTY'}]
    glb=out/'valdora_fabrica_01_r4.glb'
    binary=production.export_glb(glb,export_objects)
    assert (binary['meshes'],binary['primitives'],binary['triangles'],binary['materials'])==(82,113,67267,24),binary
    contract=json.loads((source.parent/'engine_contract.json').read_text())
    (out/'engine_contract.json').write_text(json.dumps(contract,indent=2)+'\n')
    colors=production.verify_surface_colors(glb,contract['required_vertex_color_meshes'])
    tools=out/'reusable_assets'
    tools.mkdir()
    reusable=[export_individual_preserved(root,tools/(root.name+'.glb')) for root in workshop.tools]
    bellows=export_individual_preserved(workshop.bellows_root,tools/'fabrica01_double_bellows.glb',animated=True)
    assert bellows['animation_channels']==4
    scene.frame_set(1)
    bpy.context.view_layer.update()
    after_export=snapshot()
    if before!=after_export:
        (out/'export_guard_before.json').write_text(json.dumps(before,indent=2)+'\n')
        (out/'export_guard_after.json').write_text(json.dumps(after_export,indent=2)+'\n')
        raise AssertionError('Export altered source geometry or animation')
    args.render_engine='cycles'
    args.include_blockout=False
    args.views='three_quarter,cutaway,rear_cutaway'
    review=shared.TechnicalReview(out,args)
    review(scene,'r4')
    for record in review.records:
        old=out/record['file']
        name=record['file'].replace('taberna01_r4_','fabrica01_r4_')
        old.rename(out/name)
        record['file']=name
    review.records.extend(production.render_details(scene,workshop,out,args,shared))
    scene.frame_set(1)
    bpy.context.view_layer.update()
    assert before==snapshot(),'Render altered production source'
    bpy.context.preferences.filepaths.save_version=0
    blend=out/'valdora_fabrica_01_r4.blend'
    bpy.ops.wm.save_as_mainfile(filepath=str(blend),compress=True)
    assert shared.sha256(source)==SOURCE_SHA
    report={'schema':'imperathen-fabrica01-material-refinement-1','revision':4,
            'asset_id':'valdora_fabrica_01','blender':bpy.app.version_string,
            'source_blend_sha256':SOURCE_SHA,'source_original_unchanged':True,
            'geometry_transforms_shape_keys_actions_vertex_colors_unchanged':True,
            'uv_changes':uv_changes,'grain_checks':grain,'authoring_tests':authoring,
            'provenance':provenance,'final_export':binary,'exported_vertex_colors':colors,
            'reusable_tools':reusable,'animated_bellows':bellows,'review_renders':review.records,
            'blend_sha256':shared.sha256(blend),'source_snapshot':before,
            'remaining_gates':['stone/brick repetition','historical detail acceptance','LOD','Android','gameplay placement'],
            'visual_acceptance':'REQUIRES_ACTUAL_IMAGE_INSPECTION','godot':'SEPARATE_GATE_REQUIRED'}
    (out/'build_report.json').write_text(json.dumps(report,indent=2)+'\n')
    print('FABRICA_R4_PASS',json.dumps({k:binary[k] for k in ('meshes','primitives','triangles','materials','sha256')}),flush=True)


if __name__=='__main__':
    main()
