import base64, json, sys, time, urllib.request
from pathlib import Path
HERE = Path(__file__).resolve().parent
API = "https://api.meshy.ai/openapi/v1/"
STATE = HERE / "state.json"
state = json.loads(STATE.read_text()) if STATE.exists() else {}
def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, headers={"Authorization": "Bearer dummy", "Content-Type": "application/json"},
                                 data=json.dumps(body).encode() if body is not None else None)
    try:
        with urllib.request.urlopen(req, timeout=180) as r: return json.loads(r.read())
    except urllib.error.HTTPError as e:
        return {"http_error": e.code, "message": e.read().decode(errors="replace")[:400]}
    except Exception as e:
        return {"http_error": -1, "message": str(e)}
def get(url, path):
    with urllib.request.urlopen(url, timeout=300) as r: path.write_bytes(r.read())
if "rig" not in state:
    data = "data:model/gltf-binary;base64," + base64.b64encode((HERE / "hero_rest.glb").read_bytes()).decode()
    answer = call("POST", "rigging", {"model_url": data, "height_meters": 1.5})
    print("RIG ORDER", str(answer)[:300])
    if "result" not in answer: sys.exit(1)
    state["rig"] = answer["result"]; STATE.write_text(json.dumps(state))
for _ in range(60):
    answer = call("GET", "rigging/" + state["rig"])
    if answer.get("status") in ("SUCCEEDED", "FAILED", "CANCELED") or "http_error" in answer: break
    time.sleep(10)
print("RIG", answer.get("status"), str(answer.get("task_error") or answer.get("message") or "")[:300])
if answer.get("status") == "SUCCEEDED":
    result = answer["result"]; print("KEYS", sorted(result.keys()))
    if not (HERE / "rigged.glb").exists(): get(result["rigged_character_glb_url"], HERE / "rigged.glb")
print("BALANCE", call("GET", "balance"))
