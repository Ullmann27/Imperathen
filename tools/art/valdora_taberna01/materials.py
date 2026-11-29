import bpy, math, json, pathlib, tempfile, struct, zlib, hashlib, bmesh
import numpy as np
from mathutils import Vector
s=bpy.context.scene
assets=[o for o in s.objects if o.type=="MESH"]
assert len(assets)==116
repairs=[]
for o in assets:
    m=o.data;bm=bmesh.new();bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.normal_update()
    if any(n in o.name for n in ("Imbrices","Ridge_tiles","woven_blanket")):
        bad=[f for f in bm.faces if f.normal.z<-.01]
        if bad:bmesh.ops.reverse_faces(bm,faces=bad)
    bmesh.ops.triangulate(bm,faces=list(bm.faces),quad_method="BEAUTY",ngon_method="BEAUTY")
    dead=[f for f in bm.faces if f.calc_area()<1e-12]
    if dead:bmesh.ops.delete(bm,geom=dead,context="FACES_ONLY")
    bm.to_mesh(m);bm.free();m.update()
    uv=m.uv_layers.active.data;changed=0
    for p in m.polygons:
        assert len(p.loop_indices)==3
        ids=list(p.loop_indices)
        a,b,c=[uv[i].uv.copy() for i in ids]
        u=b-a;v=c-a
        if abs(u.x*v.y-u.y*v.x)<1e-10:
            ax=max(range(3),key=lambda j:abs(p.normal[j]))
            ij=[j for j in range(3) if j!=ax]
            for li in ids:
                pos=m.vertices[m.loops[li].vertex_index].co
                uv[li].uv=(pos[ij[0]],pos[ij[1]])
            a,b,c=[uv[i].uv.copy() for i in ids];u=b-a;v=c-a
            assert abs(u.x*v.y-u.y*v.x)>1e-12,(o.name,p.index)
            changed+=1
    m.calc_loop_triangles();m.calc_tangents(uvmap=m.uv_layers.active.name)
    bad_tangent=sum(not all(math.isfinite(x) for x in l.tangent) or l.tangent.length<.5 for l in m.loops)
    m.free_tangents()
    assert bad_tangent==0,(o.name,bad_tangent)
    if changed or dead:repairs.append({"object":o.name,"uv_triangles_repaired":changed,"degenerate_faces_removed":len(dead)})
def noise(n,f,rng):
    grid=rng.random((f,f),dtype=np.float32);q=np.arange(n,dtype=np.float32)*f/n
    i=q.astype(np.int32);w=q-i;w=w*w*(3-2*w)
    a=grid[i[:,None],i[None,:]];b=grid[i[:,None],(i[None,:]+1)%f];c=grid[(i[:,None]+1)%f,i[None,:]];d=grid[(i[:,None]+1)%f,(i[None,:]+1)%f]
    return (a*(1-w[None,:])+b*w[None,:])*(1-w[:,None])+(c*(1-w[None,:])+d*w[None,:])*w[:,None]
def png(path,arr):
    arr=np.ascontiguousarray(np.rint(np.clip(arr,0,1)*255).astype(np.uint8));h,w,_=arr.shape
    def chunk(t,v):return struct.pack(">I",len(v))+t+v+struct.pack(">I",zlib.crc32(t+v)&0xffffffff)
    data=b"".join(b"\0"+row.tobytes() for row in arr)
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(data,6))+chunk(b"IEND",b""))
def maps(kind,base,roughness,metallic,n,seed):
    rng=np.random.default_rng(seed);q=np.arange(n,dtype=np.float32)/n;x,y=np.meshgrid(q,q)
    large=noise(n,4,rng);medium=noise(n,16,rng);fine=noise(n,64,rng);grain=noise(n,128,rng)
    f=.54*large+.29*medium+.12*fine+.05*grain
    v=(f-.5)*.65;h=(medium-.5)*.0018+(fine-.5)*.0009+(grain-.5)*.00035
    rough=np.full((n,n),roughness,np.float32);metal=np.full((n,n),metallic,np.float32);ao=np.ones((n,n),np.float32);tint=np.zeros((n,n,3),np.float32)
    if kind in ("oak","endgrain"):
        warp=.023*np.sin(2*np.pi*x)+.011*np.sin(6*np.pi*x)+.015*(large-.5)
        for cx,cy,radius in ((.22,.31,.095),(.74,.67,.075)):
            dx=(x-cx+.5)%1-.5;dy=(y-cy+.5)%1-.5
            rr=np.sqrt((dx*.53)**2+(dy*1.6)**2)
            warp+=.032*np.exp(-rr**2/(radius**2))*np.sin(rr*84)
        if kind=="endgrain":
            rr=np.sqrt((x-.5)**2+((y-.5)*.92)**2);rings=.5+.5*np.sin(2*np.pi*(21*rr+medium*.28))
        else:rings=.5+.5*np.sin(2*np.pi*(29*(y+warp)+.19*medium))
        fibers=.5+.5*np.sin(2*np.pi*(91*(y+warp*.37)+.15*fine));veins=rings**12
        v=(large-.5)*.70+(medium-.5)*.33-.31*veins+.12*(fibers-.5);h=.0007*(fibers-.5)-.0011*veins+.001*(fine-.5)
        rough=np.clip(rough+.11*(fine-.5)+.07*veins,.38,.99);ao=1-.12*veins
    elif kind in ("plaster","mortar","stone","brick","tile"):
        wash=noise(n,8,rng);flecks=np.maximum(0,(grain-.74)*3.2)
        cf=np.abs(np.sin(2*np.pi*(3*x+2*y+.18*medium+.07*fine)))
        cracks=np.clip((.055-cf)*18,0,1)*np.clip((large-.36)*3,0,1);pock=(1-fine)**7
        v=(large-.5)*.62+(medium-.5)*.27+(fine-.5)*.19-.26*cracks-.22*pock+.08*flecks
        if kind=="plaster":
            v=(large-.5)*.44+(wash-.5)*.30-.36*cracks-.19*pock;tint[...,0]=.020*(wash-.5);tint[...,2]=-.013*(wash-.5)
        elif kind=="stone":v+=(grain-.5)*.28
        elif kind in ("brick","tile"):tint[...,0]=.035*(wash-.5);tint[...,1]=.018*(wash-.5)
        h=.0025*(medium-.5)+.0017*(fine-.5)-.0012*cracks-.0008*pock;ao=1-.22*cracks-.13*pock
        rough=np.clip(rough+.12*(fine-.5)+.05*cracks,.45,1)
    elif kind in ("clay","cream","pigment"):
        wheel=.5+.5*np.sin(2*np.pi*(31*y+.09*medium));pores=(1-grain)**9
        v=(large-.5)*.47+(medium-.5)*.25-.10*wheel-.22*pores
        h=.00028*(wheel-.5)+.00035*(fine-.5)-.00045*pores;rough=np.clip(rough+.16*(medium-.5)+.09*(grain-.5),.40,.98);ao=1-.18*pores
    elif kind in ("linen","redcloth","greencloth"):
        warp=(.5+.5*np.cos(2*np.pi*96*x))**2;weft=(.5+.5*np.cos(2*np.pi*96*y))**2
        parity=((np.floor(x*96)+np.floor(y*96))%2).astype(np.float32)
        weave=warp*(.57+.43*parity)+weft*(1-.43*parity)
        v=(large-.5)*.30+.24*(weave-.5)+.10*(fine-.5);h=.00020*weave+.00025*(medium-.5);ao=.84+.16*np.clip(weave,0,1)
        rough=np.clip(rough+.06*(grain-.5),.7,1)
    elif kind in ("bronze","iron"):
        patina=np.clip((medium+.35*large-.72)*4,0,1);scratch=(.5+.5*np.sin(2*np.pi*(77*x+11*y+.09*fine)))**15*np.clip((fine-.4)*2,0,1)
        v=(large-.5)*.46+(fine-.5)*.31-.23*patina+.17*scratch
        if kind=="bronze":tint[...,0]=-.045*patina;tint[...,1]=.055*patina;tint[...,2]=.04*patina
        else:tint[...,0]=.032*patina;tint[...,1]=.012*patina
        rough=np.clip(rough+.26*patina-.13*scratch,.28,.98);metal=np.clip(metallic*(1-.68*patina),0,1);h=.0005*(fine-.5)-.0003*patina+.00015*scratch;ao=1-.14*patina
    elif kind=="bread":
        pores=(1-fine)**6;v=(large-.5)*.75+(medium-.5)*.25-.32*pores;h=.0005*(grain-.5)-.001*pores;ao=1-.3*pores
    base=np.array(base,dtype=np.float32);color=np.clip(base[None,None,:]*(1+v[...,None])+tint,.008,.94)
    color=np.where(color<=.0031308,12.92*color,1.055*np.power(color,1/2.4)-.055)
    gx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*.5*n;gy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*.5*n
    norm=np.sqrt(gx*gx+gy*gy+1);normal=np.stack((-gx/norm,gy/norm,1/norm),axis=-1)*.5+.5
    orm=np.stack((np.clip(ao,.3,1),np.clip(rough,.05,1),np.clip(metal,0,1)),axis=-1)
    return color,normal,orm,{"albedo_variation":float(np.std(v)),"roughness_min":float(rough.min()),"roughness_max":float(rough.max()),"metallic_min":float(metal.min()),"metallic_max":float(metal.max()),"ao_min":float(ao.min())}
used=sorted([m for m in bpy.data.materials if m.name.startswith("TAB_") and m.users>0],key=lambda m:m.name);assert len(used)==18
report=[]
group=bpy.data.node_groups.get("glTF Material Output")
if group is None:
    group=bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree");group.interface.new_socket(name="Occlusion",in_out="INPUT",socket_type="NodeSocketFloat");group.nodes.new("NodeGroupInput")
with tempfile.TemporaryDirectory() as td:
    root=pathlib.Path(td)
    for index,m in enumerate(used):
        kind=m.name[4:];nt=m.node_tree;bs=nt.nodes.get("Principled BSDF")
        n=1024 if kind in ("oak","endgrain","plaster","stone","tile","linen","redcloth","greencloth") else 512
        color,normal,orm,metrics=maps(kind,tuple(bs.inputs["Base Color"].default_value)[:3],float(bs.inputs["Roughness"].default_value),float(bs.inputs["Metallic"].default_value),n,58101+index*1907)
        images=[]
        for tag,data in (("albedo",color),("normal",normal),("orm",orm)):
            path=root/f"{m.name}_{tag}.png";png(path,data)
            im=bpy.data.images.load(str(path),check_existing=False);im.colorspace_settings.name="sRGB" if tag=="albedo" else "Non-Color";im.pack();im.name=m.name+"_"+tag
            assert im.packed_file and tuple(im.size)==(n,n);images.append(im)
        def tex(im,label,at):
            t=nt.nodes.new("ShaderNodeTexImage");t.image=im;t.label=label;t.location=at;t.extension="REPEAT";return t
        al=tex(images[0],"Material colour / sRGB",(-700,400));nm=tex(images[1],"Tangent-space normal",(-700,50));om=tex(images[2],"R=AO proxy G=roughness B=metallic",(-700,-300))
        normal_node=nt.nodes.new("ShaderNodeNormalMap");normal_node.location=(-370,50);normal_node.space="TANGENT"
        sep=nt.nodes.new("ShaderNodeSeparateColor");sep.mode="RGB";sep.location=(-370,-300)
        oc=nt.nodes.new("ShaderNodeGroup");oc.node_tree=group;oc.location=(-120,-420);oc.label="glTF occlusion surface proxy"
        nt.links.new(al.outputs["Color"],bs.inputs["Base Color"]);nt.links.new(nm.outputs["Color"],normal_node.inputs["Color"]);nt.links.new(normal_node.outputs["Normal"],bs.inputs["Normal"])
        nt.links.new(om.outputs["Color"],sep.inputs["Color"]);nt.links.new(sep.outputs["Green"],bs.inputs["Roughness"]);nt.links.new(sep.outputs["Blue"],bs.inputs["Metallic"]);nt.links.new(sep.outputs["Red"],oc.inputs["Occlusion"])
        report.append({"material":m.name,"resolution":n,"maps":3,"metrics":metrics,"packed":True})
    p=root/"taberna01_validation.glb"
    opts=dict(filepath=str(p),export_format="GLB",use_selection=False,export_normals=True,export_tangents=True,export_texcoords=True,export_yup=True,export_apply=False,export_animations=False,export_skins=False,export_cameras=False,export_lights=False)
    assert "FINISHED" in bpy.ops.export_scene.gltf(**opts)
    with p.open("rb") as f:
        magic,ver,total=struct.unpack("<4sII",f.read(12));assert magic==b"glTF" and ver==2 and total==p.stat().st_size
        size,typ=struct.unpack("<I4s",f.read(8));assert typ==b"JSON";d=json.loads(f.read(size))
    failures=[];bad_pack=[]
    for ma in d.get("materials",[]):
        if not ma.get("name","").startswith("TAB_"):continue
        pbr=ma.get("pbrMetallicRoughness",{});mr=pbr.get("metallicRoughnessTexture",{}).get("index");oc=ma.get("occlusionTexture",{}).get("index")
        if not all((pbr.get("baseColorTexture"),pbr.get("metallicRoughnessTexture"),ma.get("normalTexture"),ma.get("occlusionTexture"))):failures.append(ma.get("name"))
        elif d["textures"][mr].get("source")!=d["textures"][oc].get("source"):bad_pack.append(ma.get("name"))
    assert not any("uri" in i for i in d.get("images",[]))
    assert not failures,failures
    assert not bad_pack,bad_pack
    primitive_count=sum(len(m["primitives"]) for m in d.get("meshes",[]))
    missing_attrs=sum(1 for m in d.get("meshes",[]) for pr in m["primitives"] if not {"POSITION","NORMAL","TANGENT","TEXCOORD_0"}<=set(pr["attributes"]))
    assert missing_attrs==0,missing_attrs
    glb={"bytes":p.stat().st_size,"materials":len(d.get("materials",[])),"images":len(d.get("images",[])),"primitives":primitive_count,"missing_primitive_attributes":missing_attrs,"missing_material_channels":failures,"bad_orm_pack":bad_pack,"sha256":hashlib.sha256(p.read_bytes()).hexdigest()}
s.camera=bpy.data.objects["CAM_Exterior"];s.render.engine="BLENDER_EEVEE";s.render.resolution_x=1100;s.render.resolution_y=820;s.render.resolution_percentage=100
s.render.image_settings.media_type="IMAGE";s.render.image_settings.file_format="PNG"
target=artifacts.file(name="taberna01_textured_exterior.png",media_type="image/png");s.render.filepath=str(target.path);bpy.ops.render.render(write_still=True);target.publish()
result={"building_id":"valdora_taberna_01","material_count":len(report),"texture_count":sum(m["maps"] for m in report),"material_report":report,"geometry_uv_repairs":repairs,"triangles":sum(len(o.data.loop_triangles) for o in assets),"glb":glb,"texture_method":"original procedural raster texture sets; ORM R is surface occlusion approximation, not Cycles geometry AO","visual_acceptance":"NOT_PERFORMED","godot_acceptance":"NOT_PERFORMED"}
t=bpy.data.texts.new("IMPERATHEN_TABERNA01_MATERIALS.py");t.write(SOURCE);t.use_fake_user=True
t=bpy.data.texts.new("IMPERATHEN_TABERNA01_MATERIAL_REPORT.json");t.write(json.dumps(result,indent=2));t.use_fake_user=True
