import bpy,sys,os,glob
root=sys.argv[sys.argv.index('--')+1]
for path in sorted(glob.glob(root+'/*/model.glb')):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    tris=sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in meshes)
    import mathutils
    lo=[1e9]*3;hi=[-1e9]*3
    for o in meshes:
        for c in o.bound_box:
            w=o.matrix_world@mathutils.Vector(c)
            for i in range(3): lo[i]=min(lo[i],w[i]);hi[i]=max(hi[i],w[i])
    imgs=[(i.size[0],i.size[1]) for i in bpy.data.images if i.size[0]]
    print('INS',os.path.basename(os.path.dirname(path)),len(meshes),tris,[round(hi[i]-lo[i],2) for i in range(3)],imgs[:2],len(bpy.data.materials))
