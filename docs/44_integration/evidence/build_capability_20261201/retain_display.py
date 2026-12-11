"""Probe one normal authenticated X display and retain it on success."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parent
ENGINE = "/usr/local/bin/godot"
environment = {key: os.environ[key] for key in ("DISPLAY", "XAUTHORITY")}
environment["engine"] = ENGINE
(ROOT / "display-environment.json").write_text(json.dumps(environment, indent=2) + "\n")
command = [ENGINE, "--display-driver", "x11", "--rendering-method", "gl_compatibility",
           "--audio-driver", "Dummy", "--path", str(ROOT), "--fixed-fps", "30",
           "--script", "res://probe.gd"]
with (ROOT / "godot.log").open("w") as log:
    result = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=90)
if result.returncode:
    print("FRAMEBUFFER_PROBE_FAILED", result.returncode, flush=True)
    raise SystemExit(result.returncode)
from PIL import Image, ImageStat
with Image.open(ROOT / "framebuffer.png") as picture:
    picture.load()
    variance = ImageStat.Stat(picture.convert("RGB")).var
    if picture.size != (640, 360) or max(variance) < 100:
        raise RuntimeError("The real rendered framebuffer did not contain the expected nonuniform image")
data = (ROOT / "framebuffer.png").read_bytes()
receipt = {"status": "verified_real_framebuffer", "image_bytes": len(data),
           "image_sha256": hashlib.sha256(data).hexdigest(), "rgb_variance": variance,
           "command": command, "display_environment": environment,
           "server_retention_seconds": 3600,
           "stop_file": str(ROOT / "stop-display"), "product_gate_passed": False}
(ROOT / "capability-status.json").write_text(json.dumps(receipt, indent=2) + "\n")
print("FRAMEBUFFER_DISPLAY_READY " + json.dumps(receipt), flush=True)
deadline = time.monotonic() + 3600
while time.monotonic() < deadline and not (ROOT / "stop-display").exists():
    time.sleep(10)
print("FRAMEBUFFER_DISPLAY_STOPPED", flush=True)
