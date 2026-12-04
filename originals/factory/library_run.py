#!/usr/bin/env python3
"""Order Meshy's animation library once on one donor rig and keep the files.
usage: library_run.py <donor> [--limit N]   state: library_state.json   files: ../motionlib/raw/<action_id>.glb"""
import json, sys, time, urllib.request, urllib.error
from pathlib import Path
HERE = Path(__file__).resolve().parent; S = HERE.parent
API = "https://api.meshy.ai/openapi/v1/"
RAW = S / "motionlib" / "raw"; RAW.mkdir(parents=True, exist_ok=True)
STATE = HERE / "library_state.json"
state = json.loads(STATE.read_text()) if STATE.exists() else {}
keep = json.loads((HERE / "library_keep.json").read_text())
donor = sys.argv[1]
limit = int(sys.argv[sys.argv.index("--limit") + 1]) if "--limit" in sys.argv else len(keep)
rigs = {**json.load(open(HERE / "parents_rigs.json")), "severus": json.load(open(S / "hero2/severus_tasks2.json"))["rig"],
        "marcus": json.load(open(S / "marcus2/i23d.json"))["rig"]}
cast2 = json.load(open(S / "hero2/cast2_tasks.json"))
for who, key in (("aurelia", "aurelia"), ("decimus", "decimus")):
    rigs[who] = cast2[key]["rig"][1]["result"]
rigs["cassia"] = cast2["cassia_rig"][1]["result"]
rig = rigs[donor]
def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, headers={"Authorization": "Bearer dummy", "Content-Type": "application/json"},
                                 data=json.dumps(body).encode() if body is not None else None)
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=90) as r: return json.loads(r.read())
        except urllib.error.HTTPError as e:
            text = e.read().decode(errors="replace")[:300]
            if e.code in (429, 500, 502, 503, 504) and attempt < 4: time.sleep(6 * (attempt + 1)); continue
            return {"http_error": e.code, "message": text}
        except Exception as e:
            if attempt < 4: time.sleep(6); continue
            return {"http_error": -1, "message": str(e)}
def save(): STATE.write_text(json.dumps(state))
todo = [a for a in keep[:limit]]
began = time.time()
while True:
    flying = [k for k, v in state.items() if v.get("stage") == "run"]
    # start
    for action in todo:
        key = str(action["action_id"])
        if key in state: continue
        if len(flying) >= 24: break
        answer = call("POST", "animations", {"rig_task_id": rig, "action_id": action["action_id"]})
        if "result" in answer:
            state[key] = {"stage": "run", "task": answer["result"], "donor": donor}; flying.append(key)
        elif answer.get("http_error") in (402, 403):
            print("STOP no credits or forbidden", answer); save(); sys.exit(1)
        else:
            state[key] = {"stage": "failed", "error": answer}
    # poll
    for key in list(flying):
        entry = state[key]
        answer = call("GET", "animations/" + entry["task"])
        if answer.get("status") == "SUCCEEDED":
            try:
                with urllib.request.urlopen(answer["result"]["animation_glb_url"], timeout=300) as r: (RAW / (key + ".glb")).write_bytes(r.read())
                entry["stage"] = "done"
            except Exception as e:
                entry["download_error"] = str(e)[:100]
        elif answer.get("status") in ("FAILED", "CANCELED") or "http_error" in answer:
            entry.update(stage="failed", error=answer)
    save()
    done = sum(1 for v in state.values() if v.get("stage") == "done"); failed = sum(1 for v in state.values() if v.get("stage") == "failed")
    if done + failed >= len(todo) or time.time() - began > 6600: break
    time.sleep(4)
print("LIBRARY done", done, "failed", failed, "of", len(todo), "BALANCE", call("GET", "balance"))
