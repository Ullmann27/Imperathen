"""Private ARM64 arena slice. Does not read, replace, or pass any full-game gate."""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

from qa_motion_port import make_qa_motion_test

PACKAGE = "at.heinz.imperathen.qa"
MARCUS_PINS = (
    "65756ee748d11ffa75b4d957c7edd99cf8514847707ded9eafd223f710ae0460",
    "aaffa59ad673f165d8ab8de2cf83d9555fdd906eeed52478b65ef2fe5955cef0",
    "fe11aff89c8bc81f8e6649234bb88b743ccafa0044a6f63c72577a35d4faecc2",
    "7eaead16a12e2150a99490914ce960d3bbb764a3afea9caf357ae095e17250e1",
)
HERE = Path(__file__).resolve().parent
PARTS = ("arena", "collision", "structure", "modules", "far")
ENGINE_ERRORS = re.compile(r"^(?:SCRIPT ERROR:|Parse Error:|ERROR:|USER ERROR:)", re.M)


def require(ok: bool, message: str) -> None:
    if not ok:
        raise ValueError(message)


def hash_file(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def command(argv: list[str], cwd: Path, env: dict[str, str], log: Path, seconds: int,
            *, clean_engine: bool = False, marker: str | None = None) -> str:
    print("ARENA_QA_PHASE", log.stem, flush=True)
    with log.open("wb") as stream:
        proc = subprocess.run(argv, cwd=cwd, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=seconds)
    content = log.read_text(errors="replace")
    require(proc.returncode == 0, f"{log.stem} exit {proc.returncode}: {content[-4500:]}")
    if clean_engine:
        errors = ENGINE_ERRORS.findall(content)
        require(not errors, f"{log.stem} reported {len(errors)} engine errors: {content[-4500:]}")
    if marker:
        require(marker in content, f"{log.stem} did not verify {marker}: {content[-4500:]}")
    return content


def git(root: Path, *params: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *params], text=True).strip()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("product", "receipt", "output", "scratch"):
        parser.add_argument("--"+arg, required=True, type=Path)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--source-tree", required=True)
    args = parser.parse_args()
    root, evidence = args.product.resolve(), args.output.resolve()
    require(git(root, "rev-parse", "HEAD") == args.source_sha and git(root, "rev-parse", "HEAD^{tree}") == args.source_tree, "Product source does not match both pins")
    evidence.mkdir(parents=True, exist_ok=True)
    paths = json.loads(args.receipt.read_text())["toolchain"]
    tools = Path(paths["android_sdk_root"]) / "build-tools" / "35.0.1"
    engine = paths["godot_bin"]
    java = Path(paths["java_home"])
    template_dir = Path(paths["template_dir"])
    original = root / "prototype"
    names = [f"assets/characters/marcus_quality_{i}.glb" for i in range(4)]
    names += [f"assets/monuments/colosseum/colosseum_{part}.glb" for part in PARTS]
    names += ["assets/monuments/colosseum/colosseum_layout.json", "assets/characters/marcus_eye_calibration.json"]
    proof = {name: hash_file(original/name) for name in names}
    for name, pin in zip(names[:4], MARCUS_PINS, strict=True):
        require(proof[name] == pin, f"Reviewed Marcus asset changed: {name}; actual={proof[name]} expected={pin}")
    for name in names[4:10]:
        require(git(root,"hash-object","prototype/"+name)==git(root,"rev-parse","HEAD:prototype/"+name), f"Arena source changed: {name}")
    sys.path.insert(0,str(root/"tools"))
    spec = importlib.util.spec_from_file_location("imperathen_android_build",root/"tools/build_android_prototype.py")
    require(spec is not None and spec.loader is not None, "Missing canonical Android setup")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    args.scratch.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="arena-slice-",dir=args.scratch) as temporary:
        stage = Path(temporary)
        project = stage / "prototype"
        shutil.copytree(original, project, ignore=shutil.ignore_patterns(".godot", ".git", "android", "*.tmp", "*.bak"))
        for name in ("arena_qa.gd", "arena_qa.tscn", "arena_qa_launch_test.gd"):
            shutil.copyfile(HERE/name, project/name)
        make_qa_motion_test(original / "tests/marcus_arena_play_test.gd", project / "arena_qa_motion_test.gd")
        is_project = project / "project.godot"
        config = is_project.read_text()
        require(config.count('run/main_scene="res://main.tscn"')==1, "Unrecognized main scene")
        is_project.write_text(config.replace('run/main_scene="res://main.tscn"','run/main_scene="res://arena_qa.tscn"'))
        module.configure_copy(project, {"preset_section":"preset.0","abi":"arm64-v8a","template_dir":str(template_dir)}, "compatibility", PACKAGE)
        preset = project / "export_presets.cfg"
        config = module.read_config(preset)
        config.set("preset.0.options", "package/name", json.dumps("IMPERATHEN Arena QA"))
        exclusions = json.loads(config.get("preset.0","exclude_filter"))
        config.set("preset.0","exclude_filter",json.dumps(exclusions+",arena_qa_launch_test.gd,arena_qa_motion_test.gd"))
        with preset.open("w",encoding="utf-8") as handle:
            config.write(handle,space_around_delimiters=False)
        env = dict(os.environ, GODOT_SILENCE_ROOT_WARNING="1", IMPERATHEN_ISOLATED_TEST="1",
                   IMPERATHEN_REQUIRE_MARCUS="1", JAVA_HOME=str(java), GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android",
                   GODOT_ANDROID_KEYSTORE_DEBUG_PATH=str(stage/"qa-debug.jks"), GODOT_ANDROID_KEYSTORE_DEBUG_USER="arena-qa")
        env.pop("IMPERATHEN_EXPECTED_SIGNER_SHA256",None)
        env["PATH"] = str(java/"bin") + os.pathsep + env.get("PATH",os.defpath)
        module.write_isolated_settings(stage,{"sdk_root":paths["android_sdk_root"],"java_home":str(java)},env)
        setup=[str(java/"bin/keytool"),"-genkeypair","-noprompt","-keystore",env["GODOT_ANDROID_KEYSTORE_DEBUG_PATH"],
               "-storepass:env","GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD","-keypass:env","GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD",
               "-alias","arena-qa","-keyalg","RSA","-keysize","3072","-validity","365","-dname","CN=IMPERATHEN Arena private QA"]
        command(setup,project,env,evidence/"qa-key.log",60)
        base=[engine,"--headless","--path",str(project)]
        # The first scan can create extracted embedded texture files for tracked
        # GLBs. Retain its complete log. Require a second clean scan and test
        # the resulting exact export project before any APK can be promoted.
        command([*base,"--import","--quit"],project,env,evidence/"import-materialize.log",1050)
        command([*base,"--import","--quit"],project,env,evidence/"import.log",480,clean_engine=True)
        for test,mark in (("res://arena_qa_motion_test.gd","MARCUS_ARENA_QA_NATIVE 26/26"),("res://arena_qa_launch_test.gd","ARENA_QA_LAUNCH_PASS")):
            command([*base,"--fixed-fps","60","--script",test],project,env,evidence/(Path(test).stem+".log"),240,clean_engine=True,marker=mark)
        command([*base,"--quit-after","180"],project,env,evidence/"startup.log",90,clean_engine=True)
        draft = stage/"ArenaQA.apk"
        command([*base,"--export-debug","Android ARM64",str(draft)],project,env,evidence/"export.log",900,clean_engine=True)
        info=command([str(tools/"aapt"),"dump","badging",str(draft)],project,env,evidence/"android-manifest.log",45)
        require("application-label:'IMPERATHEN Arena QA'" in info, "APK does not identify itself as Arena QA")
        expected_code=config.get("preset.0.options","version/code")
        expected_name=json.loads(config.get("preset.0.options","version/name"))
        require(f"package: name='{PACKAGE}' versionCode='{expected_code}' versionName='{expected_name}'" in info, "Final manifest package or source version mismatch")
        require(re.search(r"^native-code:\s+'arm64-v8a'\s*$",info,re.M) is not None, "APK not restricted to its ARM64 target")
        signer=command([str(tools/"apksigner"),"verify","--print-certs",str(draft)],project,env,evidence/"signer.log",120)
        signature=re.findall(r"certificate SHA-256 digest: ([0-9a-f]{64})",signer)
        require(len(signature)==1, "Unexpected verified signer identity")
        command([str(tools/"zipalign"),"-c","-P","16","4",str(draft)],project,env,evidence/"alignment.log",120)
        with zipfile.ZipFile(draft) as apk:
            actual=set(apk.namelist())
            require(len(actual)==len(apk.namelist()) and apk.testzip() is None, "Invalid or damaged ZIP payload")
            require("lib/arm64-v8a/libgodot_android.so" in actual and "assets/project.binary" in actual, "Missing ARM64 engine or binary Godot project")
            with apk.open("lib/arm64-v8a/libgodot_android.so") as lib:
                elf=lib.read(64)
            require(len(elf)>=20 and elf[:6]==b"\x7fELF\x02\x01" and int.from_bytes(elf[18:20],"little")==183, "Godot library is not native AArch64")
            require(apk.read("assets/project.binary").startswith(b"ECFG"), "Invalid native project payload")
            require("assets/arena_qa.tscn.remap" in actual or "assets/arena_qa.tscn" in actual, "Missing QA launcher")
            for name in names:
                stored="assets/"+name
                if not name.endswith(".glb"):
                    require(stored in actual and hashlib.sha256(apk.read(stored)).hexdigest()==proof[name], f"APK omitted or changed resource {name}")
                else:
                    imp=project/(name+".import")
                    refs=re.findall(r'^path(?:\.[^=]+)?="res://([^"\n]+)"',imp.read_text(),re.M)
                    present=[ref for ref in refs if "assets/"+ref in actual]
                    require(present and stored+".import" in actual, f"APK omitted imported resource {name}")
                    for ref in present:
                        require(hashlib.sha256(apk.read("assets/"+ref)).hexdigest()==hash_file(project/ref), f"APK changed imported resource {name}")
        checked=evidence/f"IMPERATHEN-Arena-QA-{args.source_sha[:8]}-arm64.apk"
        shutil.copyfile(draft,checked)
        require(hash_file(draft)==hash_file(checked), "APK readback changed after copy")
        status={"scope":"standalone Marcus arena QA, no story content acceptance", "source_commit":args.source_sha,"source_tree":args.source_tree,
                "package":PACKAGE,"abi":"arm64-v8a","package_version_code":int(expected_code),"package_version_name":expected_name,
                "apk":checked.name,"apk_sha256":hash_file(checked),"apk_bytes":checked.stat().st_size,"signer_sha256":signature[0],
                "source_assets":proof,"godot_startup_test":"passed Linux headless", "android_physical_test":"not_run",
                "full_game_gates":"not run by this independent slice; refer to canonical snapshot", "release_approved":False}
        (evidence/"arena-qa-receipt.json").write_text(json.dumps(status,indent=2)+"\n")
        print("ARENA_QA_APK_VERIFIED", json.dumps(status,sort_keys=True), flush=True)


if __name__ == "__main__":
    main()
