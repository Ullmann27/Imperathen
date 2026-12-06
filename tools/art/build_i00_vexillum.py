#!/usr/bin/env python3
"""Original I-00 woven camp standard: real Blender mesh, GLB and transparent Cycles render.
Run with Blender 4.3.2 --background --python-exit-code 1 --python this.py -- --output DIR.
The visual design is a reconstruction, not an authenticated surviving flag.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils import Vector

args=argparse.ArgumentParser()
args.add_argument("--output",required=True)
out=Path(args.parse_args(sys.argv[sys.argv.index("--")+1:]).output).resolve()
out.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
WIDTH=HEIGHT=.68
TOP=2.82
FRONT=.082
GRID=24
FRINGE=72

def material(name,color,roughness,metal=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*color,1)
    p.inputs["Roughness"].default_value=roughness
    p.inputs["Metallic"].default_value=metal
    return m

wood=material("Dark stained ash",(.14,.075,.037),.81)
bronze=material("Weathered bronze",(.37,.26,.12),.52,.68)
cord=material("Dark binding",(.12,.07,.042),.92)
cloth_mat=material("Woven madder textile",(.32,.055,.033),.8)
# Baked original colour atlas. A camp standard is working kit: hand-woven
# linen with uneven madder dye, a hand-painted ochre wreath, a stitched hem,
# fold abrasion and field dirt. No ornamental frame or medallion, no legion
# number and no archaeological attribution.
def smooth_noise(rng, n, cells):
    """Band-limited noise: random lattice, bicubic-like upsampling by FFT zero padding."""
    grid = rng.standard_normal((cells, cells)).astype(np.float32)
    spec = np.fft.fft2(grid)
    big = np.zeros((n, n), np.complex64)
    h = cells // 2
    big[:h, :h] = spec[:h, :h]; big[:h, -h:] = spec[:h, -h:]
    big[-h:, :h] = spec[-h:, :h]; big[-h:, -h:] = spec[-h:, -h:]
    field = np.fft.ifft2(big).real
    return (field / (np.abs(field).max() + 1e-9)).astype(np.float32)

def build_atlas(n=768, seed=27):
    rng = np.random.default_rng(seed)
    x, y = np.meshgrid((np.arange(n, dtype=np.float32) + .5) / n, 1 - (np.arange(n, dtype=np.float32) + .5) / n)
    # Hand-spun plain weave: every warp and weft thread has its own thickness
    # and its own dye uptake; no two threads repeat.
    threads = 256
    warp = rng.normal(0, 1, threads).astype(np.float32)
    weft = rng.normal(0, 1, threads).astype(np.float32)
    ix = np.minimum((x * threads).astype(int), threads - 1)
    iy = np.minimum((y * threads).astype(int), threads - 1)
    fx = x * threads - ix
    fy = y * threads - iy
    over = ((ix + iy) % 2 == 0)
    ridge_w = np.sin(fx * math.pi) ** .7
    ridge_f = np.sin(fy * math.pi) ** .7
    weave = np.where(over, ridge_w * (1 + .10 * warp[ix]), ridge_f * (1 + .10 * weft[iy]))
    # Slubs: a few thicker stretches of yarn, each only part of the width.
    slub_w = (np.abs(warp[ix]) > 2.1) * np.clip(smooth_noise(rng, n, 12) * 2.2, 0, 1)
    slub_f = (np.abs(weft[iy]) > 2.1) * np.clip(smooth_noise(rng, n, 12) * 2.2, 0, 1)
    thread_tone = .010 * warp[ix] + .010 * weft[iy] + .07 * (slub_w + slub_f)
    # Madder vat dye: uneven uptake, sun-bleached towards the top folds,
    # field dirt and damp drawn up from the lower hem.
    blotch = .6 * smooth_noise(rng, n, 6) + .4 * smooth_noise(rng, n, 18)
    streak = smooth_noise(rng, n, 10)[n // 2][None, :].repeat(n, 0)      # vertical run marks
    dye = np.array([.50, .105, .085], np.float32) * (1 + .21 * blotch + .09 * streak)[..., None]
    faded = np.clip(.5 * smooth_noise(rng, n, 5) + .9 * (y - .55), 0, 1)
    dye = dye * (1 - .36 * faded[..., None]) + np.array([.60, .31, .23], np.float32) * (.36 * faded[..., None])
    # Abrasion along the folds the cloth was stored in.
    for at, axis in ((.335, y), (.668, y), (.5, x)):
        crease = np.exp(-((axis - at - .006 * smooth_noise(rng, n, 9)) / .0045) ** 2) * (.55 + .45 * smooth_noise(rng, n, 22))
        dye = dye * (1 - .20 * crease[..., None]) + np.array([.62, .36, .28], np.float32) * (.20 * crease[..., None])
    grime = np.clip((.34 - y) / .34, 0, 1) ** 1.3 * (.70 + .30 * smooth_noise(rng, n, 14))
    dye = dye * (1 - .66 * grime[..., None]) + np.array([.19, .14, .10], np.float32) * (.66 * grime[..., None])
    # Painted ochre laurel wreath, open at the top and tied below. Brushed
    # pigment sits thin on the yarn ridges and breaks up between them.
    cx, cy, radius = .5, .52, .185
    paint = np.zeros((n, n), np.float32)
    def leaf(theta, branch, splay, length, width):
        # Lanceolate leaf growing from the stem towards the open top.
        px, py = cx + radius * math.cos(theta), cy + radius * math.sin(theta)
        direction = theta + branch * math.pi / 2 + splay
        dx, dy = x - px, y - py
        along = dx * math.cos(direction) + dy * math.sin(direction)
        across = -dx * math.sin(direction) + dy * math.cos(direction)
        s = np.clip(along / length, 0, 1)
        half = width * 2.2 * s ** .55 * (1 - s) ** .85
        return np.clip(1 - np.abs(across) / np.maximum(half, 1e-5), 0, 1) ** .5 * ((along > 0) & (along < length))
    for branch in (1, -1):
        for i in range(12):
            theta = -math.pi / 2 + branch * (.20 + i * .222)
            scale = 1 - .022 * i + rng.normal(0, .05)
            for splay in (.62, -.62, 0.0):
                bend = rng.normal(0, .07)
                size = .050 if splay else .042
                paint = np.maximum(paint, leaf(theta + rng.normal(0, .02), branch, branch * (splay + bend), size * scale, .0105 * scale))
    q = np.sqrt((x - cx) ** 2 + (y - cy) ** 2)
    angle = np.arctan2(y - cy, x - cx)
    stem = (np.abs(q - radius) < .0030) & (np.abs(np.angle(np.exp(1j * (angle + math.pi / 2)))) < 2.70)
    paint = np.maximum(paint, stem.astype(np.float32) * .85)
    for side in (1, -1):                                            # ribbon ends of the tie
        dx, dy = x - (cx + side * .012), y - (cy - radius - .004)
        a = -math.pi / 2 + side * .62
        along = dx * math.cos(a) + dy * math.sin(a)
        across = -dx * math.sin(a) + dy * math.cos(a) + .012 * np.sin(along * 60)
        paint = np.maximum(paint, ((along > 0) & (along < .095) & (np.abs(across) < .0055 * (1 - along / .15))).astype(np.float32) * .9)
    brush = np.clip(.62 + .42 * smooth_noise(rng, n, 40) + .24 * smooth_noise(rng, n, 96), 0, 1)
    cover = np.clip(paint * 1.5, 0, 1) * brush * (.55 + .45 * np.clip(weave, 0, 1))
    ochre = np.array([.63, .46, .22], np.float32) * (1 + .10 * blotch)[..., None]
    rgb = dye * (1 - cover[..., None]) + ochre * cover[..., None]
    # Folded and whip-stitched hem on the three free edges; the top edge is
    # rolled around the crossbar cord.
    edge_side = np.minimum(x, 1 - x)
    hem = (np.minimum(edge_side, y) < .022).astype(np.float32)
    rgb *= (1 - .10 * hem)[..., None]
    stitch_line = (np.abs(np.minimum(edge_side, y) - .024) < .0022)
    stitch = stitch_line & (((x + y) * 54 % 1) < .55)
    rgb = np.where(stitch[..., None], rgb * .62 + np.array([.20, .15, .10], np.float32) * .38, rgb)
    roll = np.clip((y - .955) / .045, 0, 1)
    rgb *= (1 - .18 * roll * (.6 + .4 * np.sin(x * math.tau * 9)))[..., None]
    rgb *= (.86 + .15 * np.clip(weave, 0, 1.4) + thread_tone)[..., None]
    return np.clip(rgb, 0, 1)

n=768
# build_atlas() returns the cloth with the crossbar edge in the first row;
# Blender stores image rows from the bottom up.
rgb=build_atlas(n)[::-1]
pixels=np.ones((n,n,4),np.float32)
pixels[:,:,:3]=np.clip(rgb,0,1)
atlas=bpy.data.images.new("Original textile atlas",width=n,height=n,alpha=False)
atlas.pixels.foreach_set(pixels.reshape(-1))
atlas.filepath_raw=str(out/"i00_vexillum_textile.png")
atlas.file_format="PNG"
atlas.save()
atlas.pack()
nodes=cloth_mat.node_tree.nodes
tex=nodes.new("ShaderNodeTexImage")
tex.image=atlas
tex.extension="EXTEND"
cloth_mat.node_tree.links.new(tex.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])

def xyz(x,y,z):
    return (x,-z,y)

def cylinder(name,radius,depth,at,mat,horizontal=False,tip=None):
    if tip is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=radius,depth=depth,location=xyz(*at))
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=24,radius1=radius,radius2=tip,depth=depth,location=xyz(*at))
    obj=bpy.context.object
    obj.name=name
    if horizontal:
        obj.rotation_euler.y=math.pi/2
    obj.data.materials.append(mat)
    bevel=obj.modifiers.new("Soft worn edges","BEVEL")
    bevel.width=.002
    bevel.segments=2
    obj.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
    return obj

cylinder("Mast",.035,3.04,(0,1.52,0),wood)
cylinder("Crossbar",.018,WIDTH+.16,(0,TOP+.018,FRONT),wood,True)
cylinder("CrossbarFitting",.045,.12,(0,TOP+.018,0),bronze)
cylinder("Finial",.042,.21,(0,3.105,0),bronze,tip=.002)
# Plain ferrules and thin cord lashings; nothing on a field standard is chunky.
for side in [-1,1]:
    cylinder("CrossbarCap",.0215,.022,(side*(WIDTH/2+.069),TOP+.018,FRONT),bronze,True)
for x0 in [-.315,-.235,-.155,-.075,.075,.155,.235,.315]:
    cylinder("SewnBinding",.0208,.011,(x0,TOP+.018,FRONT),cord,True)
verts,uvs,faces=[],[],[]
def vertex(u,v):
    verts.append(xyz((u-.5)*WIDTH,TOP-v*HEIGHT,FRONT))
    uvs.append((u,v))
for row in range(GRID+1):
    for col in range(GRID+1):
        vertex(col/GRID,row/GRID)
for row in range(GRID):
    for col in range(GRID):
        a=row*(GRID+1)+col
        b,c=a+1,a+GRID+1
        faces.extend(((a,c,b),(b,c,c+1)))
# Fringe: the knotted warp ends of the cloth itself. Thin strands of uneven
# length and lean, not broad tabs in a second colour.
strands=np.random.default_rng(11)
for i in range(FRINGE):
    centre=(i+.5+strands.normal(0,.12))/FRINGE
    half=.5/FRINGE*(.40+.18*strands.random())
    v1=1+(.038+.036*strands.random())/HEIGHT
    lean=strands.normal(0,.004)
    j=len(verts)
    for u,v in [(centre-half,1),(centre+half,1),(centre-half*.55+lean,v1),(centre+half*.55+lean,v1)]:
        vertex(min(1.0,max(0.0,u)),v)
    faces.extend(((j,j+2,j+1),(j+1,j+2,j+3)))
mesh=bpy.data.meshes.new("Pinned cloth lattice and fringe")
mesh.from_pydata(verts,[],faces)
mesh.update()
obj=bpy.data.objects.new("VexillumCloth",mesh)
bpy.context.collection.objects.link(obj)
mesh.materials.append(cloth_mat)
uv=mesh.uv_layers.new(name="ClothUV")
for p in mesh.polygons:
    p.use_smooth=True
    for loop in p.loop_indices:
        u,v=uvs[mesh.loops[loop].vertex_index]
        uv.data[loop].uv=(u,1-v)
# Export the rest mesh; the exact same bounded fold drives the runtime shader.
bpy.ops.object.select_all(action="SELECT")
glb=out/"i00_vexillum.glb"
bpy.ops.export_scene.gltf(filepath=str(glb),export_format="GLB",use_selection=True)
# Editable Blender preview pose: same wind equation, no world-space transform.
obj.shape_key_add(name="Basis")
fold=obj.shape_key_add(name="WindFold")
seconds=.78
for i,(u,v) in enumerate(uvs):
    a=math.tau*(.60*seconds+1.10*u)+3.6*v
    b=math.tau*(1.25*seconds-.80*u)+5*v
    dz=v*v*(.09+.075*math.sin(a)+.028*math.sin(b))
    fold.data[i].co.y-=dz
fold.value=1.0
scene=bpy.context.scene
scene.render.engine="CYCLES"
scene.cycles.device="CPU"
scene.cycles.samples=48
scene.cycles.use_denoising=True
scene.render.film_transparent=True
scene.render.image_settings.file_format="PNG"
scene.render.image_settings.color_mode="RGBA"
scene.render.image_settings.color_depth="8"
scene.render.resolution_percentage=100
scene.render.resolution_x=768
scene.render.resolution_y=1152
scene.world.color=(.22,.22,.22)
def point_at(o,at):
    o.rotation_euler=(Vector(at)-o.location).to_track_quat("-Z","Y").to_euler()
def area(name,location,at,energy,size,color):
    bpy.ops.object.light_add(type="AREA",location=location)
    light=bpy.context.object
    light.name=name
    light.data.energy=energy
    light.data.shape="DISK"
    light.data.size=size
    light.data.color=color
    point_at(light,at)
area("Overcast key",(2.3,-3.0,4.6),(0,0,2.2),480,4.0,(.82,.9,1.0))
area("Warm bounce",(-2,-2.4,2.3),(0,0,1.8),140,3.0,(1.0,.83,.68))
area("Rim",(1,1.6,3.8),(0,0,2.6),220,2.5,(.90,.94,1.0))
bpy.ops.object.camera_add(location=(2.7,-6.8,2.7))
camera=bpy.context.object
camera.data.type="ORTHO"
camera.data.ortho_scale=3.65
point_at(camera,(0,0,1.60))
scene.camera=camera
scene.render.filepath=str(out/"i00_vexillum_transparent.png")
bpy.ops.wm.save_as_mainfile(filepath=str(out/"i00_vexillum.blend"))
bpy.ops.render.render(write_still=True)
image=bpy.data.images.load(scene.render.filepath,check_existing=False)
px=np.empty(image.size[0]*image.size[1]*4,dtype=np.float32)
image.pixels.foreach_get(px)
alpha=px[3::4]
assert float(alpha.min())<.01 and float(alpha.max())>.99
# Detail proof from same mesh, light and fold, not an image-generation stand-in.
camera.location=(.65,-2.5,2.75)
camera.data.ortho_scale=1.05
point_at(camera,(0,-.08,2.48))
scene.render.resolution_x=960
scene.render.resolution_y=960
scene.render.filepath=str(out/"i00_vexillum_detail.png")
bpy.ops.render.render(write_still=True)
manifest={"design":"Original Roman-inspired reconstruction, not a surviving historically authenticated flag","blender":bpy.app.version_string,"cloth_vertices":len(verts),"cloth_triangles":len(faces),"alpha_min":float(alpha.min()),"alpha_max":float(alpha.max()),"files":{}}
for name in ["i00_vexillum.glb","i00_vexillum.blend","i00_vexillum_transparent.png","i00_vexillum_detail.png","i00_vexillum_textile.png"]:
    p=out/name
    manifest["files"][name]={"sha256":hashlib.sha256(p.read_bytes()).hexdigest(),"bytes":p.stat().st_size}
(out/"i00_vexillum.json").write_text(json.dumps(manifest,indent=2)+"\n")
print("I00_BLENDER_ASSET_PASS",json.dumps(manifest))
