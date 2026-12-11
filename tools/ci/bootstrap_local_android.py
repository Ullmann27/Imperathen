#!/usr/bin/env python3
"""Install the same byte-pinned Android tools on local, GitLab or Render Linux."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import stat
import subprocess
import tarfile
import tempfile
import urllib.parse
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[2]
REPOSITORY = "Ullmann27/Imperathen"


def sha(path: Path, algorithm: str = "sha256") -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def write_json(path: Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    descriptor, temporary_name = tempfile.mkstemp(prefix=path.name + ".", suffix=".part", dir=path.parent)
    temporary = Path(temporary_name)
    try:
        with os.fdopen(descriptor, "w", encoding="utf-8") as stream:
            json.dump(value, stream, ensure_ascii=False, indent=2)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def verify_archive(pin: dict, path: Path) -> None:
    if (not path.is_file() or path.is_symlink() or path.stat().st_size != pin["bytes"]
            or not all(sha(path, name) == pin[name] for name in ("sha1", "sha256", "sha512") if name in pin)):
        raise ValueError("Pinned archive bytes differ: " + path.name)


def fetch(pin: dict, destination: Path) -> Path:
    parsed = urllib.parse.urlsplit(pin["url"])
    if (parsed.scheme != "https" or parsed.hostname not in ("github.com", "dl.google.com")
            or parsed.username or parsed.password or type(pin.get("bytes")) is not int
            or not 0 < pin["bytes"] <= 2_000_000_000 or "sha256" not in pin):
        raise ValueError("Expected an explicit official HTTPS archive and size/SHA-256 pin")
    if destination.exists() or destination.is_symlink():
        verify_archive(pin, destination)
        return destination
    destination.parent.mkdir(parents=True, exist_ok=True)
    partial = destination.with_name(destination.name + ".part")
    count = 0
    hashes = {name: hashlib.new(name) for name in ("sha1", "sha256", "sha512") if name in pin}
    try:
        with urllib.request.urlopen(pin["url"], timeout=45) as response, partial.open("xb") as output:
            if urllib.parse.urlsplit(response.geturl()).scheme != "https":
                raise ValueError("Archive redirect left HTTPS")
            while chunk := response.read(1024 * 1024):
                count += len(chunk)
                if count > pin["bytes"]:
                    raise ValueError("Official archive exceeds its pinned byte count")
                for value in hashes.values():
                    value.update(chunk)
                output.write(chunk)
            output.flush()
            os.fsync(output.fileno())
        if count != pin["bytes"] or any(value.hexdigest() != pin[name] for name, value in hashes.items()):
            raise ValueError("Official download differs from its complete pinned size/hash")
        os.replace(partial, destination)
    except BaseException:
        partial.unlink(missing_ok=True)
        raise
    return destination


def file_manifest(directory: Path) -> list[dict]:
    directory = directory.resolve()
    records = []
    for path in sorted(directory.rglob("*")):
        if path.is_symlink() and not path.resolve().is_relative_to(directory):
            raise ValueError("Toolchain symlink escapes its installed closure")
        if path.is_file():
            records.append({"path": str(path), "bytes": path.stat().st_size, "sha256": sha(path)})
    if not records:
        raise ValueError("Installed component has no actual files")
    return records


def reusable(directory: Path, receipt: Path, pin: dict) -> dict | None:
    if not directory.exists():
        if receipt.exists():
            raise ValueError("Installation is missing despite an existing receipt")
        return None
    if directory.is_symlink() or not receipt.is_file() or receipt.is_symlink():
        raise ValueError("Existing installation lacks an independently checkable component receipt")
    value = json.loads(receipt.read_text())
    if value.get("original") != pin or value.get("files") != file_manifest(directory):
        raise ValueError("Existing installation differs from its original pins or installed byte closure")
    return value


def unzip_selected(archive_path: Path, destination: Path, names: dict[str, str]) -> None:
    with zipfile.ZipFile(archive_path) as archive:
        for source, target in names.items():
            entries = [entry for entry in archive.infolist() if entry.filename == source]
            if len(entries) != 1 or entries[0].is_dir():
                raise ValueError("Official archive does not contain exactly one required file")
            output = destination / target
            output.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(entries[0]) as incoming, output.open("xb") as outgoing:
                shutil.copyfileobj(incoming, outgoing, 1024 * 1024)
            output.chmod(0o755 if target == "godot" else 0o644)


def install_component(name: str, tool_root: Path, cache: Path, pins: dict) -> dict:
    pin = pins[{"jdk": "jdk", "engine": "godot_engine", "templates": "godot_templates"}[name]]
    destination = tool_root / name
    receipt = tool_root / "receipts" / (name + ".json")
    existing = reusable(destination, receipt, pin)
    if existing is not None:
        return existing
    archive = fetch(pin, cache / (name + ".archive"))
    with tempfile.TemporaryDirectory(prefix="install-" + name + "-", dir=tool_root) as temporary:
        stage = Path(temporary)
        if name == "jdk":
            with tarfile.open(archive) as incoming:
                members = incoming.getmembers()
                if len(members) > 100000 or sum(member.size for member in members) > 1_000_000_000:
                    raise ValueError("Unexpected JDK archive expansion")
                incoming.extractall(stage, filter="data")
            roots = list(stage.iterdir())
            if len(roots) != 1 or not roots[0].is_dir():
                raise ValueError("Unexpected JDK archive root")
            payload = roots[0]
            result = subprocess.run([str(payload / "bin/java"), "-version"], check=True,
                                    text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30)
            if pin["version"] not in result.stdout:
                raise ValueError("Installed JDK does not match the exact source version pin")
        else:
            payload = stage / "payload"
            payload.mkdir()
            names = ({"Godot_v4.7.2-stable_linux.x86_64": "godot"} if name == "engine" else
                     {"templates/" + item: item for item in ("android_debug.apk", "android_release.apk", "version.txt")})
            unzip_selected(archive, payload, names)
            if name == "templates" and (payload / "version.txt").read_text().strip() != pins["godot_version"]:
                raise ValueError("Android template version differs from the engine pin")
            if name == "engine":
                version = subprocess.check_output([str(payload / "godot"), "--version"], text=True, timeout=30)
                if not version.startswith(pins["godot_version"] + ".official."):
                    raise ValueError("Unexpected official Godot engine version")
        os.replace(payload, destination)
    value = {"original": pin, "files": file_manifest(destination)}
    write_json(receipt, value)
    archive.unlink()
    return value


def install(tool_root: Path, cache: Path, receipt: Path, components: list[str], provider: str) -> dict:
    tool_root, cache, receipt = tool_root.resolve(), cache.resolve(), receipt.resolve()
    if any(path.is_relative_to(ROOT) for path in (tool_root, cache, receipt)):
        raise ValueError("Build tools, private state and receipts must remain outside product source")
    lock = ROOT / "config/local-android-toolchain.json"
    pins = json.loads(lock.read_text())
    if pins.get("schema_version") != 1 or pins.get("repository") != REPOSITORY:
        raise ValueError("Invalid project toolchain lock")
    tool_root.mkdir(parents=True, exist_ok=True)
    result = {"schema_version": 1, "repository": REPOSITORY,
              "provider": "local_chatgpt" if provider == "local" else provider,
              "toolchain_lock_sha256": sha(lock), "tools": {}, "files": [],
              "toolchain": {"godot_bin": str(tool_root / "engine/godot"),
                            "java_home": str(tool_root / "jdk"), "template_dir": str(tool_root / "templates"),
                            "android_sdk_root": str(tool_root / "sdk")},
              "build_executed": False, "release_approved": False, "system_tools": {}}
    for name in components:
        print("IMPERATHEN_TOOLCHAIN_INSTALL", name, flush=True)
        if name == "sdk":
            from android_sdk_direct import install as sdk_install
            jdk_receipt = tool_root / "receipts/jdk.json"
            if reusable(tool_root / "jdk", jdk_receipt, pins["jdk"]) is None:
                raise ValueError("SDK metadata initialization requires the byte-verified pinned JDK; request --components jdk sdk in that order")
            sdk_lock = ROOT / pins["android_sdk_lock"]
            sdk_pin = json.loads(sdk_lock.read_text())
            component_receipt = tool_root / "receipts/sdk.json"
            value = reusable(tool_root / "sdk", component_receipt, sdk_pin)
            if value is None:
                sdk_install(tool_root / "sdk", cache, tool_root / "receipts/sdk-install.json", sdk_lock)
                # The original decoder lazily creates package.xml/.knownPackages.
                # Bind those real SDK metadata bytes before the first receipt;
                # later native inspection must leave the complete closure intact.
                command = [str(tool_root / "sdk/cmdline-tools/23.0/bin/apkanalyzer"), "--help"]
                initialized = subprocess.run(command, cwd=tool_root, text=True, stdout=subprocess.PIPE,
                                             stderr=subprocess.STDOUT, timeout=60, check=True,
                                             env={"JAVA_HOME": str(tool_root / "jdk"),
                                                  "ANDROID_HOME": str(tool_root / "sdk"),
                                                  "ANDROID_SDK_ROOT": str(tool_root / "sdk"),
                                                  "PATH": str(tool_root / "jdk/bin") + os.pathsep + os.defpath,
                                                  "LANG": "C.UTF-8"})
                value = {"original": sdk_pin, "files": file_manifest(tool_root / "sdk"),
                         "metadata_initialization": {"command": command, "exit_code": initialized.returncode,
                                                     "jdk_receipt_sha256": sha(jdk_receipt)}}
                write_json(component_receipt, value)
        else:
            value = install_component(name, tool_root, cache, pins)
        result["tools"][name] = value
        result["files"].extend(value["files"])
        result["complete"] = set(result["tools"]) == {"engine", "jdk", "templates", "sdk"}
        result["observed_utc"] = datetime.now(timezone.utc).isoformat()
        write_json(receipt, result)
    for name in ("blender", "ffmpeg", "python3", "/usr/bin/python3", "xvfb-run", "Xvfb", "xauth", "glxinfo"):
        executable = shutil.which(name)
        if executable:
            path = Path(executable).resolve()
            result["system_tools"][name] = str(path)
            result["files"].append({"path": str(path), "bytes": path.stat().st_size, "sha256": sha(path)})
    # Multiple command names can refer to the same verified executable.
    result["files"] = list({item["path"]: item for item in result["files"]}.values())
    write_json(receipt, result)
    print("IMPERATHEN_TOOLCHAIN_READY" if result["complete"] else "IMPERATHEN_TOOLCHAIN_PARTIAL", receipt, flush=True)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tool-root", type=Path, required=True)
    parser.add_argument("--download-cache", type=Path, required=True)
    parser.add_argument("--receipt", type=Path, required=True)
    parser.add_argument("--provider", choices=("local", "gitlab", "render"), default="local")
    parser.add_argument("--components", nargs="+", choices=("engine", "jdk", "templates", "sdk"),
                        default=["engine", "jdk", "templates", "sdk"])
    args = parser.parse_args()
    install(args.tool_root, args.download_cache, args.receipt, args.components, args.provider)
