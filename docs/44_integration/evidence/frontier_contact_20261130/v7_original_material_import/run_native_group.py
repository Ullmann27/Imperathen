#!/usr/bin/env python3
"""Run one real native group; preserve original reports and reject script errors."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import selectors
import time
import subprocess
import sys

parser = argparse.ArgumentParser()
parser.add_argument("label")
parser.add_argument("script")
parser.add_argument("pass_marker")
parser.add_argument("extra", nargs="*")
args = parser.parse_args()
if not re.fullmatch(r"[a-z0-9_]+", args.label):
    raise SystemExit("unsafe evidence label")
work = Path("/tmp/imperathen-frontier-work")
fixture = work / "fixture"
report = work / (args.label + ".json")
log_path = work / (args.label + ".log")
if report.exists() or log_path.exists():
    raise SystemExit("refuse to overwrite an existing native receipt")

def snapshot():
    result = {}
    for path in sorted(fixture.rglob("*")):
        if not path.is_file() or ".godot" in path.parts:
            continue
        if path.name != "project.godot" and path.suffix not in {".gd", ".tscn", ".tres", ".json", ".glb", ".import", ".gdshader", ".png"}:
            continue
        result[str(path.relative_to(fixture))] = hashlib.sha256(path.read_bytes()).hexdigest()
    return result

before = snapshot()
command = ["godot", "--headless", "--path", str(fixture), "--fixed-fps", "60",
           "--script", "res://tests/" + args.script, "--",
           "--receipt=" + str(report), *args.extra]
environment = {**os.environ, "IMPERATHEN_ISOLATED_TEST": "1"}
(work / (args.label + ".execution.start.json")).write_text(json.dumps({
    "command": command, "source_hashes_before": before,
    "runner_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
}, indent=2) + "\n")
stop_reason = ""
with log_path.open("wb") as log:
    native = subprocess.Popen(command, env=environment, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT)
    selector = selectors.DefaultSelector()
    selector.register(native.stdout, selectors.EVENT_READ)
    deadline = time.monotonic() + 600.0
    pending = b""
    while True:
        if time.monotonic() > deadline and native.poll() is None:
            native.kill()
            stop_reason = stop_reason or "native timeout"
        events = selector.select(0.5)
        if not events:
            if native.poll() is not None:
                log.write(native.stdout.read())
                break
            continue
        block = os.read(native.stdout.fileno(), 65536)
        if not block:
            break
        log.write(block)
        log.flush()
        pending += block
        lines = pending.split(b"\n")
        pending = lines.pop()
        if not stop_reason and any(b"SCRIPT ERROR:" in line or line.startswith(b"ERROR:") or b"Parse Error:" in line for line in lines):
            stop_reason = "stopped immediately after native engine/script error"
            native.terminate()
            deadline = time.monotonic() + 5.0
    native.wait(timeout=10)
    selector.close()
text = log_path.read_text(errors="replace")
errors = [line for line in text.splitlines()
          if "SCRIPT ERROR:" in line or line.startswith("ERROR:") or "Parse Error:" in line]
after = snapshot()
matches = re.findall(r"([A-Z0-9_]+)_RESULT checks=(\d+) failures=(\d+)", text)
counter = next((item for item in reversed(matches)
                if item[0] == args.pass_marker.removesuffix("_PASS")), None)
checks = int(counter[1]) if counter else 0
failed_count = int(counter[2]) if counter else None
marker_present = args.pass_marker in text.splitlines()
clean = native.returncode == 0 and not errors and marker_present and before == after
if failed_count not in [None, 0]:
    clean = False
failure_lines = [line for line in text.splitlines() if "_FAIL " in line]
if not report.exists():
    external = {
        "scope": "External execution receipt for an unchanged native test that emits its assertions to stdout",
        "checks": checks, "failures": failure_lines,
        "passed": clean and failed_count == 0,
        "sources": before, "cases": [],
        "native_counter_line": counter, "original_native_exit_code": native.returncode,
        "pass_marker": args.pass_marker, "marker_present": marker_present,
        "native_error_count": len(errors), "native_error_lines": errors,
        "source_bytes_unchanged": before == after,
    }
    report.write_text(json.dumps(external, indent=2) + "\n")
execution = {
    "scope": "Strict external execution envelope; native reports and raw log are unchanged",
    "command": command, "native_exit_code": native.returncode, "stop_reason": stop_reason,
    "checks_from_original_stdout": checks, "failed_assertions_from_original_stdout": failed_count,
    "pass_marker": args.pass_marker, "marker_present": marker_present,
    "native_error_count": len(errors), "native_error_lines": errors,
    "source_hashes_before": before, "source_hashes_after": after,
    "source_bytes_unchanged": before == after,
    "report_sha256": hashlib.sha256(report.read_bytes()).hexdigest(),
    "raw_log_sha256": hashlib.sha256(log_path.read_bytes()).hexdigest(),
    "execution_status": "passed_native_execution" if clean else "failed_native_execution",
}
(work / (args.label + ".execution.json")).write_text(json.dumps(execution, indent=2) + "\n")
print(json.dumps({key: execution[key] for key in [
    "native_exit_code", "checks_from_original_stdout", "failed_assertions_from_original_stdout",
    "native_error_count", "source_bytes_unchanged", "execution_status"]}))
sys.exit(0 if clean else 1)
