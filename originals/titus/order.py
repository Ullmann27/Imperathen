#!/usr/bin/env python3
"""Order the trainer figure from Meshy, one step per call; every task id is kept in state.json and never ordered twice."""
import json, os, sys, time, hashlib, urllib.request
from pathlib import Path
HERE = Path(__file__).resolve().parent; FILES = HERE / "files"; STATE = HERE / "state.json"
API = "https://api.meshy.ai/openapi/"
PROMPT = ("IMPERATHEN Titus, drill master of a village near Aquileia, 58 BCE. One full-body realistic man around forty-five, a discharged legionary veteran: "
          "lean hard athletic build, sinewy forearms, long narrow weathered face, deep-set grey eyes, straight thin nose, strong jaw, clean-shaven, close-cropped iron-grey hair, "
          "pale scar across the left eyebrow. Short sleeveless off-white wool tunic above the knee, close to the body, broad dark leather belt with small bronze plates, "
          "leather wrist straps, laced open military sandals. No cloak, no armour, no helmet, no weapon. Stern neutral expression. "
          "Balanced A-pose for rigging, empty separated hands with clear fingers, arms away from flanks, feet separate. Natural skin and woven fabric, no base.")
TEXTURE = "Realistic weathered human skin with pores, off-white woven wool tunic, dark worn leather belt with dull bronze plates, leather sandals. Natural colours, no painted or toy look."
ACTIONS = {"stand": 0, "talk": 313, "look": 338, "pick_up": 276}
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
if not order("preview", "v2/text-to-3d", {"mode": "preview", "prompt": PROMPT, "ai_model": "latest", "pose_mode": "a-pose", "should_remesh": True, "target_polycount": 100000, "topology": "triangle"}): sys.exit(1)
a = done("preview", "v2/text-to-3d")
if not a: sys.exit(0)
if a.get("thumbnail_url"): fetch(a["thumbnail_url"], "preview.png")
if state.get("hold_after_preview") and not state.get("preview_ok"): print("HOLD preview"); sys.exit(0)
if not order("refine", "v2/text-to-3d", {"mode": "refine", "preview_task_id": state["preview"], "enable_pbr": True, "texture_prompt": TEXTURE}): sys.exit(1)
a = done("refine", "v2/text-to-3d")
if not a: sys.exit(0)
fetch(a["model_urls"]["glb"], "original.glb")
if a.get("thumbnail_url"): fetch(a["thumbnail_url"], "refined.png")
if not order("rig", "v1/rigging", {"input_task_id": state["refine"], "height_meters": 1.76}): sys.exit(1)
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
