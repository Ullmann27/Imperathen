import sys, numpy as np
sys.path.insert(0,'/home/user/Imperathen-wt/tools/characters')
from pathlib import Path
import rebuild_youth_civil_arms as R
g=R.Glb(Path(sys.argv[1]).read_bytes()); J,names=R.rest_joints(g.d)
p=next(p for p in R.body(g)['primitives'] if R.material_name(g,p)=='Material_0')
v,share=R.skin_arrays(g,p,names)
for side in 'LR':
    B,C=J['Forearm_'+side],J['Hand_'+side]; ax=R.unit(C-B); L=np.linalg.norm(C-B); rel=v-B; t=rel@ax/L
    for lo,hi in ((0.99,1.035),(1.035,1.07),(1.05,1.10),(1.08,1.14)):
        m=(share['hand'+side]>0.5)&(t>lo)&(t<hi)
        flat=rel[m]-np.outer(rel[m]@ax,ax)
        e1=np.linalg.svd(flat-flat.mean(0),full_matrices=False)[2][0]; e1=R.unit(e1-ax*(e1@ax)); e2=np.cross(ax,e1)
        x,y=flat@e1,flat@e2
        q=lambda a:(np.percentile(a,4),np.percentile(a,96))
        (x0,x1),(y0,y1)=q(x),q(y)
        print(side,f'{lo}-{hi} n={m.sum():3d} semi full ({(x.max()-x.min())*50:.1f},{(y.max()-y.min())*50:.1f}) cm, 4-96% ({(x1-x0)*50:.1f},{(y1-y0)*50:.1f}) centre off ({(x0+x1)*50:.1f},{(y0+y1)*50:.1f}) cm e1 {np.round(e1,2)}')
