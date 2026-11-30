"""Reopen the saved source and import the actual building and animated export."""
import argparse
import importlib.util
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('revision4',HERE/'refine_revision4.py')
revision=importlib.util.module_from_spec(spec)
spec.loader.exec_module(revision)


def bounds():
    bpy.context.view_layer.update()
    points=[obj.matrix_world@Vector(corner) for obj in bpy.context.scene.objects
            if obj.type=='MESH' for corner in obj.bound_box]
    return [[min(p[i] for p in points) for i in range(3)],
            [max(p[i] for p in points) for i in range(3)]]


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    out=args.output.resolve()
    build=json.loads((out/'build_report.json').read_text())
    blend=out/'valdora_fabrica_01_r4.blend'
    assert revision.shared.sha256(blend)==build['blend_sha256']
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()
    assert revision.snapshot()==build['source_snapshot']
    missing=[]
    for material in bpy.data.materials:
        if not material.use_nodes or not material.users:
            continue
        for node in material.node_tree.nodes:
            if node.type=='TEX_IMAGE' and (not node.image or not node.image.packed_file):
                missing.append(material.name)
    assert not missing,missing
    original_bounds=bounds()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    glb=out/'valdora_fabrica_01_r4.glb'
    assert revision.shared.sha256(glb)==build['final_export']['sha256']
    assert 'FINISHED' in bpy.ops.import_scene.gltf(filepath=str(glb))
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    assert len(meshes)==82
    for obj in meshes:
        obj.data.calc_loop_triangles()
    triangles=sum(len(o.data.loop_triangles) for o in meshes)
    assert triangles==67267
    imported_bounds=bounds()
    bound_error=max(abs(a-b) for old,new in zip(original_bounds,imported_bounds) for a,b in zip(old,new))
    assert bound_error<1e-5,bound_error
    tool_checks=[]
    for path in sorted((out/'reusable_assets').glob('*.glb')):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        assert 'FINISHED' in bpy.ops.import_scene.gltf(filepath=str(path))
        objects=list(bpy.context.scene.objects)
        if path.stem!='fabrica01_double_bellows':
            assert sum(o.name=='SOCKET_RIGHT_HAND' for o in objects)==1,path.name
            assert sum(o.name=='Handle_Grip' for o in objects)==1,path.name
            assert any(o.type=='MESH' for o in objects)
            tool_checks.append({'file':path.name,'socket_and_handle_imported':True})
        else:
            bags=[o for o in objects if o.type=='MESH' and o.data.shape_keys]
            assert len(bags)==2
            bpy.context.scene.frame_set(1)
            start={o.name:revision.production.evaluated_vertices(o) for o in bags}
            bpy.context.scene.frame_set(13)
            middle={o.name:revision.production.evaluated_vertices(o) for o in bags}
            movement={name:max((a-b).length for a,b in zip(points,middle[name])) for name,points in start.items()}
            assert all(.1<d<.4 for d in movement.values()),movement
            bpy.context.scene.frame_set(49)
            end={o.name:revision.production.evaluated_vertices(o) for o in bags}
            error={name:max((a-b).length for a,b in zip(points,end[name])) for name,points in start.items()}
            assert all(d<1e-6 for d in error.values()),error
            tool_checks.append({'file':path.name,'measured_morph_displacement_m':movement,'cycle_error_m':error})
    report={'passed':True,'blender':bpy.app.version_string,
            'source_blend_geometry_markers_actions_match':True,'all_used_images_packed':True,
            'main_glb_reimported_meshes':len(meshes),'main_glb_triangles':triangles,
            'main_bounds_max_error_m':bound_error,'individual_reimports':tool_checks,
            'asset_sha256':build['final_export']['sha256'],'blend_sha256':build['blend_sha256']}
    (out/'readback_report.json').write_text(json.dumps(report,indent=2)+'\n')
    print('FABRICA_R4_READBACK_PASS',json.dumps(report))


if __name__=='__main__':
    main()
