"""Make an opt-in late-Republic visual study from the unchanged, animated Frontier originals.

Run in Blender: blender -b -t 4 --python-exit-code 1 -P tools/characters/build_republic_reference.py -- --output /new/folder
The sibling Godot test consumes the two generated GLBs, not the .blend files.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from math import cos, exp, pi, sin, sqrt
from pathlib import Path
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
TAU = 2 * pi


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def pixels(name, arr, colourspace='sRGB'):
    image = bpy.data.images.new(name, width=arr.shape[1], height=arr.shape[0], alpha=False)
    image.colorspace_settings.name = colourspace
    opaque = np.ones((*arr.shape[:2], 4), dtype=np.float32)
    opaque[:, :, :3] = np.clip(arr, 0, 1)
    image.pixels.foreach_set(opaque.ravel())
    image.pack()
    return image


def material(name, colour, rough=.78, metal=0, texture=None, normal=None):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*colour, 1)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*colour, 1)
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Metallic'].default_value = metal
    if texture:
        node = nodes.new('ShaderNodeTexImage')
        node.image = texture
        mat.node_tree.links.new(node.outputs['Color'], shader.inputs['Base Color'])
    if normal:
        node = nodes.new('ShaderNodeTexImage')
        node.image = normal
        n = nodes.new('ShaderNodeNormalMap')
        n.inputs['Strength'].default_value = .64
        mat.node_tree.links.new(node.outputs['Color'], n.inputs['Color'])
        mat.node_tree.links.new(n.outputs['Normal'], shader.inputs['Normal'])
    return mat


def weave(name, colour, seed):
    # Period-agnostic material study. Woven texture and coarse dye variation are baked, not a render-only shader.
    y, x = np.indices((384, 384))
    broad = .95 + .045*np.sin(x*.071+y*.042) + .022*np.cos(y*.123-x*.034)
    weave_value = .045*np.cos(x*pi*.666) * np.sin(y*pi*.666)
    grain = np.random.default_rng(seed).uniform(-.025,.025, x.shape)
    tex = pixels(name, (broad + weave_value + grain)[:, :, None] * np.asarray(colour))
    return material(name, tuple(v*.55 for v in colour), .9, texture=tex)


def mail_material():
    y, x = np.indices((768, 768), dtype=np.float32)
    x /= 24
    y /= 24
    height = np.zeros(x.shape, dtype=np.float32)
    for row in (-1, 0, 1):
        for column in (-1, 0, 1):
            v = y-(np.floor(y)+row+.5)
            u = x-(np.floor(x)+column+.5+np.remainder(np.floor(y)+row, 2)*.5)
            skew = np.where(np.remainder(np.floor(y)+row, 2) == 0, .30, -.30)
            radius = np.sqrt(((u+skew*v)/.55)**2+(v/.42)**2)
            ridge = np.maximum(0, 1-abs(radius-1)/.18)
            height = np.maximum(height, np.sqrt(np.maximum(0, 1-(1-ridge)**2))*ridge)
    mottling = .015*np.sin(x*.28+y*.37)+.016*np.cos(y*.34-x*.13)
    rng = np.random.default_rng(744)
    shade = .219 + .242 * height + mottling + rng.uniform(-.019,.019,height.shape)
    diffuse = pixels('Mail_InterlinkedIron', np.stack((shade*.99, shade*1.04, shade*1.09), axis=2))
    dx = (np.roll(height, -1, 1)-np.roll(height, 1, 1))*1.40
    dy = (np.roll(height, -1, 0)-np.roll(height, 1, 0))*1.40
    norm = np.stack((-dx, -dy, np.ones_like(height)), axis=2)
    norm /= np.linalg.norm(norm, axis=2)[:, :, None]
    return material('RP58_DarkIronMail', (.19,.21,.23), .62, .43, diffuse, pixels('Mail_LinkNormal', .5+.5*norm, 'Non-Color'))


def mesh(name, verts, faces, mat, rig, bones, *, smooth=True, uv=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    data.materials.append(mat)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = rig
    group_bones = [bones] * len(verts) if isinstance(bones, str) else bones
    for bone in dict.fromkeys(group_bones):
        obj.vertex_groups.new(name=bone).add([i for i,b in enumerate(group_bones) if b == bone], 1, 'REPLACE')
    skin = obj.modifiers.new('Original company skeleton', 'ARMATURE')
    skin.object = rig
    if uv is not None:
        layer = data.uv_layers.new(name='SurfaceUV')
        for loop in data.loops:
            layer.data[loop.index].uv = uv[loop.vertex_index]
    for face in data.polygons:
        face.use_smooth = smooth
    return obj


def shell(name, layers, mat, rig, bones, *, sides=48, caps=False):
    verts = [(cx+rx*cos(TAU*i/sides), cy+ry*sin(TAU*i/sides), z)
             for cx,cy,z,rx,ry in layers for i in range(sides)]
    faces = [(j*sides+i, j*sides+(i+1)%sides, (j+1)*sides+(i+1)%sides, (j+1)*sides+i)
             for j in range(len(layers)-1) for i in range(sides)]
    if caps:
        faces.extend([tuple(reversed(range(sides))), tuple(range(len(verts)-sides, len(verts)))])
    uv = [(i/sides*2, j/max(1,len(layers)-1)*1.4) for j in range(len(layers)) for i in range(sides)]
    return mesh(name, verts, faces, mat, rig, bones, uv=uv)


def rod(name, points, radii, mat, rig, bone, *, sides=16, flatten=1.0):
    axis = (Vector(points[-1])-Vector(points[0])).normalized()
    reference = Vector((0,1,0)) if abs(axis.y)<.8 else Vector((1,0,0))
    right = axis.cross(reference).normalized()
    forward = right.cross(axis).normalized()
    verts = [tuple(Vector(p)+r*(right*cos(TAU*i/sides)+forward*sin(TAU*i/sides)*flatten))
             for p,r in zip(points,radii) for i in range(sides)]
    faces = [(j*sides+i,j*sides+(i+1)%sides,(j+1)*sides+(i+1)%sides,(j+1)*sides+i)
             for j in range(len(points)-1) for i in range(sides)]
    faces += [tuple(reversed(range(sides))),tuple(range(len(verts)-sides,len(verts)))]
    return mesh(name,verts,[tuple(reversed(f)) for f in faces],mat,rig,bone,smooth=sides>8)


def morph_mesh(obj, fn):
    # Apply the same rest-space authoring transform to every expression key.
    keys = obj.data.shape_keys
    if keys:
        for key in keys.key_blocks:
            for p in key.data:
                p.co = fn(p.co.copy())
        for p, q in zip(obj.data.vertices, keys.key_blocks[0].data):
            p.co = q.co
    else:
        for p in obj.data.vertices:
            p.co = fn(p.co.copy())
    obj.data.update()


def clad(rig, cloth, leather, bronze, steel):
    mail = mail_material()
    tunic = bpy.data.objects['HeroTunic']
    coat = tunic.copy()
    coat.data = tunic.data.copy()
    coat.name = 'RP58_Mail'
    bpy.context.collection.objects.link(coat)
    coat.data.materials.clear()
    coat.data.materials.append(mail)
    # Preserve the source's sleeve deformation with its existing weights.
    def fit(p):
        p.x *= 1.069
        p.y = p.y * 1.19 + (-.004 if p.y < 0 else .004)
        p.z = 1.49 + (p.z - 1.49) * 1.019
        return p
    morph_mesh(coat, fit)
    uv = coat.data.uv_layers.active
    if uv:
        for loop in coat.data.loops:
            v = coat.data.vertices[loop.vertex_index].co
            # Meter-based even repeat across mesh. Side panels, shoulders and torso use the same scale.
            uv.data[loop.index].uv = (v.x*3.1+v.y*.35, v.z*3.1-v.y*.40)
    shell('RP58_MailSkirt', [(0,.001,.804,.214,.150),(0,0,.852,.206,.143),(0,0,.975,.195,.122),
                            (0,0,1.022,.172,.112),(0,0,1.065,.164,.112)], mail,rig,'Pelvis')
    shell('RP58_MilitaryBelt', [(0,0,.983,.198,.136),(0,0,1.034,.190,.128)],leather,rig,'Pelvis')
    rod('RP58_BeltFastener',[(.018,-.133,1.005),(.018,-.154,1.005)],[.028,.019],bronze,rig,'Pelvis',sides=18)
    shell('RP58_Helmet', [(0,-.030,1.605,.110,.122),(0,-.037,1.614,.114,.125),(0,-.051,1.628,.112,.129),
                         (0,-.054,1.685,.099,.100),(0,-.061,1.725,.065,.069),(0,-.068,1.746,.028,.032),
                         (0,-.070,1.751,.014,.017)],bronze,rig,'Head',caps=True)
    # Modest collar, cheek guards and rear shelf. No imperial crest in the rank-and-file study.
    shell('RP58_HelmetRim',[(0,-.029,1.601,.112,.125),(0,-.032,1.610,.116,.127)],bronze,rig,'Head')
    rod('RP58_HelmetFinial',[(0,-.069,1.742),(0,-.069,1.768),(0,-.069,1.779)],[.014,.016,.009],bronze,rig,'Head')
    for side in (-1,1):
        panel = [(side*.110,-.092,1.622),(side*.105,-.125,1.596),(side*.091,-.154,1.518),
                 (side*.073,-.137,1.487),(side*.084,-.085,1.502),(side*.109,-.043,1.608)]
        back = [(x-side*.006,y,z) for x,y,z in panel]
        faces = [tuple(range(6)),tuple(reversed(range(6,12)))]+[(i,(i+1)%6,(i+1)%6+6,i+6) for i in range(6)]
        if side < 0:
            faces = [tuple(reversed(f)) for f in faces]
        mesh('RP58_Cheek_'+str(side),panel+back,faces,bronze,rig,'Head',smooth=False)
    for name in ('HeroTunic','HeroTunicSkirt','HeroCollarSeam'):
        bpy.data.objects[name].data.materials[0] = cloth

    cover = weave('RP58_OxideHide',(.48,.255,.145),321)
    cx,cz = .313,1.105
    rx,rz = .251,.481
    sides = 80
    verts = []
    for scale, thickness in ((.015,0),(.35,0),(.68,0),(.94,0),(1.0,0),(1.0,.019),(.74,.019),(.015,.019)):
        for i in range(sides):
            angle=i*TAU/sides
            x,z = rx*scale*cos(angle),rz*scale*sin(angle)
            verts.append((cx+x,-.261+.066*(x/rx)**2+thickness,cz+z))
    faces = [tuple(range(sides))]
    for j in range(7):
        faces.extend((j*sides+i,j*sides+(i+1)%sides,(j+1)*sides+(i+1)%sides,(j+1)*sides+i) for i in range(sides))
    faces.append(tuple(reversed(range(7*sides,8*sides))))
    shield = mesh('RP58_OvalShield',verts,[tuple(reversed(f)) for f in faces],cover,rig,'Hand_L',uv=[((x-cx)/(2*rx)+.5,(z-cz)/(2*rz)+.5) for x,y,z in verts])
    shield.data.materials.append(leather)
    for poly in shield.data.polygons:
        if poly.index > 4*sides:
            poly.material_index=1
    rod('RP58_ShieldBoss',[(cx,-.258,cz),(cx,-.278,cz),(cx,-.304,cz),(cx,-.321,cz)],[.072,.066,.046,.017],steel,rig,'Hand_L',sides=24)
    for i in range(16):
        angle=i*TAU/16
        x = cx+.073*cos(angle)
        z = cz+.073*sin(angle)
        rod('RP58_ShieldBossPin_%02d'%i,[(x,-.261,z),(x,-.270,z)],[.004,.003],bronze,rig,'Hand_L',sides=8)
    # Visual only. This center matches the imported right palm, not the earlier hand-bone tail.
    pivot = Vector((-.292,-.165,.929))
    axis = Vector((.035,-.335,.941)).normalized()
    side = axis.cross(Vector((0,1,0))).normalized()
    def along(d):
        return tuple(pivot+axis*d)
    sword = rod('RP58_Sword',[along(-.063),along(-.046),along(.043),along(.066),along(.090)],
                [.022,.017,.016,.019,.016],leather,rig,'Hand_R',sides=20)
    rod('RP58_SwordPommel',[along(-.077),along(-.069),along(-.057)],[.022,.026,.015],bronze,rig,'Hand_R')
    guard = pivot+axis*.071
    rod('RP58_SwordGuard',[tuple(guard-side*.048),tuple(guard),tuple(guard+side*.048)], [.011,.014,.011],bronze,rig,'Hand_R',sides=16)
    rod('RP58_Blade',[along(.071),along(.13),along(.28),along(.46),along(.551)], [.035,.039,.033,.026,.002],steel,rig,'Hand_R',sides=4,flatten=.21)
    sword['hand_anchor_world_rest'] = tuple(pivot)
    # Tuck the legacy mitten volume away from the held object and author a closed four-finger pose.
    # This is fixed equipment presentation on Hand_R, not an independent finger rig.
    fore = Vector((0,-1,0))
    side = fore.cross(axis).normalized()
    fore = axis.cross(side).normalized()
    def grip(p):
        if -.35 < p.x < -.25 and -.227 < p.y < -.112 and .865 < p.z < .949:
            blend = min(1.,max(0.,(.949-p.z)/.034))
            q = p-pivot
            projection = q.dot(fore)
            if projection > -.024:
                p -= fore*(projection+.024)*blend
        return p
    body = bpy.data.objects['HeroBody']
    uv = body.data.uv_layers.active
    sample = min(body.data.vertices,key=lambda v:(v.co-Vector((-.288,-.184,.920))).length).index
    skin_uv = next((tuple(uv.data[l.index].uv) for l in body.data.loops if l.vertex_index == sample),(.5,.5))
    morph_mesh(body,grip)
    skin = body.data.materials[0]
    for i, offset in enumerate((-.037,-.019,-.002,.015)):
        centre = pivot+axis*offset
        path = [centre+(fore*cos(a)+side*sin(a))*.023
                for a in [-2.38,-1.62,-.90,-.20,.50,1.15,1.83]]
        verts=[]
        for j, at in enumerate(path):
            tangent=(path[min(j+1,len(path)-1)]-path[max(j-1,0)]).normalized()
            cross=axis.cross(tangent).normalized()
            radius=(.0060 if j in (0,len(path)-1) else .0074)-(i*.00045)
            verts.extend(tuple(at+radius*(axis*cos(TAU*k/12)+cross*sin(TAU*k/12))) for k in range(12))
        faces=[(j*12+k,j*12+(k+1)%12,(j+1)*12+(k+1)%12,(j+1)*12+k) for j in range(len(path)-1) for k in range(12)]
        faces.extend([tuple(reversed(range(12))),tuple(range(len(verts)-12,len(verts)))])
        mesh('RP58_ClosedFinger_%d'%i,verts,[tuple(reversed(f)) for f in faces],skin,rig,'Hand_R',
             uv=[(skin_uv[0]+.009*(k%12)/12,skin_uv[1]+.01*(k//12)/len(path)) for k in range(len(verts))])


def caesar(rig, cloth, leather, bronze):
    body = bpy.data.objects['HeroBody']
    def likeness(p):
        if p.z < 1.454:
            return p
        blend = min(1.,(p.z-1.454)/.049)
        cheek = exp(-((p.z-1.563)/.045)**2)
        temple = exp(-((p.z-1.638)/.044)**2)
        chin = exp(-((p.z-1.509)/.023)**2)
        nose = exp(-((p.z-1.574)/.035)**2)*exp(-(p.x/.027)**2)*max(0,min(1,(-p.y-.086)/.051))
        p.x *= 1-blend*(.092*cheek+.043*temple-.024*chin)
        p.y -= blend*(.012*nose+.004*chin*max(0,min(1,(-p.y-.041)/.069)))
        p.z += blend*(.012*temple+.007*chin)
        return p
    morph_mesh(body,likeness)
    for name in ('HeroTunic','HeroTunicSkirt','HeroCollarSeam'):
        bpy.data.objects[name].data.materials[0] = cloth
    # Position the eyeballs in the shaped sockets rather than leaving the old forward protrusion.
    eyes = bpy.data.objects['HeroEyes']
    morphed = eyes.data.vertices
    for vertex in morphed:
        vertex.co.y += .0068
        vertex.co.x *= .985
    eyes.data.update()
    # Project the thin, shallow hair mesh onto the sculpted head; avoid the self-standing wig of v1.
    coords = [v.co.copy() for v in body.data.vertices]
    polygons = [list(f.vertices) for f in body.data.polygons if all(coords[i].z>1.46 for i in f.vertices)]
    field = BVHTree.FromPolygons(coords, polygons)
    low, high = -.047,1.609
    centre = Vector((0,low,high))
    yy,xx=np.indices((384,384))
    strand=.146+.044*np.sin(xx*.89+yy*.049)+.035*np.sin(xx*2.83+np.cos(yy*.030)*1.8)
    strand+=np.random.default_rng(413).uniform(-.015,.015,xx.shape)
    hair=material('RP58_GrizzledHair',(.06,.046,.032),.91,
        texture=pixels('RP58_CaesarHairGrain',np.stack((strand*1.10,strand*1.03,strand*.88),axis=2)))
    verts=[]
    uv=[]
    sides=88
    rows=19
    for j in range(rows):
        v = j/(rows-1)
        for i in range(sides):
            theta=TAU*i/sides
            front=max(0.,-sin(theta))
            hairline=1.65-.96*front**1.05+(.017*sin(theta*11)+.010*cos(theta*27))*(.2+.8*front)
            eta=.012+(hairline-.012)*v
            direction=Vector((cos(theta)*sin(eta),sin(theta)*sin(eta),cos(eta)))
            hit,norm,_,depth=field.ray_cast(centre,direction,.30)
            if hit is None:
                hit=centre+direction*.10
            else:
                # Clamp the slope taper to the head; silhouette follows the ears and temples.
                hit+=direction*(.0011+(.0046+.0015*sin(theta*23-v))*((1-v)**.58))
            verts.append(tuple(hit))
            uv.append((i/sides*2,v))
    faces=[(j*sides+i,(j+1)*sides+i,(j+1)*sides+(i+1)%sides,j*sides+(i+1)%sides)
            for j in range(rows-1) for i in range(sides)]
    mesh('RP58_CaesarHair',verts,faces,hair,rig,'Head',uv=uv)
    mantle = weave('RP58_MadderWool',(.457,.179,.149),219)
    verts = []
    uv = []
    bones = []
    nx,nz = 39,24
    for j in range(nz):
        v = j/(nz-1)
        for i in range(nx):
            u = i/(nx-1)
            angle = -1.27+u*3.66+(u-.4)*.24*v
            spread = .188+.107*v
            x = .010+spread*cos(angle)+.035*v
            y = .012+(.152+.093*v)*sin(angle)+.056*v+(.016+.007*v)*sin(u*TAU*5+v*1.4)*v
            z = 1.457-v*(.771+.058*u)-.050*(u-.4)**2+.021*sin(u*TAU*3)*v*v
            verts.append((x,y,z))
            uv.append((u*1.7,v*2.7))
            bones.append('Spine' if v<.55 else 'Pelvis')
    faces = [(j*nx+i,(j+1)*nx+i,(j+1)*nx+i+1,j*nx+i+1) for j in range(nz-1) for i in range(nx-1)]
    cloth_object = mesh('RP58_Cloak',verts,faces,mantle,rig,bones,uv=uv)
    cloth_object.visible_shadow=True
    rod('RP58_Fibula',[(.143,-.115,1.391),(.143,-.141,1.391)],[.027,.023],bronze,rig,'Spine',sides=24)
    rod('RP58_CloakFastenerLid',[(.143,-.139,1.391),(.143,-.150,1.391)],[.014,.010],leather,rig,'Spine')


def build(identity, source, out):
    bpy.ops.wm.open_mainfile(filepath=str(source))
    bpy.data.objects.remove(bpy.data.objects['FrontierRomanKit'], do_unlink=True)
    rig = bpy.data.objects['FrontierRig']
    bpy.context.scene.frame_set(0)
    leather = material('RP58_UsedLeather',(.105,.052,.030),.69)
    bronze = material('RP58_MatteBronze',(.250,.156,.070),.63,.49)
    steel = material('RP58_MatteForgedIron',(.232,.257,.268),.47,.76)
    is_legion = identity == 'RP58_Legionary'
    cloth = weave('RP58_UndyedTunic' if is_legion else 'RP58_CaesarLinen',(.646,.557,.405) if is_legion else (.782,.699,.55),123)
    if is_legion:
        clad(rig,cloth,leather,bronze,steel)
    else:
        caesar(rig,cloth,leather,bronze)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in bpy.context.scene.objects:
        obj.select_set(obj.type in ('MESH','ARMATURE'))
    bpy.context.view_layer.objects.active = rig
    # The source recipe keeps all NLA tracks muted for the selected rest pose; the NLA exporter samples each track separately.
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(identity+'.blend')),compress=True)
    glb = out/(identity+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',use_selection=True,
        export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_frame_step=1,
        export_animations=True,export_morph=True,export_morph_animation=False,export_def_bones=False)
    with glb.open('rb') as stream:
        header=stream.read(20)
        assert header[:4] == b'glTF'
        manifest=json.loads(stream.read(int.from_bytes(header[12:16],'little')))
    clips = sorted(x['name'] for x in manifest.get('animations', []))
    assert {'idle','march','block','attack'}.issubset(clips), clips
    assert len(manifest['skins'][0]['joints'])==15
    return dict(name=identity,sha256=digest(glb),bytes=glb.stat().st_size,clips=clips,
        source=str(source.relative_to(ROOT)),source_sha256=digest(source),status='reference_candidate')


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    out=args.output.resolve()
    if out == ROOT or ROOT in out.parents:
        parser.error('Write the unapproved candidates outside the repository')
    out.mkdir(parents=True,exist_ok=False)
    records=[build(name,ROOT/'art/frontier_people'/(model+'.blend'),out)
             for name,model in [('RP58_Legionary','legionary'),('RP58_Caesar','officer')]]
    (out/'asset-receipt.json').write_text(json.dumps({'blender':bpy.app.version_string,'assets':records},indent=2)+'\n')
    print('REPUBLIC_REFERENCE_CREATED',[(r['name'],r['bytes']) for r in records])


if __name__=='__main__':
    main()
