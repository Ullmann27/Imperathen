import json, sys
S='/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad'
E='/home/user/Imperathen-wt/docs/44_integration/evidence/youth_brake_sole_drift_20261202'
keys=('below_floor_025m_samples','max_penetration_m','max_floor_gap_m','sole_drift_max_m')
j0=json.load(open(f'{S}/gate-out4/shift-0.json'))
out={"schema":"imperathen.youth-brake-sole-drift/v2","date":"2026-12-02",
 "base_commit":"91a257eb6142a1a821a7fdcb167cdaa975de72dd",
 "engine":"Godot 4.7.2-stable (official)","presentation":"headless Linux, 60 Hz, LOD0, variant A","android_device_test":False,"graphical":False,
 "command":"godot --headless --path prototype --fixed-fps 60 -s res://tests/valdora_gait_comparison.gd -- --variant=A --view=boy --brake-shift=<ticks> --output=<file>",
 "before":"figure scripts of base_commit (village_person.gd, character_motion.gd) with the --brake-shift option and brake rule",
 "after":"this commit",
 "source":{a:{"model":j0['source'][a]['model'],"sha256":j0['source'][a]['sha256'],"joints":j0['source'][a]['joints']} for a in ('boy','marcus')},
 "shifts":{}}
def pick(j):
    r={"failures":j['failures'],"brake":{},"all_segments":{}}
    for t in ('flat','slope'):
        r['brake'][t]={a:{k:j['passes'][t]['segments']['brake'][a][k] for k in keys} for a in ('boy','marcus')}
    for a in ('boy','marcus'):
        segs=[j['passes'][t]['segments'][s][a] for t in j['passes'] for s in j['passes'][t]['segments']]
        r['all_segments'][a]={"below_floor_025m_samples":sum(x['below_floor_025m_samples'] for x in segs),"max_penetration_m":max(x['max_penetration_m'] for x in segs),
            "max_sole_drift_m":max(x['sole_drift_max_m'] for x in segs)}
    return r
for sh in (0,3,6,9,12,15,18):
    out['shifts'][str(sh)]={lab:pick(json.load(open(f'{S}/{d}/shift-{sh}.json'))) for lab,d in (('before','gait/sweep-before'),('after','gate-out4'))}
json.dump(out,open(E+'/brake-phase-sweep.json','w'),indent=1)
g=json.load(open(f'{S}/gate-out4/summary.json')); g['commit_note']='run on the worktree of this commit before it was committed'
json.dump(g,open(E+'/gate-summary.json','w'),indent=1)
def mx(lab,t,a,k): return max(out['shifts'][s][lab]['brake'][t][a][k] for s in out['shifts'])*100
for a in ('boy','marcus'):
  for t in ('flat','slope'):
    print(a,t,'drift %.1f -> %.1f'%(mx('before',t,a,'sole_drift_max_m'),mx('after',t,a,'sole_drift_max_m')),'hover %.1f -> %.1f'%(mx('before',t,a,'max_floor_gap_m'),mx('after',t,a,'max_floor_gap_m')))
  for lab in ('before','after'):
    print(' ',a,lab,'deep',sum(out['shifts'][s][lab]['all_segments'][a]['below_floor_025m_samples'] for s in out['shifts']),'maxpen %.2f cm'%(max(out['shifts'][s][lab]['all_segments'][a]['max_penetration_m'] for s in out['shifts'])*100),'max drift any segment %.1f cm'%(max(out['shifts'][s][lab]['all_segments'][a]['max_sole_drift_m'] for s in out['shifts'])*100))
print('ref shift0 slope boy', out['shifts']['0']['before']['brake']['slope']['boy'], out['shifts']['0']['after']['brake']['slope']['boy'])
print('ref shift0 flat boy', out['shifts']['0']['before']['brake']['flat']['boy']['sole_drift_max_m'], out['shifts']['0']['after']['brake']['flat']['boy']['sole_drift_max_m'])
print('fails before',[len(out['shifts'][s]['before']['failures']) for s in out['shifts']],'after',[len(out['shifts'][s]['after']['failures']) for s in out['shifts']])
# worst change in non-brake segments vs committed state 7a1ebf20 (sweep-final)
worst={}
for sh in (0,3,6,9,12,15,18):
    a=json.load(open(f'{S}/gait/sweep-final/shift-{sh}.json')); b=json.load(open(f'{S}/gate-out4/shift-{sh}.json'))
    for t in b['passes']:
        for s in b['passes'][t]['segments']:
            for act in ('boy','marcus'):
                for k in ('sole_drift_max_m','max_floor_gap_m','max_penetration_m'):
                    x=a['passes'][t]['segments'][s][act][k]; y=b['passes'][t]['segments'][s][act][k]; d=(y-x)*100
                    if (act,k) not in worst or d>worst[(act,k)][0]: worst[(act,k)]=(d,sh,t,s,x*100,y*100)
for k,v in sorted(worst.items()): print(k,'worst increase vs 7a1ebf20: %+.2f cm at shift %s %s/%s: %.2f -> %.2f'%v)
