import json,sys
S='/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad'
ref=sys.argv[1]; lab=sys.argv[2]
for sh in sys.argv[3:]:
    a=json.load(open(f'{S}/gait/sweep-{ref}/shift-{sh}.json')); b=json.load(open(f'{S}/gait/sweep-{lab}/shift-{sh}.json'))
    out=[]
    for t in a['passes']:
        for g in a['passes'][t]['segments']:
            for act in ('boy','marcus'):
                x=a['passes'][t]['segments'][g][act]; y=b['passes'][t]['segments'][g][act]
                for k,th in (('sole_drift_max_m',0.003),('max_floor_gap_m',0.003),('max_penetration_m',0.002)):
                    if abs(x[k]-y[k])>th: out.append(f"{t}/{g}/{act} {k[:10]} {x[k]*100:.1f}->{y[k]*100:.1f}")
    print(sh, 'fails',len(b['failures']), '; '.join(out) or 'no change > 3 mm')
