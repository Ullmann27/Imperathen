import json,sys
a=json.load(open(sys.argv[1])); b=json.load(open(sys.argv[2]))
keys=('below_floor_025m_samples','max_penetration_m','max_floor_gap_m','sole_drift_max_m','ankle_drift_max_m','max_root_step_m','travel_m','final_speed_m_s','stance_samples')
for surf in a['passes']:
    for seg in a['passes'][surf]['segments']:
        for actor in ('boy','marcus'):
            x=a['passes'][surf]['segments'][seg][actor]; y=b['passes'][surf]['segments'][seg][actor]
            diff=[k for k in keys if abs(float(x[k])-float(y[k]))>1e-6]
            line=f"{surf:12s} {seg:9s} {actor:6s} "
            if not diff: print(line+"unchanged"); continue
            print(line+" ".join(f"{k.replace('_m','').replace('max_','')}:{float(x[k])*(100 if k.endswith('_m') else 1):.2f}->{float(y[k])*(100 if k.endswith('_m') else 1):.2f}" for k in diff))
