#!/usr/bin/env python3
"""Exercise the production CC0 material and LandSurface in a bounded Godot copy."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import shutil
import socket
import struct
import subprocess
import time
import zipfile
from PIL import Image, ImageChops, ImageStat

ROOT = Path(__file__).resolve().parents[3]
PROJECT = ROOT / "prototype"
SOURCES = ["scripts/rendering/cc0_material_library.gd", "scripts/rendering/cc0_foundation_review.gd",
    "scripts/tests/cc0_materials_test.gd", "scenes/materials/cc0_foundation_review.tscn",
    "scripts/world/land/land_surface.gd", "scripts/world/land/terrain.gdshader", "scripts/world/land/far_relief.gdshader",
    "scripts/world/land/land_surface.gdshaderinc", "scripts/world/village/valdora_land.gdshaderinc", "scripts/world/village/ground.gdshader",
    "assets/village/track_color.png", "assets/village/track_relief.png", "assets/village/look/meadow_sod_color.png", "assets/village/look/meadow_sod_relief.png",
    "assets/landscape/terrain_macro.png", "assets/landscape/scree_color.png", "assets/landscape/brook_bed.png"]
PROJECT_TEXT = '''config_version=5
[application]
config/name="IMPERATHEN CC0 review"
run/main_scene="res://scenes/materials/cc0_foundation_review.tscn"
[display]
window/size/viewport_width=1600
window/size/viewport_height=900
[editor]
import/use_multiple_threads=false
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
textures/default_filters/anisotropic_filtering_level=2
anti_aliasing/quality/msaa_3d=2
[imperathen]
art/terrain_material_source="cc0"
'''
XORG_CONFIG = '''Section "ServerFlags"
 Option "AutoAddDevices" "false"
 Option "AutoEnableDevices" "false"
 Option "DontVTSwitch" "true"
EndSection
Section "Device"
 Identifier "DummyCard"
 Driver "dummy"
 VideoRam 192000
EndSection
Section "Monitor"
 Identifier "DummyMonitor"
 HorizSync 5.0-1000.0
 VertRefresh 5.0-200.0
 Modeline "1600x900" 118.25 1600 1696 1856 2112 900 903 908 934
EndSection
Section "Screen"
 Identifier "DummyScreen"
 Device "DummyCard"
 Monitor "DummyMonitor"
 DefaultDepth 24
 SubSection "Display"
  Depth 24
  Modes "1600x900"
 EndSubSection
EndSection
'''


def run(command: list[str], log: Path, environment: dict, timeout: int = 180) -> str:
    with log.open("w") as handle:
        result = subprocess.run(command, stdout=handle, stderr=subprocess.STDOUT, env=environment, timeout=timeout)
    text = log.read_text()
    if result.returncode != 0 or any(marker in text for marker in ("SCRIPT ERROR:", "Parse Error:", "Shader compilation failed", "ERROR:")):
        raise RuntimeError(f"{log.name}: errors, exit={result.returncode}")
    return text


def copy_source(relative: str, destination: Path) -> None:
    source, target = PROJECT / relative, destination / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    if source.is_file():
        shutil.copy2(source, target)
    else:
        # Recover only the exact required committed texture from a sparse checkout.
        with target.open("wb") as handle:
            subprocess.run(["git", "show", "HEAD:prototype/" + relative], cwd=ROOT, stdout=handle, check=True)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--render", action="store_true")
    parser.add_argument("--local-xorg", action="store_true")
    parser.add_argument("--xorg-transport", choices=("unix", "tcp"), default="unix")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        raise FileExistsError(output)
    project = output / "project"
    project.mkdir(parents=True)
    for relative in SOURCES:
        copy_source(relative, project)
    shutil.copy2(PROJECT / "export_presets.cfg", project / "export_presets.cfg")
    shutil.copytree(PROJECT / "assets/cc0_foundation", project / "assets/cc0_foundation")
    (project / "project.godot").write_text(PROJECT_TEXT)
    environment = dict(os.environ, GODOT_SILENCE_ROOT_WARNING="1", IMPERATHEN_ISOLATED_TEST="1")
    run([args.godot, "--headless", "--path", str(project), "--editor", "--import"], output / "import.log", environment)
    changed_imports = False
    for imported in (project / "assets/cc0_foundation").rglob("*.png.import"):
        before = imported.read_text()
        configured = before.replace("mipmaps/generate=false", "mipmaps/generate=true")
        if imported.name == "normal.png.import":
            configured = configured.replace("compress/normal_map=0", "compress/normal_map=1")
        else:
            # Godot enum 2 disables normal-map treatment. In particular the
            # terrain RG-normal/B-roughness atlas must retain its blue channel.
            configured = configured.replace("compress/normal_map=0", "compress/normal_map=2")
        if configured != before:
            imported.write_text(configured)
            changed_imports = True
    if changed_imports:
        run([args.godot, "--headless", "--path", str(project), "--editor", "--import"], output / "configured_import.log", environment)
    text = run([args.godot, "--headless", "--path", str(project), "--script", "res://scripts/tests/cc0_materials_test.gd"], output / "resources.log", environment)
    records = [line.split("CC0_MATERIALS_RESULT ", 1)[1] for line in text.splitlines() if line.startswith("CC0_MATERIALS_RESULT ")]
    if len(records) != 1:
        raise RuntimeError("No unique real resource result")
    # Use the actual project's export preset, then inspect the resulting pack.
    pack = output / "runtime_export.zip"
    run([args.godot, "--headless", "--path", str(project), "--export-pack", "Linux x86_64", str(pack)], output / "export.log", environment)
    with zipfile.ZipFile(pack) as archive:
        entries = set(archive.namelist())
        required = {"assets/cc0_foundation/catalog.json"}
        required.update("assets/cc0_foundation/" + name + "/manifest.json" for name in ("forest_floor", "rock_01", "fine_grained_wood"))
        if not required.issubset(entries):
            raise RuntimeError("Runtime catalog/provenance absent from exported pack")
    isolated = output / "packed_boot"
    isolated.mkdir()
    packed_text = run([args.godot, "--headless", "--path", str(isolated), "--main-pack", str(pack), "--script", "res://scripts/tests/cc0_materials_test.gd"], output / "packed_resources.log", environment)
    if "\"failures\":[]" not in packed_text or "CC0_MATERIALS_RESULT" not in packed_text:
        raise RuntimeError("Packed resource test did not pass")
    spec = importlib.util.spec_from_file_location("existing_texture_packages", ROOT / "tools/render/build_texture_package.py")
    assert spec and spec.loader
    builder = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(builder)
    selected = {tier: [entry for entry in builder.select(PROJECT, tier, 1024) if entry["source"].startswith("assets/cc0_foundation/")] for tier in ("vram", "half")}
    for tier, sources in selected.items():
        if len(sources) != 12 or any(entry["normal_map"] != entry["source"].endswith("/normal.png") for entry in sources):
            raise RuntimeError(f"Existing {tier} texture pack selection/channel contract failed")
    report = {"source_revision": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
        "engine": subprocess.check_output([args.godot, "--version"], text=True).strip(),
        "resource_gate": json.loads(records[0]), "visible_render": "NOT_RUN", "android_device": "NOT_TESTED"}
    report["packaged_boot"] = {"status": "PASS", "preset": "Linux x86_64", "source_files_unavailable_at_boot": True, "texture_package_selections": selected}
    report["worktree_dirty"] = bool(subprocess.check_output(["git", "status", "--porcelain"], cwd=ROOT, text=True).strip())
    report["copied_source_sha256"] = {str(path.relative_to(project)): hashlib.sha256(path.read_bytes()).hexdigest()
        for path in sorted(project.rglob("*")) if path.is_file() and ".godot" not in path.parts and path.suffix not in (".uid", ".import")}
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    server, stream = None, None
    try:
        if args.render:
            if args.local_xorg:
                display = next((n for n in range(81, 96) if not Path(f"/tmp/.X{n}-lock").exists() and not Path(f"/tmp/.X11-unix/X{n}").exists()), None)
                if display is None or shutil.which("Xorg") is None:
                    raise RuntimeError("No free local Xorg display")
                config = output / "xorg.conf"
                config.write_text(XORG_CONFIG)
                stream = (output / "xorg-process.log").open("w")
                command = ["Xorg", f":{display}", "-config", str(config), "-noreset", "-logfile", str(output / "xorg.log")]
                if args.xorg_transport == "tcp":
                    authority = output / "Xauthority"
                    # FamilyWild matches Xlib's local-host special case as well
                    # as the explicit IPv4 DISPLAY. The unpredictable cookie,
                    # not an address exception, authenticates both endpoints.
                    fields = [b"", str(display).encode(), b"MIT-MAGIC-COOKIE-1", os.urandom(16)]
                    payload = struct.pack(">H", 65535) + b"".join(struct.pack(">H", len(field)) + field for field in fields)
                    with os.fdopen(os.open(authority, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "wb") as handle:
                        handle.write(payload)
                    command += ["-nolisten", "unix", "-nolisten", "local", "-listen", "tcp", "-nolisten", "inet6", "-auth", str(authority)]
                    environment.update(DISPLAY=f"127.0.0.1:{display}", XAUTHORITY=str(authority))
                else:
                    command += ["-nolisten", "tcp"]
                    environment["DISPLAY"] = f":{display}"
                server = subprocess.Popen(command, stdout=stream, stderr=subprocess.STDOUT)
                deadline = time.monotonic() + 10
                ready = False
                while time.monotonic() < deadline and server.poll() is None:
                    if args.xorg_transport == "tcp":
                        try:
                            with socket.create_connection(("127.0.0.1", 6000 + display), timeout=0.1):
                                ready = True
                        except OSError:
                            pass
                    else:
                        ready = Path(f"/tmp/.X11-unix/X{display}").exists()
                    if ready:
                        break
                    time.sleep(0.1)
                if server.poll() is not None or not ready:
                    raise RuntimeError("Local Xorg failed")
                environment.update(LIBGL_ALWAYS_SOFTWARE="1", LP_NUM_THREADS="2")
            capture, baseline = output / "cc0_compatibility.png", output / "same_scene_without_maps.png"
            render_log = run([args.godot, "--path", str(project), "--audio-driver", "Dummy", "--rendering-method", "gl_compatibility", "--", f"--capture={capture}", f"--baseline={baseline}"], output / "render.log", environment)
            with Image.open(capture) as image, Image.open(baseline) as reference:
                if image.size != (1600, 900) or reference.size != image.size:
                    raise RuntimeError("Wrong render dimensions")
                difference = ImageChops.difference(image.convert("RGB"), reference.convert("RGB"))
                mean = sum(ImageStat.Stat(difference).mean) / 3
                variance = sum(ImageStat.Stat(image.convert("RGB")).var) / 3
                if mean < 2 or variance < 30:
                    raise RuntimeError("Empty render or no real material effect")
            report["visible_render"] = {"status": "PASS", "resolution": [1600, 900], "same_scene_without_maps_mean_absolute_difference_0_255": mean,
                "image_variance": variance, "device_line": next((line for line in render_log.splitlines() if "OpenGL" in line or "llvmpipe" in line), "see render.log"),
                "capture_sha256": hashlib.sha256(capture.read_bytes()).hexdigest(), "source": "real Godot framebuffer, existing LandSurface project default"}
    except Exception as error:
        report["visible_render"] = {"status": "FAILED", "reason": str(error)}
        (output / "report.json").write_text(json.dumps(report, indent=2) + "\n")
        raise
    finally:
        if server is not None:
            server.terminate()
            try:
                server.wait(timeout=10)
            except subprocess.TimeoutExpired:
                server.kill()
                server.wait()
        if stream is not None:
            stream.close()
        (output / "Xauthority").unlink(missing_ok=True)
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
