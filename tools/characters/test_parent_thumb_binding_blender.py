"""Private first digit-binding test. Never changes the exact source GLB."""
import bpy, hashlib, json, math, sys
from pathlib import Path
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree

PIN={
 "JuliaLap":("ee5c900aae3faf14ecbf43c5f2147c86f2f594266cd84d47913c47f79e72ae1c",(315,191),(321,253)),
 "Silvanus":("3877eeaceb85cd0c73b3befbc9a3e4f903b1ed8e154029157964a68dd5b63c36",(333,211),(352,266)),
}
args=sys.argv[sys.argv.index('--')+1:]
source=Path(args[0]); expect, base_px, tip_px=PIN[source.stem]
actual=hashlib.sha256(source.read_bytes()).hexdigest()
if actual != expect: raise ValueError("wrong private source; reshape/replacement refused")
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(source))
s=bpy.context.scene
rig,=[o for o in s.objects if o.type=='ARMATURE']
skin=[o for o in s.objects if o.type=='MESH' and any(m.type=='ARMATURE' for m in o.modifiers)]
anim=rig.animation_data
if anim:
    anim.action=None
    for track in anim.nla_tracks: track.mute=True
for b in rig.pose.bones: b.matrix_basis.identity()
bpy.context.view_layer.update()
def snapshot():
    bpy.context.view_layer.update()
    g=bpy.context.evaluated_depsgraph_get()
    return {o.name:[v.co.copy() for v in o.evaluated_get(g).data.vertices] for o in skin}
original_neutral=snapshot()
pts=[];faces=[]
for o in skin:
    group=o.vertex_groups.get('Hand_R')
    if not group: continue
    idx={}
    for v in o.data.vertices:
        score=next((x.weight for x in v.groups if x.group==group.index),0)
        if score>=.5:
            idx[v.index]=len(pts);pts.append(o.matrix_world@v.co)
    faces.extend(tuple(idx[i] for i in p.vertices) for p in o.data.polygons if all(i in idx for i in p.vertices))
target=sum(pts,Vector())/len(pts)
offset=Vector((-.20,-.55,.09));rotation=(-offset).to_track_quat('-Z','Y')
plane_u=rotation@Vector((1,0,0));plane_v=rotation@Vector((0,1,0));look=(-offset).normalized()
tree=BVHTree.FromPolygons(pts,faces)
def surface_pair(px):
    x,y=px
    line=target + plane_u*((x+.5)/480-.5)*.265 + plane_v*(.5-(y+.5)/480)*.265
    a,normal,*_=tree.ray_cast(line-look*.4,look,.8)
    b,normal,*_=tree.ray_cast(line+look*.4,-look,.8)
    if a is None or b is None: raise ValueError("landmark missed exact hand")
    width=(a-b).length
    if not .003<width<.036: raise ValueError("ambiguous section, not one thumb: "+str(width))
    return (a+b)/2,width
base,w0=surface_pair(base_px);tip,w1=surface_pair(tip_px)
axis=tip-base
if not .018 < axis.length < .060: raise ValueError("candidate thumb segment length invalid")
direction=axis.normalized()
bpy.ops.object.select_all(action='DESELECT')
rig.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.object.mode_set(mode='EDIT')
edit=rig.data.edit_bones
b=edit.new('Thumb_R_Trial')
b.head=rig.matrix_world.inverted()@base
b.tail=rig.matrix_world.inverted()@tip
b.parent=edit['Hand_R']
b.use_connect=False
bpy.ops.object.mode_set(mode='OBJECT')
counts=0;total_delta=0.0;other_hand_delta=0.0
target_vertices={}
for o in skin:
    group=o.vertex_groups.get('Hand_R')
    if not group: continue
    thumb=o.vertex_groups.new(name='Thumb_R_Trial')
    selected=[]
    for v in o.data.vertices:
        k=v.index
        w=next((x.weight for x in v.groups if x.group==group.index),0)
        if w<.5: continue
        p=o.matrix_world@v.co-base
        alpha=p.dot(direction)/axis.length
        r=(p-direction*p.dot(direction)).length
        if not -.01<=alpha<=1.28 or r>.0145: continue
        # Soft proximal and radial edges. Split, never add, old hand weight.
        t=max(0,min(1,alpha/.35))*max(0,min(1,(.0145-r)/.0040))
        if t<.02: continue
        transfer=w*t
        group.add([k],w-transfer,'REPLACE')
        thumb.add([k],transfer,'REPLACE')
        assert abs(group.weight(k)+thumb.weight(k)-w)<.00001
        selected.append(k)
    if selected: target_vertices[o.name]=set(selected)
    counts+=len(selected)
if not 18<=counts<=800: raise ValueError("weight envelope did not resolve: "+str(counts))
pb=rig.pose.bones['Thumb_R_Trial']
pb.rotation_mode='QUATERNION'
rest=snapshot()
base_error=max((a-b).length for o in skin for a,b in zip(original_neutral[o.name],rest[o.name]))
assert base_error<.00005,base_error
pb.rotation_quaternion=Quaternion((1,0,0),math.radians(22))
moved=snapshot()
peak=0.0;outside=0.0
for o in skin:
    own=target_vertices.get(o.name,set())
    for i,(a,b) in enumerate(zip(rest[o.name],moved[o.name])):
        dist=(a-b).length
        if i in own: peak=max(peak,dist)
        else: outside=max(outside,dist)
assert peak>.003 and outside<.00005,(peak,outside)
pb.rotation_quaternion=Quaternion()
restored=snapshot()
reset=max((a-b).length for o in skin for a,b in zip(rest[o.name],restored[o.name]))
assert reset<.00005,reset
assert hashlib.sha256(source.read_bytes()).hexdigest()==actual
print('THUMB_TRIAL',json.dumps({'exact_asset':source.stem,'sha256':actual,'weights_redistributed':counts,
 'surface_depth_mm':[round(w0*1000,1),round(w1*1000,1)],'thumb_displacement_mm':peak*1000,
 'outside_envelope_mm':outside*1000,'neutral_geometry_delta_mm':base_error*1000,'reset_mm':reset*1000,'grasp_approved':False,'original_untouched':True}))
