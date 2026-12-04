#!/usr/bin/env python3
"""Order library clips from Meshy's animation service for rigs that already exist there.
usage: clips.py order|collect   (state: clips_state.json, files: ../clips2/<person>/<clip>.glb)"""
import json, re, sys, time, urllib.request, glob, os
from pathlib import Path
HERE = Path(__file__).resolve().parent; S = HERE.parent
API = "https://api.meshy.ai/openapi/v1/"
ACTIONS = {"idle2": 244, "talk2": 308, "talk3": 309, "listen": 47, "agree": 25, "wave": 290,
           "pick_up": 276, "sit_down": 57, "sit_idle": 33, "stand_up": 53}
STATE = HERE / "clips_state.json"
state = json.loads(STATE.read_text()) if STATE.exists() else {}
def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, headers={"Authorization": "Bearer dummy", "Content-Type": "application/json"},
                                 data=json.dumps(body).encode() if body is not None else None)
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=90) as r: return json.loads(r.read())
        except urllib.error.HTTPError as e:
            text = e.read().decode(errors="replace")[:300]
            if e.code in (429, 500, 502, 503, 504) and attempt < 3: time.sleep(5 * (attempt + 1)); continue
            return {"http_error": e.code, "message": text}
        except Exception as e:
            if attempt < 3: time.sleep(5); continue
            return {"http_error": -1, "message": str(e)}
def rigs():
    cast2 = json.load(open(S / "hero2/cast2_tasks.json")); sev = json.load(open(S / "hero2/severus_tasks2.json")); mar = json.load(open(S / "marcus2/i23d.json"))
    def pick(o):
        return o[1]["result"] if isinstance(o, list) else o
    parents = json.load(open(HERE / "parents_rigs.json"))
    return {**parents, "aurelia": pick(cast2["aurelia"]["rig"]), "decimus": pick(cast2["decimus"]["rig"]), "cassia": pick(cast2["cassia_rig"]),
            "severus": sev["rig"], "marcus": mar["rig"]}
if sys.argv[1] == "order":
    for person, rig in rigs().items():
        for name, action in ACTIONS.items():
            entry = state.setdefault(person, {})
            if name in entry or (person in ("julia", "silvanus") and name in ("sit_down", "stand_up")): continue
            answer = call("POST", "animations", {"rig_task_id": rig, "action_id": action})
            entry[name] = answer.get("result") or {"error": answer}
            STATE.write_text(json.dumps(state, indent=1))
            print(person, name, "ok" if isinstance(entry[name], str) else entry[name])
else:
    for round_ in range(80):
        waiting = 0
        for person, clips in state.items():
            for name, task in clips.items():
                path = S / "clips2" / person / (name + ".glb")
                if not isinstance(task, str) or path.exists(): continue
                answer = call("GET", "animations/" + task)
                if answer.get("status") == "SUCCEEDED":
                    path.parent.mkdir(parents=True, exist_ok=True)
                    with urllib.request.urlopen(answer["result"]["animation_glb_url"], timeout=300) as r: path.write_bytes(r.read())
                elif answer.get("status") in ("FAILED", "CANCELED") or "http_error" in answer:
                    clips[name] = {"error": answer}; print("FAILED", person, name, str(answer)[:200])
                else: waiting += 1
        STATE.write_text(json.dumps(state, indent=1))
        if not waiting: break
        time.sleep(15)
    print("files", len(glob.glob(str(S / "clips2/*/*.glb"))), "waiting", waiting)
print("BALANCE", call("GET", "balance"))
