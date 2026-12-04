import sys, json, numpy as np
sys.path.insert(0,'/home/user/Imperathen-wt/tools/characters')
from build_youth_civil_outfit import Glb, rest_joints
from pathlib import Path
g=Glb(Path(sys.argv[1]).read_bytes()); d=g.d
J,names=rest_joints(d)
print('materials',[(m['name'],list(m.get('pbrMetallicRoughness',{}).keys()),m.get('doubleSided'), 'normalTexture' in m) for m in d['materials']])
print('textures',len(d.get('textures',[])),'images',[(i.get('name'),i.get('mimeType')) for i in d.get('images',[])])
mesh=[m for m in d['meshes'] if any('JOINTS_0' in p['attributes'] for p in m['primitives'])][0]
print('mesh',mesh['name'],'prims',[(d['materials'][p['material']]['name'],sorted(p['attributes']),len(p.get('targets',[]))) for p in mesh['primitives']], 'extras',list(mesh.get('extras',{}).keys()))
print('anims',len(d.get('animations',[])),'twist tracks',sum(1 for a in d.get('animations',[]) for c in a['channels'] if 'Twist' in d['nodes'][c['target']['node']]['name']))
p=mesh['primitives'][0]
v=g.read(p['attributes']['POSITION']).astype(float); f=g.read(p['indices']).reshape(-1,3).astype(int)
jj=g.read(p['attributes']['JOINTS_0']).astype(int); ww=g.read(p['attributes']['WEIGHTS_0']).astype(float)
dom=np.array(names)[jj[np.arange(len(v)),ww.argmax(1)]]
for s in 'LR':
    for a,b,label in (('Arm','Forearm','upper'),('Forearm','Hand','fore')):
        A,B=J[f'{a}_{s}'],J[f'{b}_{s}']; ax=(B-A); L=np.linalg.norm(ax); ax/=L
        rel=v-A; t=rel@ax/L; rad=np.linalg.norm(rel-np.outer(rel@ax,ax),axis=1)
        near=(rad<0.09)&(v[:,0]*(1 if s=='L' else -1)>0.1)
        out=[]
        for lo in np.arange(-0.1,1.3,0.1):
            m=near&(t>=lo)&(t<lo+0.1)
            if m.sum()>3: out.append(f'{lo:+.1f}:{np.median(rad[m])*100:.1f}/{rad[m].min()*100:.1f}-{rad[m].max()*100:.1f}cm n{m.sum()} {",".join(sorted(set(x.split("_")[0] for x in dom[m])))}')
            else: out.append(f'{lo:+.1f}:n{m.sum()}')
        print(s,label,f'len {L*100:.1f}cm', ' | '.join(out))
