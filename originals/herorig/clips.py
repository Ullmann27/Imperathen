import json, sys, time, urllib.request
from pathlib import Path
HERE = Path(__file__).resolve().parent
API = "https://api.meshy.ai/openapi/v1/"
STATE = HERE / "state.json"
state = json.loads(STATE.read_text())
ACTIONS = {"pick_up": 276, "uppercut": 194, "kick": None}
def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, headers={"Authorization": "Bearer dummy", "Content-Type": "application/json"},
                                 data=json.dumps(body).encode() if body is not None else None)
    try:
        with urllib.request.urlopen(req, timeout=180) as r: return json.loads(r.read())
    except urllib.error.HTTPError as e:
        return {"http_error": e.code, "message": e.read().decode(errors="replace")[:400]}
    except Exception as e:
        return {"http_error": -1, "message": str(e)}
ACTIONS["kick"] = int(sys.argv[1])
clips = state.setdefault("clips", {})
for name, action in ACTIONS.items():
    if name in clips: continue
    answer = call("POST", "animations", {"rig_task_id": state["rig"], "action_id": action})
    print("ORDER", name, str(answer)[:200])
    if "result" in answer:
        clips[name] = answer["result"]; STATE.write_text(json.dumps(state))
for _ in range(60):
    waiting = 0
    for name, task in clips.items():
        path = HERE / (name + ".glb")
        if path.exists(): continue
        answer = call("GET", "animations/" + task)
        if answer.get("status") == "SUCCEEDED":
            with urllib.request.urlopen(answer["result"]["animation_glb_url"], timeout=300) as r: path.write_bytes(r.read())
        elif answer.get("status") in ("FAILED", "CANCELED"):
            print("FAILED", name, str(answer)[:300])
        else: waiting += 1
    if not waiting: break
    time.sleep(10)
print("FILES", sorted(p.name for p in HERE.glob("*.glb")), "BALANCE", call("GET", "balance"))
