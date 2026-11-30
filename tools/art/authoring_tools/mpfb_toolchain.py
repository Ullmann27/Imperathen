#!/usr/bin/env python3
"""Pinned, isolated MPFB authoring installation, launch and real core-mesh check."""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import stat
import subprocess
import sys
import tempfile
import tomllib
import urllib.request
import zipfile

VERSION = "2.0.18"
SOURCE_URL = "https://github.com/makehumancommunity/mpfb2/archive/refs/tags/v2.0.18.zip"
SOURCE_SHA256 = "ada7c4ff11e79cf6ed9b441bccabc52c9359f2848b988f66e89c14c30b21fed7"
PREFIX = "mpfb2-2.0.18/src/mpfb/"
REPOSITORY_MODULE = "imperathen_authoring"
MODULE = "bl_ext." + REPOSITORY_MODULE + ".mpfb"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        while chunk := stream.read(1024 * 1024):
            digest.update(chunk)
    return digest.hexdigest()


def write_json(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2) + "\n")


def install(root: Path, archive_path: Path | None) -> None:
    root.mkdir(parents=True, exist_ok=True)
    archive_path = archive_path or root / "mpfb2_v2.0.18_source.zip"
    if not archive_path.exists():
        partial = archive_path.with_suffix(".zip.part")
        try:
            with urllib.request.urlopen(SOURCE_URL, timeout=90) as response:
                expected = int(response.headers.get("Content-Length", "0"))
                if expected > 50 * 1024 * 1024:
                    raise RuntimeError("Download exceeds the 50 MiB limit")
                total = 0
                with partial.open("wb") as output:
                    while chunk := response.read(1024 * 1024):
                        total += len(chunk)
                        if total > 50 * 1024 * 1024:
                            raise RuntimeError("Download exceeds the 50 MiB limit")
                        output.write(chunk)
                if expected and total != expected:
                    raise RuntimeError("Incomplete source download")
            if sha256(partial) != SOURCE_SHA256:
                raise RuntimeError("Source archive hash differs from the audited release")
            partial.replace(archive_path)
        finally:
            partial.unlink(missing_ok=True)
    if sha256(archive_path) != SOURCE_SHA256:
        raise RuntimeError("Source archive hash differs from the audited release")
    target = root / "extension_repo/mpfb"
    receipt_path = root / "install_receipt.json"
    if target.exists():
        receipt = json.loads(receipt_path.read_text())
        for item in receipt["files"]:
            if sha256(root / item["path"]) != item["sha256"]:
                raise RuntimeError("Installed source changed: " + item["path"])
        print("MPFB installation verified against all recorded file hashes.")
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    staging = Path(tempfile.mkdtemp(prefix="mpfb-install-", dir=root))
    files = []
    try:
        with zipfile.ZipFile(archive_path) as archive:
            selected = [item for item in archive.infolist()
                        if item.filename.startswith(PREFIX) and not item.is_dir()]
            if sum(item.file_size for item in selected) > 100 * 1024 * 1024:
                raise RuntimeError("Extraction exceeds the 100 MiB limit")
            manifest = tomllib.loads(archive.read(PREFIX + "blender_manifest.toml").decode())
            if manifest["version"] != VERSION or manifest["blender_version_min"] != "4.2.0":
                raise RuntimeError("Unexpected upstream extension manifest")
            for item in selected:
                relative = PurePosixPath(item.filename[len(PREFIX):])
                if relative.is_absolute() or ".." in relative.parts or stat.S_ISLNK(item.external_attr >> 16):
                    raise RuntimeError("Unsafe archive member: " + item.filename)
                destination = staging.joinpath(*relative.parts)
                destination.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(item) as source, destination.open("wb") as output:
                    shutil.copyfileobj(source, output)
                files.append({"path": "extension_repo/mpfb/" + relative.as_posix(),
                              "sha256": sha256(destination), "bytes": destination.stat().st_size})
            for name in ("LICENSE.md", "LICENSE.CODE.md", "LICENSE.ASSETS.md"):
                destination = staging / name
                destination.write_bytes(archive.read("mpfb2-2.0.18/" + name))
                files.append({"path": "extension_repo/mpfb/" + name,
                              "sha256": sha256(destination), "bytes": destination.stat().st_size})
        staging.replace(target)
        write_json(receipt_path, {"installed_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
            "version": VERSION, "source_url": SOURCE_URL, "source_sha256": SOURCE_SHA256,
            "source_archive_bytes": archive_path.stat().st_size, "declared_blender_minimum": "4.2.0",
            "code_license": "GPL-3.0-or-later", "bundled_asset_license": "CC0-1.0", "files": files,
            "global_configuration_changed": False, "runtime_character_replaced": False})
        print(json.dumps({"installed": str(target), "files": len(files),
                          "bytes": sum(item["bytes"] for item in files)}))
    finally:
        if staging.exists():
            shutil.rmtree(staging)


def inside_blender(root: Path, mode: str) -> None:
    import bpy
    import addon_utils
    import math
    import traceback
    report = {"version": VERSION, "blender_version": bpy.app.version_string,
              "source_sha256": SOURCE_SHA256, "status": "failed", "mode": mode,
              "game_character_or_rig_changed": False}
    try:
        if bpy.app.version < (4, 2, 0):
            raise RuntimeError("MPFB requires Blender 4.2.0 or newer")
        bpy.context.preferences.use_preferences_save = False
        # MPFB's logger uses resource_path(USER), its data service user_resource.
        resource_root = Path(bpy.utils.resource_path("USER")).resolve()
        if not resource_root.is_relative_to(root):
            raise RuntimeError("Blender resource root is not isolated: " + str(resource_root))
        report["blender_resource_root"] = str(resource_root)
        for kind in ("CONFIG", "SCRIPTS", "DATAFILES", "EXTENSIONS"):
            resolved = Path(bpy.utils.user_resource(kind)).resolve()
            if not resolved.is_relative_to(root):
                raise RuntimeError("Blender user directory is not isolated: " + str(resolved))
        bpy.context.preferences.extensions.repos.new(name="IMPERATHEN Authoring",
            module=REPOSITORY_MODULE, custom_directory=str(root / "extension_repo"),
            remote_url="", source="USER")
        errors = []
        addon = addon_utils.enable(MODULE, default_set=True, persistent=False,
                                   handle_error=lambda error: errors.append(str(error)))
        if addon is None or errors or tuple(addon.VERSION) != (2, 0, 18):
            raise RuntimeError("MPFB registration/version check failed: " + repr(errors))
        services = addon.MPFB_CONTEXTUAL_INFORMATION["SERVICES"]
        report["registered"] = True
        report["mpfb_user_directory"] = services["LocationService"].get_user_home()
        if not Path(report["mpfb_user_directory"]).resolve().is_relative_to(root):
            raise RuntimeError("MPFB user directory is not isolated")
        if mode == "smoke":
            human = services["HumanService"].create_human(feet_on_ground=True, scale=0.1)
            bpy.context.view_layer.update()
            if human is None or human.type != "MESH" or len(human.data.vertices) < 1000:
                raise RuntimeError("No real human base mesh was created")
            if not all(math.isfinite(value) for vertex in human.data.vertices for value in vertex.co):
                raise RuntimeError("Non-finite generated vertices")
            human.name = "MPFB_Core_Authoring_Verification"
            report.update({"created_human": True, "vertices": len(human.data.vertices),
                "polygons": len(human.data.polygons), "uv_layers": len(human.data.uv_layers),
                "dimensions_m": list(human.dimensions), "runtime_rig_or_skinning_approval": False})
            fixture = root / "verification/mpfb_core_human.blend"
            bpy.ops.wm.save_as_mainfile(filepath=str(fixture), compress=True)
            report["fixture_sha256"] = sha256(fixture)
        report.update({"status": "passed", "global_configuration_changed": False})
    except Exception:
        report["error"] = traceback.format_exc()
        raise
    finally:
        write_json(root / "verification" / (mode + "_report.json"), report)


def run_blender(root: Path, mode: str, executable: str) -> None:
    if not (root / "install_receipt.json").is_file():
        raise RuntimeError("Run install first")
    environment = os.environ.copy()
    environment["BLENDER_USER_RESOURCES"] = str(root / "blender_profile")
    for kind in ("CONFIG", "SCRIPTS", "DATAFILES", "EXTENSIONS"):
        path = root / "blender_profile" / kind.lower()
        path.mkdir(parents=True, exist_ok=True)
        environment["BLENDER_USER_" + kind] = str(path)
    environment["PYTHONDONTWRITEBYTECODE"] = "1"
    command = [executable, "--factory-startup", "--offline-mode", "--disable-autoexec"]
    if mode == "smoke":
        command += ["--background", "--threads", "1"]
    command += ["--python-exit-code", "1", "--python", str(Path(__file__).resolve()),
                "--", "_inside", "--root", str(root), "--mode", mode]
    report_path = root / "verification" / (mode + "_report.json")
    write_json(report_path, {"status": "running", "mode": mode,
                            "started_utc": dt.datetime.now(dt.timezone.utc).isoformat()})
    try:
        subprocess.run(command, env=environment, check=True)
    except subprocess.CalledProcessError as error:
        report = json.loads(report_path.read_text())
        report.update({"status": "failed", "process_return_code": error.returncode})
        report.setdefault("error", "Blender process ended before successful verification")
        write_json(report_path, report)
        raise


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("install", "smoke", "open", "_inside"))
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--mode", choices=("smoke", "open"), default="smoke")
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    args = parser.parse_args(arguments)
    root = args.root.resolve()
    if args.action == "install":
        install(root, args.archive)
    elif args.action == "_inside":
        inside_blender(root, args.mode)
    else:
        run_blender(root, args.action, args.blender)


if __name__ == "__main__":
    main()
