import json,struct,sys,numpy as np
sys.path.insert(0,"/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad")
exec(open(sys.path[0]+"/handweights.py").read().split("p=sys.argv[1]")[0])
p=sys.argv[1]; side=sys.argv[2]; g,bin_=load(p)
skin=g["skins"][0]; names=[g["nodes"][j]["name"] for j in skin["joints"]]
ibm=acc(g,bin_,skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
M=ibm[names.index("Hand_"+side)]
pts=[];lab=[]
code={"Hand_":"H","Palm_":"P","FingerCurl_":"F","Thumb_":"T","Forearm_":"a","ForearmTwist_":"a"}
for mi,m in enumerate(g["meshes"]):
    for pi,pr in enumerate(m["primitives"]):
        if "JOINTS_0" not in pr["attributes"]: continue
        P=acc(g,bin_,pr["attributes"]["POSITION"]).astype(float); J=acc(g,bin_,pr["attributes"]["JOINTS_0"]); W=acc(g,bin_,pr["attributes"]["WEIGHTS_0"]).astype(float)
        dom=J[np.arange(len(J)),W.argmax(1)]
        H=((M[:3,:3]@P.T).T+M[:3,3])*1000
        for jn,c in code.items():
            ji=names.index(jn+side); m_=(dom==ji)&(np.abs(H[:,0])<60)&(H[:,1]>-20)&(H[:,1]<140)&(np.abs(H[:,2])<90)
            if m_.any():
                pts.append(H[m_]); lab+= [c]*int(m_.sum())
                print("mesh",mi,m.get("name"),"prim",pi,jn,int(m_.sum()), "thumbW max", float(W[m_][J[m_]==names.index("Thumb_"+side)].max()) if (J[m_]==names.index("Thumb_"+side)).any() else 0)
P=np.vstack(pts); lab=np.array(lab)
def grid(a,b,title,amin,amax,bmin,bmax,st=5):
    print(title)
    for bv in range(bmax,bmin-st,-st):
        row=""
        for av in range(amin,amax+st,st):
            m=(P[:,a]>=av)&(P[:,a]<av+st)&(P[:,b]>=bv)&(P[:,b]<bv+st)
            if not m.any(): row+="."
            else:
                s=set(lab[m]); row+= ("*" if len(s)>1 else s.pop())
        print("%5d %s"%(bv,row))
grid(2,1,"z (-70..25) across, y down (side view, palm toward -z for civil R / L?)",-70,25,-20,130)
grid(0,2,"x (-45..45) across, z down (view along fingers)",-45,45,-70,25)
