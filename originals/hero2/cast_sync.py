import json, urllib.request, os, hashlib
S="/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad"
H={"Authorization":"Bearer dummy","Content-Type":"application/json"}
def call(method,path,body=None):
    req=urllib.request.Request("https://api.meshy.ai"+path,data=json.dumps(body).encode() if body else None,headers=H,method=method)
    try:
        r=urllib.request.urlopen(req,timeout=120); return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e: return e.code, e.read().decode()[:300]
def fetch(url,out):
    if os.path.exists(out): return
    d=urllib.request.urlopen(url,timeout=600).read(); open(out,"wb").write(d); print(" saved",os.path.basename(out),len(d),hashlib.sha256(d).hexdigest())
os.makedirs(S+"/cast2",exist_ok=True)
T=json.load(open(S+"/hero2/cast2_tasks.json"))
for n in ("aurelia","decimus"):
    s,j=call("GET","/openapi/v1/convert/"+T[n]["convert"][1]["result"]); print(n,"convert",j.get("status"))
    if j.get("status")=="SUCCEEDED":
        urls=j.get("model_urls") or j.get("result") or {}
        u=urls.get("glb") if isinstance(urls,dict) else None
        if u: fetch(u,f"{S}/cast2/{n}_original.glb")
        else: print(list(j.keys()), str(j)[:300])
    s,j=call("GET","/openapi/v1/rigging/"+T[n]["rig"][1]["result"]); print(n,"rig",j.get("status"),j.get("progress"),(j.get("task_error") or {}).get("message"))
    if j.get("status")=="SUCCEEDED":
        r=j["result"]; fetch(r["rigged_character_glb_url"],f"{S}/cast2/{n}_rigged.glb")
        b=r.get("basic_animations") or {}
        fetch(b["walking_glb_url"],f"{S}/cast2/{n}_walking.glb"); fetch(b["running_glb_url"],f"{S}/cast2/{n}_running.glb")
s,j=call("GET","/openapi/v2/text-to-3d/"+T["cassia_preview"][1]["result"]); print("cassia preview",j.get("status"),j.get("progress"))
if j.get("status")=="SUCCEEDED" and j.get("thumbnail_url"): fetch(j["thumbnail_url"],S+"/cast2/cassia_preview.png")
print(call("GET","/openapi/v1/balance")[1])
