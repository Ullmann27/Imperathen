import bpy, bmesh, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[-1])
for o in bpy.data.objects:
    if o.type!="MESH": continue
    bm=bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=0.00002)
    bm.verts.ensure_lookup_table()
    seen=set(); comps=[]
    for v in bm.verts:
        if v.index in seen: continue
        stack=[v]; seen.add(v.index); comp=[]
        while stack:
            x=stack.pop(); comp.append(x)
            for e in x.link_edges:
                y=e.other_vert(x)
                if y.index not in seen: seen.add(y.index); stack.append(y)
        comps.append(comp)
    comps.sort(key=len,reverse=True)
    print("ISLANDS",o.name,len(bm.verts),len(comps))
    for c in comps[:25]:
        ws=[o.matrix_world@v.co for v in c]
        print("  n=%d x[%.3f %.3f] y[%.3f %.3f] z[%.3f %.3f]"%(len(c),min(w.x for w in ws),max(w.x for w in ws),min(w.y for w in ws),max(w.y for w in ws),min(w.z for w in ws),max(w.z for w in ws)))
