import json,struct,sys,numpy as np
def load(p):
    b=open(p,"rb").read(); jl=struct.unpack("<I",b[12:16])[0]; g=json.loads(b[20:20+jl]); return g,b[20+jl+8:]
def acc(g,bin_,i):
    a=g["accessors"][i]; v=g["bufferViews"][a["bufferView"]]
    n={"VEC3":3,"SCALAR":1,"VEC2":2,"VEC4":4,"MAT4":16}[a["type"]]
    dt={5126:"<f4",5123:"<u2",5125:"<u4",5121:"u1"}[a["componentType"]]
    off=v.get("byteOffset",0)+a.get("byteOffset",0); st=v.get("byteStride",0); sz=np.dtype(dt).itemsize*n
    if st and st!=sz:
        raw=np.frombuffer(bin_,dtype="u1",count=st*(a["count"]-1)+sz,offset=off)
        idx=(np.arange(a["count"])[:,None]*st+np.arange(sz)[None,:]).ravel()
        return np.frombuffer(raw[idx].tobytes(),dtype=dt).reshape(-1,n)
    return np.frombuffer(bin_,dtype=dt,count=a["count"]*n,offset=off).reshape(-1,n)
p=sys.argv[1]; g,bin_=load(p)
skin=g["skins"][0]; names=[g["nodes"][j]["name"] for j in skin["joints"]]
ibm=acc(g,bin_,skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
for side in "LR":
    hj=names.index("Hand_"+side); M=ibm[hj]
    tot={}
    for mi,m in enumerate(g["meshes"]):
        for pr in m["primitives"]:
            if "JOINTS_0" not in pr["attributes"]: continue
            P=acc(g,bin_,pr["attributes"]["POSITION"]).astype(float); J=acc(g,bin_,pr["attributes"]["JOINTS_0"]); W=acc(g,bin_,pr["attributes"]["WEIGHTS_0"]).astype(float)
            if W.max()>1.5: W=W/W.sum(1,keepdims=True)
            dom=J[np.arange(len(J)),W.argmax(1)]
            H=(M[:3,:3]@P.T).T+M[:3,3]
            for jn in ["Hand_","Palm_","FingerCurl_","Thumb_"]:
                ji=names.index(jn+side); m_=dom==ji
                if m_.any(): tot.setdefault(jn,[]).append(H[m_])
    print(p.split("/")[-1],"side",side)
    for jn,l in tot.items():
        H=np.vstack(l)*1000
        far=H[np.abs(H[:,2])>30]
        print("  %-11s n=%5d  x %6.1f..%6.1f  y %6.1f..%6.1f  z %6.1f..%6.1f | |z|>30mm: %d%s"%(jn,len(H),H[:,0].min(),H[:,0].max(),H[:,1].min(),H[:,1].max(),H[:,2].min(),H[:,2].max(),len(far),("  y %.0f..%.0f"%(far[:,1].min(),far[:,1].max()) if len(far) else "")))
