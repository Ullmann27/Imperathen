#!/usr/bin/env python3
"""Private asset factory: reference picture -> 3D model (-> rig -> clips) through
the Meshy API. State (task ids, files) stays in this private folder.
usage: factory.py <catalog.json> [--only id,id] [--max-wait SECONDS]"""
import base64, json, sys, time, urllib.request, urllib.error
from pathlib import Path
HERE = Path(__file__).resolve().parent
API = "https://api.meshy.ai/openapi/v1/"
STYLE = ("photorealistic, historically accurate Roman Republic around 60 BC in northern Italy, weathered real materials, "
         "single isolated subject centered, entire subject fully visible with margin, plain light grey seamless studio background, "
         "soft even diffuse lighting, no cast shadow, no text, no watermark")
COLLECT = "--collect" in sys.argv  # only fetch what is already paid for; start nothing new
STATE = HERE / "state.json"
state = json.loads(STATE.read_text()) if STATE.exists() else {}

def call(method, path, body=None):
    request = urllib.request.Request(API + path, method=method, headers={"Authorization": "Bearer dummy", "Content-Type": "application/json"},
                                     data=json.dumps(body).encode() if body is not None else None)
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=90) as answer:
                return json.loads(answer.read())
        except urllib.error.HTTPError as error:
            text = error.read().decode(errors="replace")[:400]
            if error.code in (429, 500, 502, 503, 504) and attempt < 3:
                time.sleep(4 * (attempt + 1)); continue
            return {"http_error": error.code, "message": text}
        except Exception as error:
            if attempt < 3:
                time.sleep(4 * (attempt + 1)); continue
            return {"http_error": -1, "message": str(error)}

def fetch(url, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(4):
        try:
            with urllib.request.urlopen(url, timeout=300) as answer:
                path.write_bytes(answer.read())
            return True
        except Exception:
            time.sleep(5)
    return False

def save():
    STATE.write_text(json.dumps(state, indent=1))

def step(item):
    """Advance one item by at most one request; returns True while it still has work."""
    key = item["id"]; entry = state.setdefault(key, {"stage": "new"}); out = HERE / "out" / key
    stage = entry["stage"]
    if stage in ("done", "failed") or stage.endswith("_ready"):
        return False
    if stage == "new":
        if COLLECT:
            return False
        if step.active >= step.cap:
            return True
        step.active += 1
        body = {"ai_model": item.get("image_model", "nano-banana"), "prompt": item["prompt"] + ". " + item.get("style", STYLE), "aspect_ratio": item.get("aspect", "1:1")}
        answer = call("POST", "text-to-image", body)
        if "result" not in answer:
            if answer.get("http_error") == 429:
                return True
            entry.update(stage="failed", error=answer); return False
        entry.update(stage="image", image_task=answer["result"]); return True
    if stage == "image":
        answer = call("GET", "text-to-image/" + entry["image_task"])
        status = answer.get("status")
        if status == "SUCCEEDED":
            url = answer["image_urls"][0]
            fetch(url, out / "reference.png")
            if COLLECT:
                entry["stage"] = "image_ready"; return False
            body = {"input_task_id": entry["image_task"], "should_texture": True, "target_formats": ["glb"]}
            if item.get("quality") == "hero":
                body.update(ai_model="latest", enable_pbr=True, should_remesh=True, target_polycount=item.get("faces", 100000), topology="triangle")
            else:
                body.update(model_type="smart-topology", ai_model=item.get("model", "meshy-t2"), texture_model="meshy-n1", target_polycount=item.get("faces", 6000))
            if item.get("pose"):
                body["pose_mode"] = item["pose"]
            answer = call("POST", "image-to-3d", body)
            if "result" not in answer:
                entry.update(stage="failed", error=answer); return False
            entry.update(stage="model", model_task=answer["result"]); return True
        if status in ("FAILED", "CANCELED") or "http_error" in answer:
            entry.update(stage="failed", error=answer); return False
        return True
    if stage == "model":
        answer = call("GET", "image-to-3d/" + entry["model_task"])
        status = answer.get("status")
        if status == "SUCCEEDED":
            fetch(answer["model_urls"]["glb"], out / "model.glb")
            if answer.get("thumbnail_url"):
                fetch(answer["thumbnail_url"], out / "thumb.png")
            if item.get("rig") and COLLECT:
                entry["stage"] = "model_ready"; return False
            if item.get("rig"):
                body = {"input_task_id": entry["model_task"], "animation_type": item["rig"]}
                if item.get("height"):
                    body["height_meters"] = item["height"]
                if item["rig"] == "biped" and item.get("fingers", True):
                    body["include_fingers"] = True
                answer = call("POST", "rigging", body)
                if "result" not in answer:
                    entry.update(stage="failed", error=answer); return False
                entry.update(stage="rig", rig_task=answer["result"]); return True
            entry["stage"] = "done"; return False
        if status in ("FAILED", "CANCELED") or "http_error" in answer:
            entry.update(stage="failed", error=answer); return False
        return True
    if stage == "rig":
        answer = call("GET", "rigging/" + entry["rig_task"])
        status = answer.get("status")
        if status == "SUCCEEDED":
            result = answer.get("result", {})
            entry["rig_result_keys"] = sorted(result.keys())
            if result.get("rigged_character_glb_url"):
                fetch(result["rigged_character_glb_url"], out / "rigged.glb")
            basic = result.get("basic_animations") or {}
            for name in ("walking_glb_url", "running_glb_url"):
                if basic.get(name):
                    fetch(basic[name], out / (name.replace("_glb_url", "") + ".glb"))
            entry["clips"] = {}
            if COLLECT and item.get("actions"):
                entry["stage"] = "rig_ready"; return False
            for name, action in (item.get("actions") or {}).items():
                answer = call("POST", "animations", {"rig_task_id": entry["rig_task"], "action_id": action})
                entry["clips"][name] = answer.get("result") or {"error": answer}
            entry["stage"] = "clips" if entry["clips"] else "done"
            return bool(entry["clips"])
        if status in ("FAILED", "CANCELED") or "http_error" in answer:
            entry.update(stage="failed", error=answer); return False
        return True
    if stage == "clips":
        waiting = False
        for name, task in list(entry["clips"].items()):
            if not isinstance(task, str) or (out / (name + ".glb")).exists():
                continue
            answer = call("GET", "animations/" + task)
            if answer.get("status") == "SUCCEEDED":
                fetch(answer["result"]["animation_glb_url"], out / (name + ".glb"))
            elif answer.get("status") in ("FAILED", "CANCELED") or "http_error" in answer:
                entry["clips"][name] = {"error": answer}
            else:
                waiting = True
        if not waiting:
            entry["stage"] = "done"
        return waiting
    return False

def main():
    catalog = json.loads(Path(sys.argv[1]).read_text())
    only = None; limit = 3000
    for index, arg in enumerate(sys.argv):
        if arg == "--only": only = set(sys.argv[index + 1].split(","))
        if arg == "--max-wait": limit = int(sys.argv[index + 1])
    items = [item for item in catalog if only is None or item["id"] in only]
    began = time.time()
    while time.time() - began < limit:
        step.active = sum(1 for item in items if state.get(item["id"], {}).get("stage") in ("image", "model", "rig", "clips"))
        step.cap = 22
        active = [step(item) for item in items]
        save()
        if not any(active):
            break
        time.sleep(12)
    for item in items:
        entry = state.get(item["id"], {})
        print(item["id"], entry.get("stage"), json.dumps(entry.get("error"))[:300] if entry.get("error") else "")
    print("BALANCE", call("GET", "balance"))

main()
