#!/usr/bin/env python3
"""Synthetic test-only GLB fixture. No production model or user content."""
import struct, json, zlib, pathlib
root=pathlib.Path("qa/assets/authoring/valdora_r01_market")
root.mkdir(parents=True,exist_ok=True)
def png(rgb):
 def chunk(k,data):
  return struct.pack(">I",len(data))+k+data+struct.pack(">I",zlib.crc32(k+data)&0xffffffff)
 return b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",4,4,8,2,0,0,0))+chunk(b"IDAT",zlib.compress((b"\0"+bytes(rgb)*4)*4))+chunk(b"IEND",b"")
faces=[
 ((0,0,1),[(-.5,-.5,.5),(.5,-.5,.5),(.5,.5,.5),(-.5,.5,.5)]),
 ((0,0,-1),[(.5,-.5,-.5),(-.5,-.5,-.5),(-.5,.5,-.5),(.5,.5,-.5)]),
 ((1,0,0),[(.5,-.5,.5),(.5,-.5,-.5),(.5,.5,-.5),(.5,.5,.5)]),
 ((-1,0,0),[(-.5,-.5,-.5),(-.5,-.5,.5),(-.5,.5,.5),(-.5,.5,-.5)]),
 ((0,1,0),[(-.5,.5,.5),(.5,.5,.5),(.5,.5,-.5),(-.5,.5,-.5)]),
 ((0,-1,0),[(-.5,-.5,-.5),(.5,-.5,-.5),(.5,-.5,.5),(-.5,-.5,.5)])]
pos=[];norm=[];uv=[];indices=[]
for n,vs in faces:
 i=len(pos)//3
 for v,t in zip(vs,[(0,0),(1,0),(1,1),(0,1)]):
  pos.extend(v);norm.extend(n);uv.extend(t)
 indices.extend([i,i+1,i+2,i,i+2,i+3])
b=bytearray();views=[]
def add(payload,target=None):
 b.extend(b"\0"*((-len(b))%4));v={"buffer":0,"byteOffset":len(b),"byteLength":len(payload)}
 if target:v["target"]=target
 views.append(v);b.extend(payload);return len(views)-1
p=add(struct.pack("<%df"%len(pos),*pos),34962)
n=add(struct.pack("<%df"%len(norm),*norm),34962)
u=add(struct.pack("<%df"%len(uv),*uv),34962)
idx=add(struct.pack("<%dH"%len(indices),*indices),34963)
color=add(png((155,96,59)));normal=add(png((128,128,255)));orm=add(png((255,204,0)))
j={"asset":{"version":"2.0","generator":"IMPERATHEN synthetic policy fixture"},"scene":0,"scenes":[{"nodes":[0]}],
 "nodes":[{"name":"FixtureRoot","children":[1]},{"name":"FixtureCube","mesh":0}],
 "meshes":[{"primitives":[{"attributes":{"POSITION":0,"NORMAL":1,"TEXCOORD_0":2},"indices":3,"material":0}]}],
 "accessors":[{"bufferView":p,"componentType":5126,"count":24,"type":"VEC3","min":[-.5,-.5,-.5],"max":[.5,.5,.5]},
 {"bufferView":n,"componentType":5126,"count":24,"type":"VEC3"},{"bufferView":u,"componentType":5126,"count":24,"type":"VEC2"},
 {"bufferView":idx,"componentType":5123,"count":36,"type":"SCALAR","min":[0],"max":[23]}],
 "materials":[{"pbrMetallicRoughness":{"baseColorTexture":{"index":0},"metallicRoughnessTexture":{"index":2}},"normalTexture":{"index":1}}],
 "images":[{"bufferView":x,"mimeType":"image/png"} for x in [color,normal,orm]],"textures":[{"source":i} for i in range(3)],
 "bufferViews":views,"buffers":[{"byteLength":len(b)}]}
s=json.dumps(j,separators=(",",":")).encode();s+=b" "*((-len(s))%4);b.extend(b"\0"*((-len(b))%4))
out=struct.pack("<4sII",b"glTF",2,12+8+len(s)+8+len(b))+struct.pack("<II",len(s),0x4e4f534a)+s+struct.pack("<II",len(b),0x004e4942)+b
for name in ["crate_market_lod1.glb","amphora_storage_lod1.glb"]:(root/name).write_bytes(out)
print("SYNTHETIC_GLB_FIXTURES_WRITTEN",len(out))
