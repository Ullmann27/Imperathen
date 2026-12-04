import json,sys
# usage: tr.py file surf actor [gapthr] [driftthr]
d=json.load(open(sys.argv[1])); surf=sys.argv[2]; actor=sys.argv[3]
gt=float(sys.argv[4]) if len(sys.argv)>4 else 4; dt=float(sys.argv[5]) if len(sys.argv)>5 else 2.5
tr=d['passes'][surf]['segments']['brake']['trace']
prev=None; pa={}; rows=[]
for i,e in enumerate(tr[:70]):
    b=e[actor]; f=b['feet']; r=b['root']; out=[]; flag=False
    for s in 'LR':
        a=f[s]['ankle']
        dz = 0 if s not in pa else ((a[0]-pa[s][0])**2+(a[2]-pa[s][2])**2)**.5*100
        pa[s]=a
        u=(b['phase']+(0.5 if s=='L' else 0))%1
        g=f[s].get('sole_gap_m',9)*100; dr=f[s].get('stance_drift_m',0)*100
        if (f[s]['supported'] and g>gt) or dr>dt: flag=True
        out.append(f"{s} u={u:.2f} {'S' if f[s]['supported'] else '-'} gap={g:5.1f} v={dz:4.1f} dr={dr:4.1f}")
    v = 0 if prev is None else ((r[0]-prev[0])**2+(r[2]-prev[2])**2)**.5*100
    prev=r
    rows.append((flag,f"{i:2d} {b['clip']:5s} ph={b['phase']:.3f} root_v={v:4.1f} | "+" | ".join(out)))
for i,(fl,t) in enumerate(rows):
    if any(rows[j][0] for j in range(max(0,i-2),min(len(rows),i+3))): print(t)
