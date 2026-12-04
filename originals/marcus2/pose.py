import bpy, sys, math
from mathutils import Vector
for path in sys.argv[sys.argv.index("--")+1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    arm=[o for o in bpy.data.objects if o.type=="ARMATURE"][0]
    names=[b.name for b in arm.data.bones]
    def P(n): return arm.matrix_world@arm.pose.bones[n].head
    def ang(a,b,c):
        u=(P(a)-P(b)).normalized(); v=(P(c)-P(b)).normalized(); return math.degrees(u.angle(v))
    act=arm.animation_data.action if arm.animation_data else None
    out=[]
    for label,frame in (("rest",None),("f10",10),("f60",60)):
        if frame is None:
            arm.data.pose_position='REST'
        else:
            arm.data.pose_position='POSE'; bpy.context.scene.frame_set(frame)
        bpy.context.view_layer.update()
        hips=P("Hips"); 
        out.append((label,"hipZ %.3f"%hips.z,"kneeL %.0f"%ang("LeftUpLeg","LeftLeg","LeftFoot"),"kneeR %.0f"%ang("RightUpLeg","RightLeg","RightFoot"),"spine %.0f"%math.degrees((P("Head")-P("Hips")).angle(Vector((0,0,1)))),"footL z %.3f"%P("LeftFoot").z, "headZ %.3f"%P("Head").z))
    print("POSE",path.split("/")[-1],[b for b in names if "Leg" in b][:4],out)
