"""Capture and assemble matched, native Valdora gait excerpts.

Use a fully imported disposable project with the original civilian boy and
Marcus GLBs staged. Each capture gets a new directory and throwaway Godot
user data. The local Xorg dummy driver and FFmpeg are used on Linux.

    python3 tools/characters/capture_valdora_gait.py capture --plan turn --output NEW_AFTER
    python3 tools/characters/capture_valdora_gait.py capture --plan turn --repo BASE_CHECKOUT --output NEW_BEFORE
    python3 tools/characters/capture_valdora_gait.py assemble --versions --a BEFORE --b AFTER --output NEW.mp4

Use --plan brake in both commands to compare Marcus braking instead.
Use --plan npc for Flavia exploring and stopping; for the after version pass
--baseline BEFORE/report.json to use exactly the recorded world-space cameras.

For A/B capture, run --plan review for A and B on the same revision. Pass
--variant B, --marcus-profile FILE and --boy-profile FILE for B, and omit
--versions when assembling. The two profiles are reviewed local inputs.
"""
from __future__ import annotations

import argparse
import json
import math
import os
from pathlib import Path
import runpy
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
KINDS = {"review": 65, "brake": 17, "turn": 19, "npc": 51}


def capture(args: argparse.Namespace) -> None:
    project = args.repo.resolve() / "prototype"
    output = args.output.resolve()
    if not (project / "project.godot").is_file():
        raise SystemExit(f"No Godot project at {project}")
    if args.variant == "B" and not all(path and path.is_file() for path in (args.marcus_profile, args.boy_profile)):
        raise SystemExit("B requires the two reviewed gait profile files")
    if args.plan == "npc" and args.variant != "A":
        raise SystemExit("NPC capture compares game revisions with the production gait")
    output.mkdir(parents=True, exist_ok=False)
    frames = output / "frames"
    frames.mkdir()
    display = runpy.run_path(str(Path(__file__).with_name("capture_hero.py")))
    with tempfile.TemporaryDirectory(prefix="imperathen-native-view-") as temporary:
        scratch = Path(temporary)
        env = dict(os.environ, IMPERATHEN_ISOLATED_TEST="1")
        for kind in ("DATA", "CONFIG", "CACHE"):
            path = scratch / kind.lower()
            path.mkdir()
            env[f"XDG_{kind}_HOME"] = str(path)
        server, server_log = display["start_display"](scratch, env)
        try:
            script = "valdora_npc_gait_test.gd" if args.plan == "npc" else "valdora_gait_comparison.gd"
            command = [args.godot, "--path", str(project), "--display-driver", "x11", "--audio-driver", "Dummy",
                       "--rendering-method", "gl_compatibility", "--resolution", "480x270", "--fixed-fps", "60",
                       "--disable-vsync", "--script", f"res://tests/{script}", "--",
                       f"--variant={args.variant}", f"--output={output / 'report.json'}", f"--frames-dir={frames}",
                       f"--frame-plan={args.plan}", "--view=both"]
            if args.plan == "npc" and args.baseline:
                command.append(f"--baseline={args.baseline.resolve()}")
            if args.variant == "B":
                command.extend((f"--marcus-profile={args.marcus_profile.resolve()}",
                                f"--boy-profile={args.boy_profile.resolve()}"))
                if args.baseline:
                    command.append(f"--baseline={args.baseline.resolve()}")
            logpath = output / "godot.log"
            with logpath.open("w", encoding="utf-8") as log:
                result = subprocess.run(command, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=args.timeout)
            logtext = logpath.read_text(encoding="utf-8", errors="replace")
            status = "VALDORA_NPC_GAIT" if args.plan == "npc" else "VALDORA_GAIT_RESULT"
            info, rows = receipt(output) if status in logtext else ({}, [])
            quality_only = args.plan == "npc" and result.returncode == 1 and bool(info.get("quality_findings"))
            if (result.returncode and not quality_only) or display["FAILURE"].search(logtext) or status not in logtext:
                raise SystemExit(f"Godot did not capture a clean result. See {logpath}")
            print(f"Captured {len(rows)} native frames in {output}")
        finally:
            server.terminate()
            server.wait(timeout=8)
            server_log.close()


def receipt(output: Path) -> tuple[dict, list[dict]]:
    info = json.loads((output / "report.json").read_text(encoding="utf-8"))
    excerpts = info["native_excerpts"]
    plan = excerpts["plan"]
    rows = excerpts["frames"]
    if info["failures"] or len(rows) != KINDS.get(plan):
        raise SystemExit(f"Missing or failed frame plan in {output}")
    groups: dict[tuple[str, str], list[dict]] = {}
    directory = (output / "frames").resolve()
    for row in rows:
        source = (directory / row["file"]).resolve(strict=True)
        if source.parent != directory or source.suffix != ".png" or not source.is_file():
            raise SystemExit(f"Unexpected source frame in {output}")
        if row["pixels"] != [480, 270] or not row["viewport_camera_is_review_camera"]:
            raise SystemExit(f"Unexpected native viewport in {output}")
        groups.setdefault((row["segment"], row["actor"]), []).append(row)
    if plan == "npc" and not all(row["shoes_in_frame"] for row in rows):
        raise SystemExit(f"An NPC sole is outside the viewport in {output}")
    if plan == "turn" and not any(row.get("shoes_in_frame", False) for row in rows):
        raise SystemExit(f"No turn frame contains both projected shoes in {output}")
    return info, [row for group in groups.values() for row in group]


def assemble(args: argparse.Namespace) -> None:
    output = args.output.resolve()
    if output.exists():
        raise SystemExit(f"Refusing to overwrite {output}")
    a, left = receipt(args.a)
    b, right = receipt(args.b)
    if a["native_excerpts"]["plan"] != b["native_excerpts"]["plan"]:
        raise SystemExit("Select the same frame plan for A and B")
    if a["source"] != b["source"]:
        raise SystemExit("The two captures do not use the same original rigs and meshes")
    for field in ("sample_hz", "engine", "renderer", "presentation"):
        if a["conditions"][field] != b["conditions"][field]:
            raise SystemExit(f"The two captures have different {field} conditions")
    expected_variants = ("A", "A") if args.versions else ("A", "B")
    if (a["variant"], b["variant"]) != expected_variants or not args.versions and a["control_sha256"] != b["control_sha256"]:
        raise SystemExit("The capture variants or production control hashes do not match the comparison type")
    if args.versions and a["control_sha256"] == b["control_sha256"]:
        raise SystemExit("Both captures use the same production sources, not a before/after pair")
    npc = a["native_excerpts"]["plan"] == "npc"
    fields = ("segment", "actor", "tick", "source_hz", "pixels")
    source_hz = float(left[0]["source_hz"])
    for before, after in zip(left, right, strict=True):
        if any(before[k] != after[k] for k in fields) or float(before["source_hz"]) != source_hz:
            raise SystemExit("The input frame plans are not synchronized")
        if npc and (before["fov"] != after["fov"] or math.dist(before["target"], after["target"]) > 0.0001):
            raise SystemExit("Use the before NPC report to reproduce the original cameras")
        if (not args.versions or npc) and math.dist(before["camera"], after["camera"]) > 0.005:
            raise SystemExit("The relative A/B camera path differs")
    if not output.parent.is_dir():
        raise SystemExit(f"Output parent does not exist: {output.parent}")
    with tempfile.TemporaryDirectory(prefix="imperathen-native-encode-") as name:
        scratch = Path(name)
        for prefix, root, frames in (("a", args.a, left), ("b", args.b, right)):
            for index, row in enumerate(frames):
                (scratch / f"{prefix}{index:04d}.png").symlink_to((root / "frames" / row["file"]).resolve(strict=True))
        filters = "[0:v][1:v]vstack=inputs=2[v]"
        if args.versions:
            caption = "fontsize=14:fontcolor=white:box=1:boxcolor=black@0.7:x=w-tw-10:y=h-th-8"
            old_label = "Vorher  /  Flavia" if npc else "Vorher  /  #254"
            filters = (f"[0:v]drawtext=text='{old_label}':{caption}[a];"
                       f"[1:v]drawtext=text='Nachher  /  Kandidat':{caption}[b];[a][b]vstack=inputs=2[v]")
        playback_hz = str(source_hz / args.slowdown)
        subprocess.run([args.ffmpeg, "-nostdin", "-v", "error", "-n", "-framerate", playback_hz,
                        "-i", str(scratch / "a%04d.png"), "-framerate", playback_hz, "-i", str(scratch / "b%04d.png"),
                        "-filter_complex", filters, "-map", "[v]", "-an", "-c:v", "libx264", "-threads", "2",
                        "-crf", "18", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(output)], check=True)
    print(f"Assembled {len(left)} synchronized native frames at {playback_hz} fps in {output}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(required=True)
    recorder = commands.add_parser("capture", help="capture a selected 480x270 Godot framebuffer plan")
    recorder.add_argument("--plan", choices=KINDS, default="review")
    recorder.add_argument("--variant", choices=("A", "B"), default="A")
    recorder.add_argument("--repo", type=Path, default=ROOT)
    recorder.add_argument("--output", type=Path, required=True)
    recorder.add_argument("--marcus-profile", type=Path)
    recorder.add_argument("--boy-profile", type=Path)
    recorder.add_argument("--baseline", type=Path)
    recorder.add_argument("--timeout", type=int, default=300)
    recorder.add_argument("--godot", default="godot")
    recorder.set_defaults(action=capture)
    movie = commands.add_parser("assemble", help="encode synchronized native frames above and below")
    movie.add_argument("--a", type=Path, required=True)
    movie.add_argument("--b", type=Path, required=True)
    movie.add_argument("--output", type=Path, required=True)
    movie.add_argument("--versions", action="store_true", help="compare #254 against a candidate instead of A against B")
    movie.add_argument("--slowdown", type=float, default=1.0, choices=(1.0, 2.0), help="optional identical half-speed replay")
    movie.add_argument("--ffmpeg", default="ffmpeg")
    movie.set_defaults(action=assemble)
    args = parser.parse_args()
    args.action(args)


if __name__ == "__main__":
    main()
