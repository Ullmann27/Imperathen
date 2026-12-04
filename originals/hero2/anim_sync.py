import json, urllib.request, os, sys
S="/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad"
H={"Authorization":"Bearer dummy","Content-Type":"application/json"}
def call(method,path,body=None):
    req=urllib.request.Request("https://api.meshy.ai"+path,data=json.dumps(body).encode() if body else None,headers=H,method=method)
    try:
        r=urllib.request.urlopen(req,timeout=120); return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e: return e.code, e.read().decode()[:300]
rigs=json.load(open(S+"/hero2/rig_tasks.json")); tasks=json.load(open(S+"/hero2/anim_tasks.json"))
for n,acts in tasks.items():
    for clip,t in acts.items():
        if t["resp"][0]!=202:
            t["resp"]=list(call("POST","/openapi/v1/animations",{"rig_task_id":rigs[n][1]["result"],"action_id":t["action_id"]})); print("retry",n,clip,t["resp"][0])
            continue
        out=f"{S}/parents_rig/{n}_{clip}.glb"
        if os.path.exists(out): continue
        s,j=call("GET","/openapi/v1/animations/"+t["resp"][1]["result"])
        st=j.get("status") if isinstance(j,dict) else j
        if st=="SUCCEEDED":
            r=j["result"]; u=r.get("animation_glb_url")
            d=urllib.request.urlopen(u,timeout=300).read(); open(out,"wb").write(d); print("got",n,clip,len(d))
        else: print(n,clip,st,j.get("progress") if isinstance(j,dict) else "", (j.get("task_error") or {}).get("message","") if isinstance(j,dict) else "")
json.dump(tasks,open(S+"/hero2/anim_tasks.json","w"),indent=1)
s,j=call("GET","/openapi/v1/multi-image-to-3d/"+json.load(open(S+"/hero2/hero_task.json"))[1]["result"]); print("hero",j.get("status"),j.get("progress"))
print(call("GET","/openapi/v1/balance")[1])
