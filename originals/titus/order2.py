#!/usr/bin/env python3
"""Trainer, second rig with finger joints; every task id is kept in state2.json and never ordered twice."""
import json, sys, hashlib, urllib.request
from pathlib import Path
HERE = Path(__file__).resolve().parent; FILES = HERE / "files2"; STATE = HERE / "state2.json"
API = "https://api.meshy.ai/openapi/"
FIRST = json.loads((HERE / "state.json").read_text())
ACTIONS = json.loads((HERE / "actions2.json").read_text())
state = json.loads(STATE.read_text()) if STATE.exists() else {}
def save(): STATE.write_text(json.dumps(state, indent=1))
def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, headers={"Authorization": "Bearer dummy", "Content-Type": "application/json"},
                                 data=json.dumps(body).encode() if body is not None else None)
    try:
        with urllib.request.urlopen(req, timeout=90) as r: return json.loads(r.read())
    except urllib.error.HTTPError as e: return {"http_error": e.code, "message": e.read().decode(errors="replace")[:300]}
    except Exception as e: return {"http_error": -1, "message": str(e)}
def fetch(url, name):
    out = FILES / name
    if out.exists(): return
    data = urllib.request.urlopen(url, timeout=600).read(); out.write_bytes(data)
    state.setdefault("files", {})[name] = {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}; save(); print("saved", name, len(data))
def order(key, path, body):
    if key in state: return True
    answer = call("POST", path, body); task = answer.get("result") if isinstance(answer, dict) else None
    if not task: print("ORDER FAILED", key, answer); return False
    state[key] = task; save(); print("ordered", key, task); return True
def done(key, path):
    answer = call("GET", path + "/" + state[key]); status = answer.get("status")
    if status in ("FAILED", "CANCELED", "EXPIRED"): print("TASK", key, status, answer.get("task_error")); sys.exit(2)
    if status != "SUCCEEDED": print("wait", key, status, answer.get("progress")); return None
    return answer
if not order("rig", "v1/rigging", {"input_task_id": FIRST["refine"], "height_meters": 1.76, "include_fingers": True}): sys.exit(1)
a = done("rig", "v1/rigging")
if not a: sys.exit(0)
r = a["result"]; fetch(r["rigged_character_glb_url"], "rigged.glb"); b = r.get("basic_animations") or {}
fetch(b["walking_glb_url"], "walking.glb"); fetch(b["running_glb_url"], "running.glb")
ready = True
for name, action in ACTIONS.items():
    if not order("anim_" + name, "v1/animations", {"rig_task_id": state["rig"], "action_id": action}): sys.exit(1)
for name in ACTIONS:
    a = done("anim_" + name, "v1/animations")
    if a: fetch(a["result"]["animation_glb_url"], name + ".glb")
    else: ready = False
print("balance", call("GET", "v1/balance"))
if ready: state["complete"] = True; save(); print("TRAINER_COMPLETE")
