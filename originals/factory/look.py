import bpy,sys,math
from mathutils import Vector
src,out=sys.argv[-2],sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ms=[o for o in bpy.context.scene.objects if o.type=="MESH"]
lo=Vector((1e9,)*3); hi=Vector((-1e9,)*3)
for o in ms:
    for c in o.bound_box:
        w=o.matrix_world@Vector(c)
        lo=Vector(map(min,lo,w)); hi=Vector(map(max,hi,w))
H=hi.z-lo.z; cx=(lo.x+hi.x)/2; cy=(lo.y+hi.y)/2
sc=bpy.context.scene; sc.render.engine="CYCLES"; sc.cycles.device="CPU"; sc.cycles.samples=20; sc.cycles.use_denoising=False
sc.render.resolution_x=700; sc.render.resolution_y=700
w=bpy.data.worlds.new("w"); w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.75,.8,.9,1); w.node_tree.nodes["Background"].inputs[1].default_value=0.9; sc.world=w
sun=bpy.data.objects.new("s",bpy.data.lights.new("s","SUN")); sun.data.energy=2.5; sun.rotation_euler=(math.radians(55),0,math.radians(25)); sc.collection.objects.link(sun)
cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera=cam
def shot(name,target,dist,yaw,lens):
    cam.data.lens=lens
    a=math.radians(yaw)
    cam.location=Vector((target.x+math.sin(a)*dist,target.y-math.cos(a)*dist,target.z))
    d=target-cam.location; cam.rotation_euler=d.to_track_quat("-Z","Y").to_euler()
    sc.render.filepath=out+"_"+name+".png"; bpy.ops.render.render(write_still=True)
head=Vector((cx,cy,lo.z+H*0.90))
shot("face",head,H*0.42,12,85); shot("face_side",head,H*0.42,80,85)
shot("body",Vector((cx,cy,lo.z+H*0.5)),H*2.3,20,60)
shot("hand",Vector((hi.x-H*0.06,cy,lo.z+H*0.50)),H*0.35,25,85)
print("H",H)
