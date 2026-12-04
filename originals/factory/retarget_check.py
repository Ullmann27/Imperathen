import bpy,sys,math
def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    rest={b.name:b.matrix_local.to_quaternion() for b in arm.data.bones}
    pose={}
    for f in (5,20,40,60,80):
        bpy.context.scene.frame_set(f); bpy.context.view_layer.update()
        pose[f]={pb.name:pb.matrix.to_quaternion() for pb in arm.pose.bones}
    return rest,pose
a=sys.argv[sys.argv.index('--')+1:]
rs,ps=load(a[0]); rt,pt=load(a[1])
def ang(q1,q2):
    x=math.degrees(q1.rotation_difference(q2).angle); return min(x,360-x)
main=['Hips','Spine','Spine01','Spine02','neck','Head','LeftArm','LeftForeArm','LeftHand','RightArm','RightForeArm','RightHand','LeftUpLeg','LeftLeg','LeftFoot','RightUpLeg','RightLeg','RightFoot','LeftShoulder','RightShoulder']
errs={n:[] for n in rs}
for f in ps:
    for n in rs:
        d=ps[f][n]@rs[n].inverted()
        pred=d@rt[n]
        errs[n].append(ang(pred,pt[f][n]))
body=[max(errs[n]) for n in main if n in errs]
print('RETARGET', a[2], 'main joints: worst %.1f deg, mean %.1f deg'%(max(body),sum(body)/len(body)), 'worst3',sorted(((round(max(errs[n]),1),n) for n in main if n in errs),reverse=True)[:3], 'fingers worst %.1f'%max(max(v) for n,v in errs.items() if 'Hand' in n and n not in main))
