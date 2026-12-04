import sys, json, numpy as np
sys.path.insert(0,'/home/user/Imperathen-wt/tools/characters')
from build_youth_civil_outfit import Glb, rest_joints, weld
from pathlib import Path
g=Glb(Path(sys.argv[1]).read_bytes()); d=g.d
J,names=rest_joints(d)
mesh=[m for m in d['meshes'] if any('JOINTS_0' in p['attributes'] for p in m['primitives'])][0]
for pi,p in enumerate(mesh['primitives']):
    v=g.read(p['attributes']['POSITION']).astype(float); f=g.read(p['indices']).reshape(-1,3).astype(int)
    jj=g.read(p['attributes']['JOINTS_0']).astype(int); ww=g.read(p['attributes']['WEIGHTS_0']).astype(float)
    mat=d['materials'][p['material']]['name']
    w,_=weld(v); wf=w[f]
    e=np.concatenate([wf[:,[0,1]],wf[:,[1,2]],wf[:,[2,0]]]); es=np.sort(e,1)
    u,inv,cnt=np.unique(es,axis=0,return_inverse=True,return_counts=True)
    b=e[cnt[inv.reshape(-1)]==1]
    rep=np.zeros(w.max()+1,int); rep[w]=np.arange(len(v))
    nxt={}
    for a,c in b: nxt.setdefault(a,[]).append(c)
    seen=set(); loops=[]
    for a in list(nxt):
        if a in seen: continue
        loop=[a]; seen.add(a); cur=a
        while True:
            c=[x for x in nxt.get(cur,[]) if x not in seen]
            if not c: break
            cur=c[0]; seen.add(cur); loop.append(cur)
        loops.append(loop)
    print(f'PRIM {pi} {mat}: {len(v)} v {len(f)} f, boundary edges {len(b)}, loops {len(loops)}')
    top=names
    rows=[]
    for loop in loops:
        pts=v[rep[loop]]; per=np.linalg.norm(np.roll(pts,-1,0)-pts,axis=1).sum()
        dom=np.bincount(jj[rep[loop]][np.arange(len(loop)),ww[rep[loop]].argmax(1)],minlength=len(names)).argmax()
        rows.append((len(loop),per,pts.mean(0),names[dom],np.ptp(pts,0)))
    rows.sort(key=lambda r:-r[1])
    for n,per,c,dom,ext in rows[:40]:
        print(f'  loop {n:4d} edges perimeter {per*100:6.1f} cm centre ({c[0]:+.3f},{c[1]:.3f},{c[2]:+.3f}) extent ({ext[0]*100:.1f},{ext[1]*100:.1f},{ext[2]*100:.1f}) cm {dom}')
    print('  remaining', len(rows)-40 if len(rows)>40 else 0)
for k in ('Arm_L','Forearm_L','Hand_L','Arm_R','Forearm_R','Hand_R','Clavicle_L','Chest'):
    print(k, np.round(J[k],3))
