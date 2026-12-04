import bpy, sys
path=sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=path)
arm=[o for o in bpy.context.scene.objects if o.type=="ARMATURE"][0]
act=arm.animation_data.action
print("ACTION",act.name,act.frame_range[:],"fps",bpy.context.scene.render.fps, "arm scale",arm.scale[:], "rot", arm.rotation_euler[:])
f0,f1=int(act.frame_range[0]),int(act.frame_range[1])
for f in range(f0,f1+1):
    bpy.context.scene.frame_set(f)
    h=arm.matrix_world@arm.pose.bones["Hips"].head
    l=arm.matrix_world@arm.pose.bones["LeftFoot"].head
    r=arm.matrix_world@arm.pose.bones["RightFoot"].head
    print(f,"hips %.3f %.3f %.3f"%h[:],"L %.3f %.3f %.3f"%l[:],"R %.3f %.3f %.3f"%r[:])
