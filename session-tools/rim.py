import sys, numpy as np
sys.path.insert(0,'/home/user/Imperathen-wt/tools/characters')
from pathlib import Path
import rebuild_youth_civil_arms as R
g=R.Glb(Path(sys.argv[1]).read_bytes()); J,names=R.rest_joints(g.d)
for p in R.body(g)['primitives']:
    if R.material_name(g,p) not in R.SKIN_MATERIALS: continue
    v,share=R.skin_arrays(g,p,names); f=R.raw(g,p['indices']).reshape(-1,3).astype(int); c=v[f].mean(1)
    w,_=R.weld(v); bord=R.on_border(w[f],np.ones(len(f),bool))
    for side in 'LR':
        B,C=J['Forearm_'+side],J['Hand_'+side]; ax=R.unit(C-B); L=np.linalg.norm(C-B); rel=c-B; t=rel@ax/L
        flat=rel-np.outer(rel@ax,ax); e1=R.unit(np.array([1.,0,0])-ax*ax[0]); e2=np.cross(ax,e1)
        rho=np.hypot(flat@e1/R.HAND_BASE_M[0],flat@e2/R.HAND_BASE_M[1])
        limb=(share['arm'+side]+share['hand'+side])[f].mean(1)>0.5
        print(R.material_name(g,p),side,'hand joint',np.round(C,3),'FingerCurl',np.round(J['FingerCurl_'+side],3),'Palm',np.round(J['Palm_'+side],3))
        for lo in np.arange(0.96,1.30,0.03):
            m=limb&(t>=lo)&(t<lo+0.03)
            if m.any(): print(f'   t {lo:.2f}: {m.sum():3d} faces rho {rho[m].min():.2f}-{np.median(rho[m]):.2f}-{rho[m].max():.2f}  border {int(bord[m].sum()):3d}  x {flat[m]@e1@np.ones(1) if False else (flat[m]@e1).min()*100:+.1f}..{(flat[m]@e1).max()*100:+.1f}  y {(flat[m]@e2).min()*100:+.1f}..{(flat[m]@e2).max()*100:+.1f} cm')
