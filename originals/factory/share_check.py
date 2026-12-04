import bpy,sys,math
from mathutils import Quaternion
def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    rest={}
    for b in arm.data.bones:
        m=b.matrix_local if b.parent is None else b.parent.matrix_local.inverted()@b.matrix_local
        rest[b.name]=(m.to_quaternion(), m.to_translation().length)
    pose={}
    act=arm.animation_data.action if arm.animation_data else None
    if act:
        for f in (10,40,70):
            bpy.context.scene.frame_set(f)
            pose[f]={pb.name:pb.rotation_quaternion.copy() for pb in arm.pose.bones}
    return rest,pose,[b.name for b in arm.data.bones]
a=sys.argv[sys.argv.index('--')+1:]
ra,pa,na=load(a[0]); rb,pb,nb=load(a[1])
print('SHARE bones',len(na),len(nb),'same names',set(na)==set(nb), 'only_a',sorted(set(na)-set(nb))[:12],'only_b',sorted(set(nb)-set(na))[:12])
def ang(q1,q2): return math.degrees(q1.rotation_difference(q2).angle)
common=[n for n in na if n in rb]
worst=sorted(((ang(ra[n][0],rb[n][0]),n) for n in common),reverse=True)[:8]
print('SHARE rest local rotation difference worst',[(round(x,1),n) for x,n in worst])
if pa and pb:
    for f in pa:
        w=sorted(((ang(pa[f][n],pb[f][n]),n) for n in common),reverse=True)[:5]
        print('SHARE pose frame',f,'worst',[(round(x,1),n) for x,n in w])
