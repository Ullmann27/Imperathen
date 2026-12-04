import json,sys
S='/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad'
for lab in sys.argv[1:]:
    print(lab)
    for sh in (0,3,6,9,12,15,18):
        d=json.load(open(f'{S}/gait/sweep-{lab}/shift-{sh}.json'))
        row=[]
        for surf in ('flat','slope'):
            for actor in ('boy','marcus'):
                s=d['passes'][surf]['segments']['brake'][actor]
                row.append(f"{surf[:2]}/{actor[:3]} dr={s['sole_drift_max_m']*100:4.1f} gap={s['max_floor_gap_m']*100:4.1f} pen={s['below_floor_025m_samples']}/{s['max_penetration_m']*100:.1f}")
        other=max(float(d['passes'][p]['segments'][g]['boy']['max_penetration_m']) for p in d['passes'] for g in d['passes'][p]['segments'])
        print(f" {sh:2d} | "+" | ".join(row)+f" | boy maxpen all={other*100:.1f} | fails={len(d['failures'])}")
