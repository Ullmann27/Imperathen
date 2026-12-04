import sys, numpy as np
sys.path.insert(0,'/home/user/Imperathen-wt/tools/characters')
from pathlib import Path
import rebuild_youth_civil_arms as R
g=R.Glb(Path(sys.argv[1]).read_bytes()); J,names=R.rest_joints(g.d)
for p in R.body(g)['primitives']:
    if R.material_name(g,p) not in R.SKIN_MATERIALS: continue
    v,share=R.skin_arrays(g,p,names); f=R.raw(g,p['indices']).reshape(-1,3).astype(int); tri=v[f]; c=tri.mean(1)
    jj=R.raw(g,p['attributes']['JOINTS_0']).astype(int); ww=g.read(p['attributes']['WEIGHTS_0'])
    dom=np.array(names)[jj[np.arange(len(v)),ww.argmax(1)]]
    w,_=R.weld(v); bord=R.on_border(w[f],np.ones(len(f),bool))
    for side in 'L':
        B,C=J['Forearm_'+side],J['Hand_'+side]; ax=R.unit(C-B); L=np.linalg.norm(C-B); rel=c-B; t=rel@ax/L
        flat=rel-np.outer(rel@ax,ax); rad=np.linalg.norm(flat,axis=1)
        n=np.abs(R.unit(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]))@ax)
        lim=(share['arm'+side]+share['hand'+side])[f].mean(1)
        area=np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)*5000
        m=(t>0.9)&(t<1.2)&(rad<0.09)&(c[:,0]>0.15)
        print(R.material_name(g,p),'faces in zone',m.sum())
        for i in np.flatnonzero(m)[np.argsort(t[m])][:60]:
            print(f'  t {t[i]:.3f} rad {rad[i]*100:4.1f} |n.ax| {n[i]:.2f} limb {lim[i]:.2f} border {int(bord[i])} area {area[i]:.2f}cm2 dom {",".join(dom[f[i]])}')
