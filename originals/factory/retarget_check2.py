import bpy,sys,math
def load(path,frames):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    pose={}
    for f in frames:
        bpy.context.scene.frame_set(f); bpy.context.view_layer.update()
        pose[f]={pb.name:pb.matrix.to_quaternion() for pb in arm.pose.bones}
    hip={f:None for f in frames}
    return pose
a=sys.argv[sys.argv.index('--')+1:]
def ang(q1,q2):
    x=math.degrees(q1.rotation_difference(q2).angle); return min(x,360-x)
cs=load(a[0],[20]); ct=load(a[1],[20])
K={n:cs[20][n].inverted()@ct[20][n] for n in cs[20]}
F=[5,30,60,90,120,150]
ps=load(a[2],F); pt=load(a[3],F)
errs={n:max(ang(ps[f][n]@K[n],pt[f][n]) for f in F) for n in K}
body=[v for n,v in errs.items() if 'Hand' not in n or n in ('LeftHand','RightHand')]
print('CALIBRATED',a[4],'body worst %.2f mean %.2f'%(max(body),sum(body)/len(body)),'fingers worst %.2f'%max(v for n,v in errs.items() if 'Hand' in n), sorted(((round(v,1),n) for n,v in errs.items()),reverse=True)[:4])
