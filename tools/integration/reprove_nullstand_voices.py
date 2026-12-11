#!/usr/bin/env python3
"""Revalidate immutable recovered voices using the current exact Godot sources."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile


PROJECT = '''config_version=5
[application]
config/name="IMPERATHEN isolated original voice contracts"
[rendering]
renderer/rendering_method="gl_compatibility"
[audio]
default_bus_layout=""
'''
ENGINE_ERRORS = re.compile(r"SCRIPT ERROR:|Parse Error:|^ERROR:", re.MULTILINE)
LIPSYNC_COUNTS = re.compile(r"^DIALOGUE_LIPSYNC_RESULT checks=([1-9][0-9]*) failures=0$", re.MULTILINE)
CANONICAL_LINES = '''import json, sys
sys.path.insert(0, sys.argv[1])
from produce_dialogue_candidates import canonical_lines
print(json.dumps(list(canonical_lines("band1")), ensure_ascii=False))
'''


def sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def save(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2, allow_nan=False) + "\n", encoding="utf-8")


def run(command: list[str], cwd: Path, log: Path, env: dict[str, str], marker: str = "", *,
        engine: bool = False) -> str:
    with log.open("xb") as stream:
        try:
            code = subprocess.run(command, cwd=cwd, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                  timeout=180, check=False).returncode
        except subprocess.TimeoutExpired as exc:
            raise ValueError(f"Fresh voice check timed out: {log.name}") from exc
    output = log.read_text(encoding="utf-8")
    if code or (marker and marker not in output) or (engine and ENGINE_ERRORS.search(output)):
        # The exit code tells a crash (negative: killed by that signal) from a
        # reported failure; the CI log of a silent abort otherwise shows neither.
        raise ValueError(f"Fresh voice check failed: {log.name} (exit code {code}); see {log}")
    return output


def withdraw_committed(audio: Path, targets: dict[str, tuple[str, str]], historical_receipt: dict) -> dict:
    """Take target lines that are already committed out of the probe copy.

    Since fc82aafcd the four recordings are part of the project. The fresh proof
    must still stage every one of them from the pinned candidates, so each
    committed recording is first bound byte for byte to its immutable original
    and only then removed from the disposable probe. A changed recording, cast
    or wording fails here instead of being skipped as already present."""
    upstream = {row["line_id"]: row for row in historical_receipt["lines"]}
    manifest_path = audio / "manifest.json"
    manifest = load(manifest_path)
    kept = []
    withdrawn = {}
    for row in manifest["lines"]:
        line_id = row.get("line_id")
        if line_id not in targets:
            kept.append(row)
            continue
        if line_id in withdrawn:
            raise ValueError("Duplicate committed voice identity: " + line_id)
        if (row.get("speaker_id"), row.get("text_key")) != targets[line_id]:
            raise ValueError("Committed voice words or cast changed: " + line_id)
        expected = upstream[line_id]["sha256"]
        recording = audio / str(row.get("file", ""))
        if (recording.parent != audio / "lines" or recording.suffix != ".ogg" or recording.is_symlink()
                or not recording.is_file() or row.get("sha256") != expected or sha(recording) != expected):
            raise ValueError("Committed voice differs from its immutable original: " + line_id)
        removed = [recording, recording.with_name(recording.name + ".import")]
        if row.get("visemes"):
            visemes = audio / str(row["visemes"])
            if visemes.parent != audio / "visemes" or visemes.is_symlink():
                raise ValueError("Unsafe committed viseme path: " + line_id)
            removed.append(visemes)
        for path in removed:
            if path.is_file():
                path.unlink()
        withdrawn[line_id] = {"file": row["file"], "sha256": expected}
    if withdrawn:
        manifest["lines"] = kept
        save(manifest_path, manifest)
    return withdrawn


def verify(root: Path, candidates: Path, godot: str, evidence: Path,
           current_hashes: dict[str, str], historical_hashes: dict[str, str],
           targets: dict[str, tuple[str, str]], historical_receipt: dict) -> dict:
    """Use current checked-out code and the previously verified, untouched Ogg bytes."""
    evidence.mkdir(parents=True, exist_ok=False)
    audio_tools = root / "tools/audio"
    # This is the build's already verified engine, not a second installer or a hidden fallback.
    env = {**os.environ, "GODOT_SILENCE_ROOT_WARNING": "1", "IMPERATHEN_ISOLATED_TEST": "1",
           "PYTHONDONTWRITEBYTECODE": "1"}
    source = run(["git", "rev-parse", "HEAD"], root, evidence / "source-commit.txt", env).strip()
    if not re.fullmatch(r"[0-9a-f]{40}", source):
        raise ValueError("Cannot bind fresh voice proof to the checked-out commit")
    version = run([godot, "--version"], root, evidence / "godot-version.txt", env).strip()
    if not re.fullmatch(r"4\.7\.2\.stable\.official\.[0-9a-f]+", version):
        raise ValueError("Fresh voice proof requires the production Godot 4.7.2 engine")
    save(evidence / "production-script-hashes.json", current_hashes)
    names = ("line_id", "speaker_id", "text", "text_key")
    with tempfile.TemporaryDirectory(prefix="voice-runtime-", dir=candidates.parent) as temp:
        probe = Path(temp)
        for relative, expected in current_hashes.items():
            destination = probe / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(root / "prototype" / relative, destination)
            if sha(destination) != expected:
                raise ValueError("Production audio script changed while copying: " + relative)
        asset_hashes = {}
        for relative in ("assets/audio/voice", "assets/story"):
            source_dir = root / "prototype" / relative
            for path in sorted(source_dir.rglob("*")):
                if path.is_symlink():
                    raise ValueError("Symlink is not a voice proof input: " + str(path))
                if path.is_file():
                    key = path.relative_to(root / "prototype").as_posix()
                    destination = probe / key
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(path, destination)
                    asset_hashes[key] = sha(destination)
        save(evidence / "input-asset-hashes.json", asset_hashes)
        (probe / "project.godot").write_text(PROJECT, encoding="utf-8")
        godot_base = [godot, "--headless", "--path", str(probe)]
        audio = probe / "assets/audio/voice"
        save(evidence / "withdrawn-committed.json",
             {"lines": withdraw_committed(audio, targets, historical_receipt)})
        run(godot_base + ["--import", "--quit"], root, evidence / "import-before.log", env, engine=True)
        run(godot_base + ["--script", "res://tests/tools/export_dialogue_lines.gd", "--",
                         str(evidence / "authored-all.json")], root, evidence / "export.log", env,
            "EXPORT_DIALOGUE_LINES", engine=True)
        canonical = json.loads(run([sys.executable, "-B", "-c", CANONICAL_LINES, str(audio_tools)], root,
                                   evidence / "canonical-lines.json", env))
        canonical = {row["line_id"]: row for row in canonical if row["line_id"] in targets}
        runtime = [row for row in load(evidence / "authored-all.json")["lines"] if row["line_id"] in targets]
        if (len(runtime) != len(targets) or {row["line_id"] for row in runtime} != set(targets)
                or set(canonical) != set(targets)):
            raise ValueError("Fresh voice proof did not find the full immutable recording set in current dialogue")
        for row in runtime:
            line_id = row["line_id"]
            if ((row["speaker_id"], row["text_key"]) != targets[line_id]
                    or any(row[key] != canonical[line_id][key] for key in names)):
                raise ValueError("Current runtime voice words or cast changed: " + line_id)
        save(evidence / "authored-four.json", {"lines": runtime})
        staged = evidence / "staged.json"
        authored = evidence / "authored-four.json"

        def audio_run(tool: str, args: list[str], marker: str = "") -> None:
            run([sys.executable, "-B", str(audio_tools / f"{tool}.py"), *args], root,
                evidence / f"{tool}.log", env, marker)

        audio_run("stage_verified_dialogue", ["--authored", str(authored), "--candidates", str(candidates),
                  "--audio", str(audio), "--report", str(staged), "--missing", str(evidence / "missing.json")],
                  "GERMAN_DIALOGUE_STAGED")
        staging = load(staged)
        if (staging.get("staged") != len(targets) or staging.get("remaining_unrecorded") != 0
                or {row["line_id"] for row in staging["rows"]} != set(targets)):
            raise ValueError("Current voice staging is incomplete")
        run(godot_base + ["--import", "--quit"], root, evidence / "import-after.log", env, engine=True)
        test = godot_base + ["--fixed-fps", "60", "--script", "res://tests/dialogue_lipsync_test.gd", "--"]
        measured = evidence / "imported-onsets.json"
        run(test + [f"--measure-staged-onsets={staged}", f"--onset-output={measured}"], root,
            evidence / "imported-onsets.log", env, "IMPORTED_VOICE_ONSETS_PASS", engine=True)
        derivation = evidence / "onset-derivation.json"
        audio_run("reanchor_imported_voice_onsets", ["--audio", str(audio), "--staged", str(staged),
                  "--measured", str(measured), "--report", str(derivation)], "IMPORTED_VOICE_REANCHOR_PASS")
        coverage = evidence / "coverage-four.json"
        audio_run("audit_german_dialogue", [str(authored), "--audio", str(audio), "--report", str(coverage), "--strict"])
        audit = load(coverage)
        if audit.get("accepted") != len(targets) or audit.get("missing_or_invalid") != 0:
            raise ValueError("Current voice coverage is incomplete")
        lipsync = run(test + [f"--authored={authored}"], root, evidence / "lipsync.log", env,
                      "DIALOGUE_LIPSYNC_PASS", engine=True)
        count = LIPSYNC_COUNTS.search(lipsync)
        if count is None:
            raise ValueError("Current Godot lip-sync proof did not report completed checks")
        catalogue = {row["line_id"]: row for row in load(audio / "manifest.json")["lines"]}
        upstream = {row["line_id"]: row for row in historical_receipt["lines"]}
        rows = []
        for line_id in targets:
            manifest = candidates / line_id / "manifest.fragment.json"
            fragment = load(manifest)
            old = fragment["lines"][0]
            current = catalogue[line_id]
            if (any(current[key] != old[key] for key in (*names, "file", "visemes", "sha256"))
                    or sha(audio / current["file"]) != upstream[line_id]["sha256"]
                    or sha(candidates / line_id / old["file"]) != upstream[line_id]["sha256"]
                    or sha(audio / current["visemes"]) != current["visemes_sha256"]):
                raise ValueError("Technical derivation changed original recording or identity: " + line_id)
            if current["visemes_sha256"] != old["visemes_sha256"]:
                shutil.copyfile(audio / current["visemes"], candidates / line_id / old["visemes"])
                save(manifest, {**fragment, "lines": [current]})
            rows.append({**{key: current[key] for key in names if key != "text"}, "sha256": current["sha256"],
                         "visemes_sha256": current["visemes_sha256"], "prior_visemes_sha256": old["visemes_sha256"]})
    receipt = {"technical_runtime_verified": True, "listening_approved": False, "physical_device_approved": False,
               "source_commit": source, "historical_run_id": historical_receipt["run_id"],
               "historical_source_commit": historical_receipt["source_commit"], "godot_version": version,
               "production_script_hashes": current_hashes,
               "changed_scripts": sorted(key for key in historical_hashes.keys() | current_hashes.keys()
                                         if historical_hashes.get(key) != current_hashes.get(key)),
               "native_lipsync_checks": int(count.group(1)), "lines": rows,
               "proof_sha256": {name: sha(evidence / name) for name in (
                   "authored-four.json", "input-asset-hashes.json", "staged.json", "imported-onsets.json",
                   "onset-derivation.json", "coverage-four.json", "lipsync.log")}}
    save(evidence / "runtime-receipt.json", receipt)
    save(candidates / "runtime-receipt.json", receipt)
    print(f"NULLSTAND_CURRENT_VOICE_RUNTIME_PASS lines={len(rows)} lipsync_checks={count.group(1)}", flush=True)
    return receipt
