"""Capture the existing Evolution scenes on an already available X11 display.

No display server is started here. Successful output is captured_unreviewed;
it is neither a visual approval nor an Android-device or performance claim.
"""
from __future__ import annotations

import argparse
from fractions import Fraction
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from motion_quality_gate import digest, json_read, regular_file, source_commit, source_fingerprint

FAILURE = re.compile(r"SCRIPT ERROR:|Parse Error:|^ERROR:|^USER ERROR:", re.MULTILINE)
MANIFEST = "capture-manifest.json"
FAMILIES = ("civil_youth", "original_youth", "marcus")
JOB_IDS = ("i01", *("motion-" + family for family in FAMILIES), "opening")
STILLS = ("01-prolog", "02-morgenwahl", "03-familienhaus", "04-brunnen",
          "04b-gefuellter-krug", "05-tischgespraech", "06-auf-der-schwelle", "07-marcus")
CONTRACT_FILES = ("tools/cinematic/capture_evolution_snapshot.py",
                  "tools/android_test_snapshot_evidence.py", "tools/ci/cloud_workflow.py",
                  ".github/workflows/fold7-playable-snapshot.yml")


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def identity(root: Path) -> dict:
    return {"source_commit": source_commit(root), "source_fingerprint": source_fingerprint(root),
            "contract_sha256": {name: digest(root / name) for name in CONTRACT_FILES}}


def families(root: Path) -> dict:
    contract = json_read(root / "quality/motion_contract.json")
    result = {}
    for name in FAMILIES:
        found = [row for row in contract["families"] if row.get("id") == name]
        require(len(found) == 1 and found[0].get("status") == "active", "Missing active motion family: " + name)
        row = found[0]
        prefix = {"civil_youth": "hero_meshy_italia_civil_", "original_youth": "hero_meshy_italia_",
                  "marcus": "marcus_quality_"}[name]
        expected = ["assets/characters/" + prefix + str(level) + ".glb" for level in range(4)]
        require(row.get("resources") == expected, "Unexpected original family resources: " + name)
        require(all(regular_file(root, root / "prototype" / path) for path in expected),
                "Original motion resource missing: " + name)
        result[name] = row
    return result


def files(output: Path) -> dict:
    result = {}
    for path in sorted(output.rglob("*")):
        require(not path.is_symlink(), "Capture contains a symlink: " + str(path))
        if path.is_file() and path != output / MANIFEST:
            require(regular_file(output, path), "Capture file escapes its output directory")
            result[path.relative_to(output).as_posix()] = {"sha256": digest(path), "bytes": path.stat().st_size}
    return result


def artifact_path(output: Path, relative: str) -> Path:
    require(isinstance(relative, str) and bool(relative), "Capture artifact path must be relative")
    name = Path(relative)
    require(not name.is_absolute() and ".." not in name.parts and name.as_posix() == relative,
            "Capture artifact path must be canonical and relative")
    path = output / relative
    require(path.resolve().is_relative_to(output.resolve()) and regular_file(output, path),
            "Missing or escaping capture artifact: " + relative)
    return path


def read(output: Path, relative: str) -> dict:
    path = artifact_path(output, relative)
    value = json_read(path)
    require(isinstance(value, dict), "Invalid capture receipt: " + relative)
    return value


def image_size(output: Path, path: Path) -> tuple[int, int]:
    try:
        relative = path.relative_to(output).as_posix()
    except ValueError as error:
        raise ValueError("Viewport image escapes its capture directory") from error
    path = artifact_path(output, relative)
    from PIL import Image
    with Image.open(path) as image:
        image.load()
        size = image.size
    require(size[0] >= 32 and size[1] >= 32, "Viewport image is too small: " + str(path))
    return size


def sequence(output: Path, folder: str, pattern: str, count: int) -> tuple[int, int]:
    require(type(count) is int and count >= 2, "Capture has no usable frame sequence")
    directory = output / folder
    require(directory.is_dir() and not directory.is_symlink(), "Missing frame directory: " + folder)
    expected = [directory / (pattern % index) for index in range(count)]
    require(sorted(directory.iterdir()) == expected, "Missing, extra or non-contiguous frames: " + folder)
    sizes = {image_size(output, path) for path in expected}
    require(len(sizes) == 1, "Viewport size changes within a capture sequence")
    return sizes.pop()


def runtime(output: Path, job: str, marker: str) -> str:
    record = read(output, job + "/runtime-process.json")
    require(type(record.get("exit_code")) is int and record["exit_code"] == 0
            and record.get("timed_out") is False, "Native capture process failed: " + job)
    command = record.get("command", [])
    require(isinstance(command, list) and all(isinstance(part, str) for part in command)
            and "--headless" not in command and "--display-driver" in command
            and command[command.index("--display-driver") + 1] == "x11", "Capture was not an X11 runtime: " + job)
    log = output / job / "runtime.log"
    require(regular_file(output, log), "Native capture log is missing: " + job)
    body = log.read_text(encoding="utf-8")
    require("Godot Engine v4.7.2.stable." in body and marker in body and not FAILURE.search(body),
            "Native capture log is incomplete or contains errors: " + job)
    return body


def native_result(body: str, prefix: str, receipt: dict) -> None:
    rows = [line[len(prefix) + 1:] for line in body.splitlines() if line.startswith(prefix + " ")]
    require(len(rows) == 1 and json.loads(rows[0]) == receipt, "Capture stdout and native JSON differ")
    require(type(receipt.get("checks")) is int and receipt["checks"] > 0 and receipt.get("failures") == [],
            "Capture has missing or failed native checks")


def validate_i01(root: Path, output: Path) -> tuple[int, int, tuple[int, int]]:
    body = runtime(output, "i01", "I01_PLAYTHROUGH_PASS")
    receipt = read(output, "i01/i01-playthrough-result.json")
    native_result(body, "I01_PLAYTHROUGH_RESULT", receipt)
    require(receipt.get("requested_marcus") is True and receipt.get("final", {}).get("screen") == "opening"
            and receipt["final"].get("sequence_id") == "i03_vid_a", "The real playthrough did not reach Marcus")
    require(isinstance(receipt.get("events"), list) and receipt["events"].count("I-01.water.well") == 1,
            "Water was not booked exactly once")
    require(any(row.get("kind") == "interaction" and row.get("water") == "jug"
                for row in receipt.get("phases", [])), "No completed real well interaction was observed")
    observed = [row for row in receipt.get("observations", []) if row.get("label") == "marcus_reached"]
    require(len(observed) == 1, "Missing or ambiguous Marcus actor observation")
    for name in ("player", "julia", "silvanus", "marcus"):
        actor = observed[0].get("actors", {}).get(name, {})
        path = str(actor.get("model_path", ""))
        require(actor.get("present") is True and actor.get("visible") is True and path.startswith("res://assets/")
                and actor.get("body_scene_path") == path and actor.get("visible_meshes", 0) > 0
                and actor.get("visible_skinned_meshes", 0) > 0 and actor.get("bones", 0) > 0,
                "The actual actor is not visible and skinned: " + name)
        raw = root / "prototype" / path.removeprefix("res://")
        require(regular_file(root, raw) and digest(raw) == actor.get("raw_sha256"), "Stale actor source: " + name)
    water = receipt.get("water_capture", {})
    ticks = water.get("gameplay_ticks")
    require(water.get("enabled") is True and water.get("display") not in (None, "", "headless")
            and water.get("source_hz") == 60 and water.get("every_ticks") == 5 and water.get("fps") == 12
            and type(ticks) is int and ticks > 0 and water.get("frames") == math.ceil(ticks / 5)
            and water.get("pattern") == "water/frame-%05d.png"
            and math.isclose(float(water.get("seconds", -1)), ticks / 60, abs_tol=0.00001),
            "Water frames are not bound to the real 60-Hz interaction at 12 fps")
    for name in STILLS:
        image_size(output, output / "i01" / (name + ".png"))
    count = water["frames"]
    return count, 12, sequence(output, "i01/water", "frame-%05d.png", count)


def validate_motion(root: Path, output: Path, family: str, source: dict) -> tuple[int, int, tuple[int, int]]:
    job = "motion-" + family
    runtime(output, job, "MOTION_CAPTURE_RECORDED")
    receipt = read(output, job + "/rendered.json")
    plan = read(output, job + "/capture-plan.json")
    contract = families(root)[family]
    require(plan.get("family") == family and plan.get("id") == job and plan.get("kind") == "person"
            and plan.get("actor_paths") == contract["resources"] and plan.get("subjects") == contract["resources"]
            and plan.get("requested_scenarios") == contract["review_scope"] and plan.get("limit_seconds") == 0
            and plan.get("source_fingerprint") == source["source_fingerprint"], "Motion plan does not match the actual original family")
    require(receipt.get("family") == family and receipt.get("batch") == job
            and receipt.get("status") == "captured_unreviewed" and receipt.get("errors") == []
            and receipt.get("source_fingerprint") == source["source_fingerprint"]
            and receipt.get("subjects_requested") == contract["resources"]
            and receipt.get("requested_scenarios") == contract["review_scope"]
            and receipt.get("simulation_hz") == 60 and receipt.get("playback_fps") == 30
            and receipt.get("android_device_test") is False and receipt.get("measured_fps") is False
            and str(receipt.get("engine", "")).startswith("4.7.2.stable.")
            and receipt.get("renderer") == "gl_compatibility", "Invalid native motion receipt: " + family)
    resources = receipt.get("observed_resources")
    require(isinstance(resources, list) and all(isinstance(path, str) for path in resources)
            and set(contract["resources"]) <= set(resources), "Motion did not load every original LOD: " + family)
    require(plan.get("resource_sha256") == {path: digest(root / "prototype" / path) for path in contract["resources"]},
            "Motion plan resources changed: " + family)
    segments = receipt.get("rendered_segments", [])
    require(isinstance(segments, list) and segments, "Motion receipt has no actual segments")
    first = 0
    for segment in segments:
        require(segment.get("completed") is True and segment.get("first_frame") == first
                and type(segment.get("frame_count")) is int and segment["frame_count"] > 0,
                "Motion contains an omitted, truncated or overlapping segment")
        first += segment["frame_count"]
    actions = {segment.get("action") for segment in segments}
    require({"idle", "talk", "march", "run", "stop", "work", "hit", "lod", "death"} <= actions,
            "Motion omitted a required actual action")
    require((family == "marcus" and {"attack", "block"} <= actions)
            or (family != "marcus" and sum(segment.get("action") == "unarmed" for segment in segments) >= 12),
            "Motion omitted the original combat presentation")
    require(receipt.get("frame_count") == first, "Motion segments do not match its frame counter")
    for path in (output / job).glob("shot-*.png"):
        image_size(output, path)
    require(len(list((output / job).glob("shot-*.png"))) == len(segments), "Motion is missing a segment's viewport still")
    return first, 30, sequence(output, job + "/frames", "frame-%06d.jpg", first)


def validate_opening(output: Path) -> tuple[int, int, tuple[int, int]]:
    runtime(output, "opening", "OPENING_GRAPHICS_REVIEW []")
    receipt = read(output, "opening/runtime-review.json")
    handoff = receipt.get("handoff", {})
    require(receipt.get("errors") == [] and receipt.get("status") == "captured_unreviewed"
            and receipt.get("visual_quality_approved") is False and receipt.get("android_device_test") is False
            and receipt.get("hardware_fps_claim") is False and receipt.get("initial_sequence") == "i00_aquileia"
            and receipt.get("state_before_sha256") == receipt.get("state_after_sha256")
            and re.fullmatch(r"[0-9a-f]{64}", str(receipt.get("state_before_sha256", "")))
            and receipt.get("player_unchanged") is True and receipt.get("renderer") == "gl_compatibility"
            and handoff.get("from_sequence") == "i00_aquileia" and handoff.get("to_sequence") == "childhood_home"
            and handoff.get("screen") == "opening" and handoff.get("opening_camera_current") is True
            and handoff.get("gameplay_camera_current") is False, "Prolog capture lost its actual childhood-film handoff")
    captures = receipt.get("captures", [])
    require(isinstance(captures, list) and any(row.get("file") == "history-to-childhood-home.png" for row in captures),
            "The actual childhood handoff image is missing")
    for row in captures:
        name = row.get("file")
        require(isinstance(name, str) and Path(name).name == name and name.endswith(".png"),
                "Opening still must use its own relative PNG filename")
        require(list(image_size(output, artifact_path(output, "opening/" + name))) == row.get("pixels"), "Opening still dimensions differ from its receipt")
    motion = receipt.get("motion", {})
    require(motion.get("playback_fps") == 12 and motion.get("excerpt") is False
            and motion.get("captured_from_actual_renderer") is True and motion.get("real_time_benchmark") is False
            and motion.get("stage_clock") == "unpaused_explicit_film_time" and motion.get("historical_frames", 0) >= 2
            and motion.get("bone_change_frames", 0) > 0 and motion.get("wind_change_frames", 0) > 0,
            "Historical recording has no actual unpaused stage movement")
    durations = motion.get("beat_durations", [])
    require(isinstance(durations, list) and len(durations) >= 6
            and all(type(value) in (float, int) and math.isfinite(value) and value > 0 for value in durations)
            and motion.get("frames") == sum(math.ceil(value * 12) for value in durations), "Historical frames omit part of the authored timeline")
    count = motion["frames"]
    return count, 12, sequence(output, "opening/motion", "frame-%05d.png", count)


def probe_video(path: Path, count: int, fps: int, size: tuple[int, int]) -> None:
    executable = shutil.which("ffprobe")
    require(executable is not None, "ffprobe is required to decode the actual captured video")
    result = subprocess.run([executable, "-v", "error", "-protocol_whitelist", "file,pipe", "-f", "mov",
                             "-select_streams", "v:0", "-count_frames", "-show_entries",
                             "stream=width,height,nb_read_frames,avg_frame_rate", "-of", "json", str(path)],
                            capture_output=True, text=True, timeout=60, check=False)
    require(result.returncode == 0 and not result.stderr.strip(), "Captured MP4 does not decode without errors")
    streams = json.loads(result.stdout).get("streams", [])
    require(len(streams) == 1 and int(streams[0].get("nb_read_frames", 0)) == count
            and (streams[0].get("width"), streams[0].get("height")) == size
            and Fraction(streams[0].get("avg_frame_rate", "0/1")) == fps, "MP4 differs from its actual viewport frames")


def validate_capture(root: Path, output: Path) -> dict:
    """Called again before and after APK export; every retained byte is bound."""
    require(not output.is_symlink(), "Capture evidence cannot be a linked directory")
    receipt = read(output, MANIFEST)
    current = identity(root)
    require(receipt.get("status") == "captured_unreviewed" and receipt.get("capture_completed") is True
            and receipt.get("errors") == [] and receipt.get("source_before") == current
            and receipt.get("source_after") == current and receipt.get("source_unchanged") is True
            and receipt.get("display") not in (None, "", "headless") and receipt.get("visual_quality_approved") is False
            and receipt.get("android_device_test") is False and receipt.get("measured_fps") is False,
            "Capture is missing, failed, stale, headless or falsely approved")
    require(receipt.get("jobs") == list(JOB_IDS), "Required Evolution capture job is missing or duplicated")
    bound = files(output)
    require(bound and receipt.get("files") == bound, "Capture artifact hashes differ from the final receipt")
    outputs = {"i01": validate_i01(root, output)}
    outputs.update({"motion-" + family: validate_motion(root, output, family, current) for family in FAMILIES})
    outputs["opening"] = validate_opening(output)
    for job, (count, fps, size) in outputs.items():
        encoding = read(output, job + "/encoding-process.json")
        require(type(encoding.get("exit_code")) is int and encoding["exit_code"] == 0
                and encoding.get("timed_out") is False, "Video encoding failed: " + job)
        movie = output / job / "capture.mp4"
        require(regular_file(output, movie), "Missing encoded video: " + job)
        probe_video(movie, count, fps, size)
    return {"status": "captured_unreviewed", "manifest_sha256": digest(output / MANIFEST),
            "artifact_sha256": bound, "source": current, "visual_quality_approved": False}


def report_failed_process_log(log_path: Path) -> None:
    """Keep the failing renderer's last milestones in restricted CI stdout."""
    try:
        with log_path.open("rb") as log:
            log.seek(max(0, log_path.stat().st_size - 4096))
            tail = log.read(4096).decode("utf-8", errors="replace").rstrip()
    except OSError:
        return
    if tail:
        print(f"EVOLUTION_CAPTURE_PROCESS_TAIL {log_path.parent.name}/{log_path.name}\n{tail}",
              file=sys.stderr, flush=True)


def run_logged(root: Path, command: list[str], output: Path, name: str, environment: dict, timeout: int) -> str:
    record = {"command": command, "timed_out": False, "exit_code": None}
    log_path = output / (name + ".log")
    try:
        with log_path.open("w", encoding="utf-8") as log:
            result = subprocess.run(command, cwd=root, env=environment, stdout=log, stderr=subprocess.STDOUT,
                                    text=True, check=False, timeout=timeout)
        record["exit_code"] = result.returncode
    except subprocess.TimeoutExpired:
        record["timed_out"] = True
        report_failed_process_log(log_path)
        raise
    finally:
        (output / (name + "-process.json")).write_text(json.dumps(record, indent=2) + "\n")
    if record["exit_code"] != 0:
        report_failed_process_log(log_path)
    require(record["exit_code"] == 0, "Capture subprocess failed; see " + str(log_path))
    return log_path.read_text(encoding="utf-8")


def capture(root: Path, output: Path, engine: str, timeout: int) -> dict:
    display = os.environ.get("DISPLAY", "").strip()
    require(bool(display), "An existing DISPLAY is required; no display-server fallback is permitted")
    require(not output.exists() and not output.is_symlink(), "Capture requires a fresh output directory")
    require(all(not parent.is_symlink() for parent in output.parents), "Capture output cannot traverse a symlink")
    encoder = shutil.which("ffmpeg")
    require(encoder is not None and shutil.which("ffprobe") is not None, "ffmpeg and ffprobe are required")
    original_families = families(root)
    before = identity(root)
    output.mkdir(parents=True, exist_ok=False)
    receipt = {"schema_version": 1, "status": "capture_incomplete_or_stale", "capture_completed": False,
               "display": display, "source_before": before, "source_after": None, "source_unchanged": False,
               "jobs": [], "files": {}, "errors": [], "visual_quality_approved": False,
               "android_device_test": False, "measured_fps": False}
    try:
        for job in JOB_IDS:
            destination = output / job
            destination.mkdir(exist_ok=False)
            with tempfile.TemporaryDirectory(prefix="imperathen-evolution-" + job + "-") as temporary:
                environment = os.environ.copy()
                environment.update(IMPERATHEN_ISOLATED_TEST="1", GODOT_SILENCE_ROOT_WARNING="1")
                for key in ("DATA", "CONFIG", "CACHE"):
                    location = Path(temporary) / key.lower()
                    location.mkdir()
                    environment["XDG_" + key + "_HOME"] = str(location)
                base = [engine, "--display-driver", "x11", "--rendering-method", "gl_compatibility",
                        "--audio-driver", "Dummy", "--path", str(root / "prototype"), "--resolution", "1280x720"]
                if job == "i01":
                    command = base + ["--fixed-fps", "60", "--script", "res://tests/i01_playthrough_test.gd",
                                      "--", "--bis-marcus", "--capture-dir=" + str(destination)]
                elif job == "opening":
                    command = base + ["--fixed-fps", "30", "--script", "res://tests/opening_graphics_review.gd",
                                      "--", str(destination), "--motion", "--motion-fps", "12", "--motion-profile", "balanced"]
                else:
                    family = job.removeprefix("motion-")
                    row = original_families[family]
                    plan = {"id": job, "family": family, "kind": "person", "actor_paths": row["resources"],
                            "subjects": row["resources"], "requested_scenarios": row["review_scope"],
                            "source_fingerprint": before["source_fingerprint"], "output": str(destination),
                            "limit_seconds": 0, "resolution": [1280, 720],
                            "resource_sha256": {path: digest(root / "prototype" / path) for path in row["resources"]}}
                    plan_path = destination / "capture-plan.json"
                    plan_path.write_text(json.dumps(plan, indent=2) + "\n")
                    command = base + ["--fixed-fps", "30", "--script", "res://tests/motion_quality_review.gd", "--", str(plan_path)]
                print("EVOLUTION_CAPTURE_BEGIN " + job, flush=True)
                run_logged(root, command, destination, "runtime", environment, timeout)
                if job == "i01":
                    count, fps, size = validate_i01(root, output)
                    frames = destination / "water/frame-%05d.png"
                elif job == "opening":
                    count, fps, size = validate_opening(output)
                    frames = destination / "motion/frame-%05d.png"
                else:
                    count, fps, size = validate_motion(root, output, family, before)
                    frames = destination / "frames/frame-%06d.jpg"
                movie = destination / "capture.mp4"
                run_logged(root, [encoder, "-hide_banner", "-loglevel", "error", "-nostdin", "-n",
                                  "-framerate", str(fps), "-i", str(frames), "-frames:v", str(count),
                                  "-c:v", "libx264", "-threads", "2", "-pix_fmt", "yuv420p", "-crf", "20",
                                  "-movflags", "+faststart", str(movie)], destination, "encoding", environment, timeout)
                probe_video(movie, count, fps, size)
                receipt["jobs"].append(job)
        receipt["source_after"] = identity(root)
        receipt["source_unchanged"] = receipt["source_after"] == before
        require(receipt["source_unchanged"], "Source changed during capture")
        receipt.update(status="captured_unreviewed", capture_completed=True)
    except (OSError, ValueError, TypeError, KeyError, subprocess.SubprocessError) as error:
        receipt["errors"].append(str(error))
    finally:
        receipt["files"] = files(output)
        (output / MANIFEST).write_text(json.dumps(receipt, indent=2) + "\n")
    require(receipt["capture_completed"] and not receipt["errors"], "Evolution capture failed: " + "; ".join(receipt["errors"]))
    return validate_capture(root, output)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--timeout", type=int, default=1200)
    args = parser.parse_args()
    engine = shutil.which(args.godot)
    if engine is None or args.timeout <= 0:
        parser.error("An installed Godot executable and positive timeout are required")
    try:
        result = capture(ROOT, args.output.absolute(), engine, args.timeout)
    except (OSError, ValueError, TypeError, KeyError, subprocess.SubprocessError) as error:
        print("EVOLUTION_CAPTURE_FAILED " + str(error), file=sys.stderr)
        return 1
    print(json.dumps({"status": result["status"], "output": str(args.output), "visual_quality_approved": False}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
