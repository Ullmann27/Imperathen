import bpy, bmesh, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[-1])
for o in bpy.data.objects:
    if o.type!="MESH": continue
    bm=bmesh.new(); bm.from_mesh(o.data)
    hist={}
    for e in bm.edges:
        if len(e.link_faces)==1:
            z=(o.matrix_world@((e.verts[0].co+e.verts[1].co)/2)).z
            k=round(z*10)/10; hist[k]=hist.get(k,0)+1
    print("EDGES",o.name,len(bm.faces),sorted(hist.items()))
    zs=[(o.matrix_world@v.co).z for v in bm.verts]; print("Z",min(zs),max(zs))
