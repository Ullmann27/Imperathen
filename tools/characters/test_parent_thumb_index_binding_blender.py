"""Probe three independent contact digits on the exact private Valdora parents.

Run in Blender 4.3.2:
  blender -b --python-exit-code 1 --python this.py -- path/{JuliaLap,Silvanus}.glb

The calibrated pixels are from orthographic diagnostic views of the weighted
right hand in its original neutral pose. Paired ray hits are checked before
creating any binding in memory. This is a digit-deformation probe, not a
continuous contact/collision proof, completed finger rig or asset export.
"""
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
tree=BVHTree.FromPolygons(pts,faces)
def surface_pair(px, offset):
    rotation=(-offset).to_track_quat('-Z','Y')
    u=rotation@Vector((1,0,0));v=rotation@Vector((0,1,0));look=(-offset).normalized()
    x,y=px
    line=target + u*((x+.5)/480-.5)*.265 + v*(.5-(y+.5)/480)*.265
    a,*_=tree.ray_cast(line-look*.4,look,.8)
    b,*_=tree.ray_cast(line+look*.4,-look,.8)
    if a is None or b is None: raise ValueError(f"landmark missed exact hand: {px}")
    width=(a-b).length
    if not .003<width<.036: raise ValueError(f"ambiguous section {px}: {width}")
    return (a+b)/2
idx_base,idx_tip={"JuliaLap":((297,267),(305,351)), "Silvanus":((316,274),(301,351))}[source.stem]
middle_base,middle_tip={"JuliaLap":((257,285),(262,367)), "Silvanus":((271,285),(249,371))}[source.stem]
specs=[]
for name, p0, p1, offset, radius in [
    ('Thumb_R_Trial',base_px,tip_px,Vector((-.20,-.55,.09)),.0145),
    ('IndexTip_R_Trial',idx_base,idx_tip,Vector((-.50,.1,-.03)),.0115),
    ('MiddleTip_R_Trial',middle_base,middle_tip,Vector((-.50,.1,-.03)),.0095)]:
    base=surface_pair(p0,offset);tip=surface_pair(p1,offset);axis=tip-base
    if not .018<axis.length<.070: raise ValueError(f"{name} candidate length invalid: {axis.length}")
    specs.append((name,base,tip,radius))
bpy.ops.object.select_all(action='DESELECT')
rig.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.object.mode_set(mode='EDIT')
edit=rig.data.edit_bones
inv=rig.matrix_world.inverted()
for name,base,tip,_ in specs:
    b=edit.new(name);b.head=inv@base;b.tail=inv@tip;b.parent=edit['Hand_R'];b.use_connect=False
bpy.ops.object.mode_set(mode='OBJECT')
ownership={n:{} for n,*_ in specs}
for o in skin:
    group=o.vertex_groups.get('Hand_R')
    if not group: continue
    groups={n:o.vertex_groups.new(name=n) for n,*_ in specs}
    for v in o.data.vertices:
        k=v.index
        w=next((x.weight for x in v.groups if x.group==group.index),0)
        if w<.5: continue
        proposals=[]
        for n,base,tip,radius in specs:
            direction=(tip-base).normalized()
            p=o.matrix_world@v.co-base
            along=p.dot(direction)
            alpha=along/(tip-base).length
            r=(p-direction*along).length
            if not -.01<=alpha<=1.28 or r>radius: continue
            t=max(0,min(1,alpha/.35))*max(0,min(1,(radius-r)/.0040))
            if t>=.02: proposals.append((n,t))
        if not proposals: continue
        if len(proposals)>1: raise ValueError('Finger trial envelopes overlap')
        n,t=proposals[0];transfer=w*t
        group.add([k],w-transfer,'REPLACE')
        groups[n].add([k],transfer,'REPLACE')
        assert abs(group.weight(k)+groups[n].weight(k)-w)<.00001
        ownership[n].setdefault(o.name,set()).add(k)
rest=snapshot()
def max_delta(a,b,accept=lambda name,i:True):
    return max(((v-w).length for o in skin for i,(v,w) in enumerate(zip(a[o.name],b[o.name])) if accept(o.name,i)),default=0)
neutral=max_delta(original_neutral,rest)
assert neutral<.00005,neutral
cert={}
for name,*_ in specs:
    n=sum(map(len,ownership[name].values()))
    assert 18<=n<=800,(name,n)
    pb=rig.pose.bones[name]
    pb.rotation_mode='QUATERNION'
    pb.rotation_quaternion=Quaternion((1,0,0),math.radians(22))
    moved=snapshot()
    own=lambda mesh,k: k in ownership[name].get(mesh,set())
    peak=max_delta(rest,moved,own)
    stray=max_delta(rest,moved,lambda mesh,k:not own(mesh,k))
    assert peak>.003 and stray<.00005,(name,peak,stray)
    pb.rotation_quaternion=Quaternion()
    reset=max_delta(rest,snapshot())
    assert reset<.00005,reset
    cert[name]={'weighted_vertices':n,'movement_mm':peak*1000,'non_target_mm':stray*1000,'reset_mm':reset*1000}
assert hashlib.sha256(source.read_bytes()).hexdigest()==actual
print('THREE_DIGIT_TRIAL',json.dumps({'exact_asset':source.stem,'sha256':actual,'neutral_delta_mm':neutral*1000,
 'isolated_digits':cert,'grasp_approved':False,'original_untouched':True}))
