#!/usr/bin/env python3
"""Run the unchanged, byte-pinned IMPERATHEN recipe on its canonical source.

The machine executing a job and the GitHub product revision are separate facts.
This adapter never rewrites CI_* identity and never turns a diagnostic execution
into GitHub/GitLab parity, a release approval, or a physical-device result.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import uuid

import yaml


HERE = Path(__file__).resolve().parent


def _module(name: str, path: Path):
    specification = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(specification)
    specification.loader.exec_module(module)
    return module


LEGACY = _module("imperathen_original_workflow", HERE / "gitlab_nullstand.py")
PARITY = _module("imperathen_cloud_source_parity", HERE / "source_parity.py")
REPOSITORY = "Ullmann27/Imperathen"
GITHUB_URL = "https://github.com/" + REPOSITORY
GITLAB_URL = "https://gitlab.com/" + REPOSITORY
SHA1 = re.compile(r"[0-9a-f]{40}")
SHA256 = re.compile(r"[0-9a-f]{64}")
RECIPES = {
    "release": {
        "path": ".github/workflows/fold7-city-apk.yml",
        "sha256": "7844e1b4ff7a0f1480c09e0480d17d18df22101ebf563d62871d88021857da29",
        "jobs": {"build": "real-city-arm64-qa-apk", "visual": "actual-city-visual-review"},
        "execution_blocker": None,
    },
    "playable-snapshot": {
        "path": ".github/workflows/fold7-playable-snapshot.yml",
        "sha256": "e90f7e6beb06ef7195aa816b8ef5a7e3d182a62629f6a273b97c55cf4c60a26a",
        "jobs": {"build": "real-city-arm64-qa-apk"},
        "execution_blocker": None,
    },
}
SAFE_ENV = {
    "PATH", "HOME", "LANG", "LC_ALL", "TZ", "TMPDIR", "SSL_CERT_FILE", "SSL_CERT_DIR",
    # Keep the host's existing network route without selecting or logging proxies.
    "HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "NO_PROXY",
    "http_proxy", "https_proxy", "all_proxy", "no_proxy",
    "JAVA_HOME", "JAVA_HOME_17_X64", "ANDROID_HOME", "ANDROID_SDK_ROOT",
    "CI", "GITLAB_CI", "CI_PROJECT_ID", "CI_PROJECT_DIR", "CI_PROJECT_URL", "CI_API_V4_URL",
    "CI_COMMIT_SHA", "CI_COMMIT_REF_NAME", "CI_PIPELINE_ID", "CI_PIPELINE_URL", "CI_JOB_ID", "CI_JOB_URL",
    "RENDER", "RENDER_GIT_COMMIT", "RENDER_GIT_BRANCH", "RENDER_GIT_REPO_SLUG", "RENDER_SERVICE_ID",
}
MARCUS_STEP_HASHES = {
    "67ce3979b98a9b40dbb1cda5c97a3d16b4894241bcaf12ebdc5d18ac0cd68e50",
    "0c019c2157e114a6a79b51cdeae58f62678fbd703f9317646b8e503532ec7368",
}
MARCUS_INSTALLER_SHA256 = "4401ee5d6eefb6e79b612ed3c8f00226b25a370a41c12e371502a8b2923a284a"


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def git(root: Path, *args: str) -> str:
    return PARITY.git(root, *args).decode("utf-8").strip()


def sha256(path: Path) -> str:
    return LEGACY.file_digest(path)


def provider_identity(provider: str, root: Path, environment: dict[str, str]) -> dict:
    """Read existing provider facts; never manufacture another provider's IDs."""
    control = environment.get("CI_COMMIT_SHA", "")
    if provider == "gitlab":
        require(environment.get("GITLAB_CI") == "true"
                and environment.get("CI_PROJECT_ID") == "89577832"
                and environment.get("CI_API_V4_URL") == "https://gitlab.com/api/v4"
                and environment.get("CI_PROJECT_URL") == GITLAB_URL,
                "Expected the actual IMPERATHEN GitLab project context")
        require(environment.get("RENDER") != "true" and environment.get("GITHUB_ACTIONS") != "true",
                "Conflicting CI provider identity")
        require(bool(SHA1.fullmatch(control)), "Missing actual CI control commit")
        for key in ("CI_JOB_ID", "CI_PIPELINE_ID"):
            require(bool(re.fullmatch(r"[1-9][0-9]*", environment.get(key, ""))), "Invalid " + key)
        require(environment.get("CI_JOB_URL") == GITLAB_URL + "/-/jobs/" + environment["CI_JOB_ID"],
                "GitLab job URL does not match its actual project/job ID")
        require(environment.get("CI_PIPELINE_URL") == GITLAB_URL + "/-/pipelines/" + environment["CI_PIPELINE_ID"],
                "GitLab pipeline URL does not match its actual project/pipeline ID")
        directory = Path(environment.get("CI_PROJECT_DIR", "")).resolve()
        require(environment.get("CI_PROJECT_DIR") and directory.is_dir(), "Actual CI control checkout is missing")
        require(git(directory, "rev-parse", "HEAD") == control, "CI control checkout differs from CI_COMMIT_SHA")
        return {"provider": "gitlab", "ci_control_commit": control,
                "ci_control_tree": git(directory, "rev-parse", "HEAD^{tree}"),
                "project_id": "89577832", "pipeline_id": environment["CI_PIPELINE_ID"],
                "pipeline_url": environment["CI_PIPELINE_URL"], "job_id": environment["CI_JOB_ID"],
                "job_url": environment["CI_JOB_URL"], "same_commit_dual_platform_acceptance": False}
    if provider == "render":
        require(environment.get("RENDER") == "true"
                and environment.get("RENDER_GIT_REPO_SLUG") == REPOSITORY,
                "Expected an actual IMPERATHEN Render source context")
        control = environment.get("RENDER_GIT_COMMIT", "")
        service = environment.get("RENDER_SERVICE_ID", "")
        require(bool(SHA1.fullmatch(control)) and bool(re.fullmatch(r"srv-[a-z0-9]+", service)),
                "Missing actual Render commit or service identity")
        require(environment.get("GITLAB_CI") != "true" and environment.get("GITHUB_ACTIONS") != "true",
                "Conflicting CI provider identity")
        return {"provider": "render", "ci_control_commit": control, "service_id": service,
                "service_url": "https://dashboard.render.com/web/" + service,
                "same_commit_dual_platform_acceptance": False}
    require(provider == "local", "Unknown execution provider")
    require(all(environment.get(key) != "true" for key in ("GITLAB_CI", "GITHUB_ACTIONS", "RENDER")),
            "A CI execution cannot be relabeled as a local ChatGPT run")
    return {"provider": "local_chatgpt", "ci_control_commit": None, "ci_run": False,
            "local_execution_id": str(uuid.uuid4()), "same_commit_dual_platform_acceptance": False}


def source_receipt(root: Path, expected: str, provider: dict) -> dict:
    require(bool(SHA1.fullmatch(expected)), "A complete canonical GitHub commit is required")
    remote = git(root, "remote", "get-url", "origin")
    require(remote in (GITHUB_URL, GITHUB_URL + ".git"), "Product checkout origin must be canonical GitHub")
    tree = PARITY.github_tree(REPOSITORY, expected)
    identity = PARITY.source_identity(root, expected, tree)
    require(not git(root, "ls-files", "--others", "--exclude-standard"), "Fresh product checkout has untracked source files")
    require(not (root / "prototype/.godot").exists(), "Fresh execution cannot reuse an earlier engine import")
    require(not (root / "artifacts").exists(), "Fresh execution cannot reuse prior artifacts")
    materialized = PARITY.inspect_materialized(root, identity)
    if provider["provider"] == "render":
        require(provider["ci_control_commit"] == expected, "Render control/source commits differ")
    # A controller may invoke this file, but only byte-identical canonical tools.
    tool_hashes = {}
    for name in ("cloud_workflow.py", "gitlab_nullstand.py", "source_parity.py"):
        actual = LEGACY.regular(root, "tools/ci/" + name)
        require(sha256(actual) == sha256(HERE / name), "Controller used stale tooling: " + name)
        tool_hashes["tools/ci/" + name] = sha256(actual)
    return {"schema_version": 1, "schema": "imperathen.cloud-workflow/v1", **provider,
            "repository": REPOSITORY, "product_source_commit": expected, "product_source_tree": tree,
            "github_commit_tree_readback": True, "tracked_bytes_verified": True,
            "source_tree_entries_sha256": identity["tree_entries_sha256"],
            "source_entry_count": identity["entry_count"], "materialized_git_inputs": materialized,
            "tool_source_sha256": tool_hashes, "external_inputs_complete": False,
            "created_at_utc": datetime.now(timezone.utc).isoformat(),
            "release_approved": False, "physical_device_test": "not_run"}


def recipe(root: Path, name: str, kind: str, *, execute: bool) -> tuple[dict, dict]:
    require(name in RECIPES, "Unknown recipe")
    spec = RECIPES[name]
    data = LEGACY.regular(root, spec["path"]).read_bytes()
    require(hashlib.sha256(data).hexdigest() == spec["sha256"], "Workflow bytes changed; deliberate recipe review is required")
    value = yaml.safe_load(data)
    require(set(value.get("jobs", {})) == set(spec["jobs"].values()), "Unexpected recipe job set")
    require(kind in spec["jobs"], "Recipe does not define the requested job")
    for job in value["jobs"].values():
        require(type(job.get("timeout-minutes")) is int and job["timeout-minutes"] > 0, "Missing recipe deadline")
        for step in job["steps"]:
            action = step.get("uses")
            require(action in (None, LEGACY.CHECKOUT, LEGACY.DOWNLOAD, LEGACY.UPLOAD), "Unimplemented workflow action")
            if not action:
                require(isinstance(step.get("run"), str) and step.get("shell", "bash") == "bash"
                        and "${{" not in step["run"], "Shell block needs a reviewed translation")
            require(step.get("if") in (None, "always()", "success()"), "Unimplemented workflow condition")
    if execute:
        require(spec["execution_blocker"] is None, str(spec["execution_blocker"]))
    return spec, value["jobs"][spec["jobs"][kind]]


def job_environment(root: Path, job: dict, receipt: dict, temporary: Path,
                    inherited: dict[str, str], name: str) -> dict[str, str]:
    environment = {key: inherited[key] for key in SAFE_ENV if key in inherited}
    environment.update({"GITHUB_WORKSPACE": str(root), "GITHUB_SHA": receipt["product_source_commit"],
                        "GITHUB_ENV": str(temporary / "workflow.env"), "RUNNER_TEMP": str(temporary),
                        "PYTHONDONTWRITEBYTECODE": "1"})
    for key, value in job.get("env", {}).items():
        expected = "${{ secrets.IMPERATHEN_" + key + " }}"
        if key.startswith("UPDATE_") and value == expected and name == "release":
            environment[key] = inherited.get("IMPERATHEN_" + key, "")
        elif "${{" not in str(value):
            environment[key] = str(value)
        else:
            raise ValueError("Unreviewed or historical secret mapping: " + key)
    signing = [bool(environment.get("UPDATE_" + key)) for key in LEGACY.SIGNING]
    require(not any(signing) or all(signing), "All four original signing inputs or none are required")
    if name != "release":
        require(not any(inherited.get("IMPERATHEN_UPDATE_" + key) for key in LEGACY.SIGNING),
                "A test snapshot must not use the installed application's signing identity")
    return environment


def step_environment(step: dict, environment: dict) -> dict:
    output = dict(environment)
    for key, value in step.get("env", {}).items():
        require("${{" not in str(value), "Unimplemented step credential mapping: " + key)
        output[key] = str(value)
    return output


def probe(command: list[str], environment: dict | None = None) -> str:
    result = subprocess.run(command, env=environment, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=45, check=False)
    require(result.returncode == 0, "Required tool probe failed: " + Path(command[0]).name)
    require(len(result.stdout) <= 100_000, "Unexpected tool probe output")
    return result.stdout.strip()


def toolchain_receipt(path: Path, root: Path, *, versions: bool = True) -> dict:
    """Re-read the installed bytes and complete SDK/JDK closures, not just wrappers."""
    require(path.is_file() and not path.is_symlink(), "Toolchain receipt is missing or is a symlink")
    value = LEGACY.read_json(path.read_bytes())
    require(value.get("schema_version") == 1 and value.get("repository") == REPOSITORY,
            "Toolchain receipt belongs to another project or schema")
    lock = LEGACY.regular(root, "config/local-android-toolchain.json")
    require(value.get("toolchain_lock_sha256") == sha256(lock), "Toolchain receipt uses another source lock")
    pins = LEGACY.read_json(lock.read_bytes())
    provenance = value.get("tools", {})
    sdk_lock = LEGACY.regular(root, pins["android_sdk_lock"])
    sdk_pins = LEGACY.read_json(sdk_lock.read_bytes())
    require(provenance.get("jdk", {}).get("original") == pins.get("jdk")
            and provenance.get("templates", {}).get("original") == pins.get("godot_templates")
            and provenance.get("engine", {}).get("original") == pins.get("godot_engine")
            and provenance.get("sdk", {}).get("original") == sdk_pins
            and value.get("complete") is True,
            "Installed tool provenance differs from the original pinned archives")
    files = value.get("files")
    require(isinstance(files, list) and bool(files), "Toolchain byte manifest is empty")
    seen = {}
    for record in files:
        require(isinstance(record, dict) and isinstance(record.get("path"), str), "Invalid toolchain file entry")
        original = Path(record["path"])
        require(original.is_absolute() and original.is_file(), "Toolchain file is missing")
        target = original.resolve()
        require(not target.is_relative_to(root.resolve()), "Toolchain files must remain outside product source")
        require(str(original) not in seen and type(record.get("bytes")) is int and record["bytes"] >= 0
                and isinstance(record.get("sha256"), str) and bool(SHA256.fullmatch(record["sha256"])),
                "Duplicate or invalid toolchain byte entry")
        require(target.stat().st_size == record["bytes"] and sha256(target) == record["sha256"],
                "Installed toolchain bytes changed: " + original.name)
        seen[str(original)] = record
    resolved_files = {str(Path(name).resolve()) for name in seen}
    paths = value.get("toolchain", {})
    require(isinstance(paths, dict), "Toolchain paths are missing")
    for key in ("godot_bin", "template_dir", "java_home", "android_sdk_root"):
        require(isinstance(paths.get(key), str) and Path(paths[key]).is_absolute(), "Missing absolute toolchain path: " + key)
    godot = Path(paths["godot_bin"]).resolve()
    templates, java, sdk = (Path(paths[key]).resolve() for key in ("template_dir", "java_home", "android_sdk_root"))
    required = [godot, *(templates / name for name in ("android_debug.apk", "android_release.apk", "version.txt")),
                *(java / "bin" / name for name in ("java", "javac", "keytool")), java / "lib/modules",
                *(sdk / "build-tools/35.0.1" / name for name in ("apksigner", "aapt", "source.properties", "lib/apksigner.jar")),
                sdk / "platforms/android-35/android.jar"]
    require(all(str(item.resolve()) in resolved_files for item in required), "Required toolchain payload is not byte-bound")
    for directory in (templates, java, sdk):
        require(directory.is_dir() and not directory.is_relative_to(root.resolve()), "Invalid toolchain directory")
        for item in directory.rglob("*"):
            require(not item.is_symlink() or item.resolve().is_relative_to(directory), "Toolchain symlink escapes its pinned closure")
            if item.is_file():
                require(str(item.resolve()) in resolved_files, "Incomplete toolchain closure: " + str(item.relative_to(directory)))
    require((templates / "version.txt").read_text().strip() == "4.7.2.stable", "Android template version differs")
    properties = (sdk / "build-tools/35.0.1/source.properties").read_text()
    require(bool(re.search(r"^Pkg\.Revision\s*=\s*35\.0\.1\s*$", properties, re.MULTILINE)), "Android build-tools version differs")
    observed = {}
    if versions:
        observed["godot"] = probe([str(godot), "--version"])
        require(observed["godot"].startswith("4.7.2.stable.official."), "Expected the official Godot 4.7.2 engine")
        observed["java"] = probe([str(java / "bin/java"), "-version"])
        observed["javac"] = probe([str(java / "bin/javac"), "-version"])
        require(bool(re.search(r'version "17[.\"]', observed["java"])) and observed["javac"].startswith("javac 17."),
                "The reused Android toolchain requires JDK 17")
        require(pins["jdk"]["version"] in observed["java"], "Installed JDK differs from the exact source version pin")
    return {"receipt_path": str(path), "receipt_sha256": sha256(path), "files": list(seen.values()),
            "file_count": len(seen), "total_bytes": sum(item["bytes"] for item in seen.values()),
            "toolchain": {"godot_bin": str(godot), "template_dir": str(templates),
                          "java_home": str(java), "android_sdk_root": str(sdk)},
            "system_tools": value.get("system_tools", {}), "versions": observed,
            "scope": "declared bytes plus complete installed JDK/SDK/templates; host OS is not a hermetic image"}


def prerequisites(toolchain: dict, names: tuple[str, ...], environment: dict) -> dict:
    records = {str(Path(row["path"]).resolve()): row for row in toolchain["files"]}
    observed = {}
    declared = toolchain["system_tools"]
    for name in names:
        configured = declared.get(name)
        executable = shutil.which(name, path=environment.get("PATH")) if not name.startswith("/") else name
        require(executable is not None, "Required host tool is unavailable: " + name)
        path = Path(executable).resolve()
        if configured is not None:
            require(isinstance(configured, str) and Path(configured).resolve() == path, "Host PATH differs from tool receipt: " + name)
        require(str(path) in records and sha256(path) == records[str(path)]["sha256"], "Host tool is not byte-bound: " + name)
        observed[name] = {"path": str(path), "sha256": records[str(path)]["sha256"]}
    return observed


def marcus_blender_step(step: dict, root: Path, environment: dict, toolchain: dict,
                       *, allow_installer_fallback: bool = False) -> tuple[str, dict] | None:
    """Reuse a verified host installation, retaining the exact authored export and validation."""
    script = step.get("run", "")
    original_hash = hashlib.sha256(script.encode()).hexdigest()
    require(original_hash in MARCUS_STEP_HASHES, "Marcus workflow step bytes changed; review the translation")
    installer = LEGACY.regular(root, "tools/characters/install_marcus_blender.sh")
    require(sha256(installer) == MARCUS_INSTALLER_SHA256,
            "Marcus Blender installer bytes changed; review the required version")
    receipt_path = Path(toolchain.get("receipt_path", ""))
    receipt_hash = toolchain.get("receipt_sha256", "")
    require(receipt_path.is_absolute() and receipt_path.is_file() and not receipt_path.is_symlink(),
            "Marcus host toolchain receipt is missing")
    require(bool(SHA256.fullmatch(receipt_hash)) and sha256(receipt_path) == receipt_hash,
            "Marcus host toolchain receipt changed")
    observed = prerequisites(toolchain, ("blender",), environment)
    executable = observed["blender"]["path"]
    version = probe([executable, "--version"], environment)
    banner = version.splitlines()[0:1]
    if (allow_installer_fallback and banner != ["Blender 4.3.2"] and len(banner) == 1
            and re.fullmatch(r"Blender [0-9]+\.[0-9]+\.[0-9]+", banner[0])):
        # A verified distribution Blender can serve other recipe steps. Marcus
        # still runs the unchanged official 4.3.2 installer on this host.
        return None
    require(banner == ["Blender 4.3.2"], "Marcus requires exactly Blender 4.3.2")
    expression = (
        "import bpy,numpy,json,io_scene_gltf2; "
        "bpy.ops.preferences.addon_enable(module='io_scene_gltf2'); "
        "print('IMPERATHEN_MARCUS_BLENDER_PROBE '+json.dumps({"
        "'version':list(bpy.app.version),'version_string':bpy.app.version_string,"
        "'numpy_version':numpy.__version__,"
        "'numpy_dot':int(numpy.dot(numpy.arange(4,dtype=numpy.int32),numpy.arange(4,dtype=numpy.int32))),"
        "'gltf_exporter':bpy.ops.export_scene.gltf.get_rna_type().identifier},sort_keys=True))"
    )
    probe_command = [executable, "--background", "--factory-startup", "--disable-autoexec",
                     "--python-exit-code", "1", "--python-expr", expression]
    output = probe(probe_command, environment)
    prefix = "IMPERATHEN_MARCUS_BLENDER_PROBE "
    lines = [line[len(prefix):] for line in output.splitlines() if line.startswith(prefix)]
    require(len(lines) == 1, "Marcus Blender capability probe is missing or ambiguous")
    capabilities = LEGACY.read_json(lines[0].encode())
    require(isinstance(capabilities, dict)
            and capabilities.get("version") == [4, 3, 2] and capabilities.get("version_string") == "4.3.2"
            and isinstance(capabilities.get("numpy_version"), str) and bool(capabilities["numpy_version"])
            and type(capabilities.get("numpy_dot")) is int and capabilities["numpy_dot"] == 14
            and capabilities.get("gltf_exporter") == "EXPORT_SCENE_OT_gltf",
            "Marcus Blender capability probe did not confirm the required native exporter and modules")
    runner = Path(environment.get("RUNNER_TEMP", ""))
    require(runner.is_absolute() and runner.is_dir() and not runner.is_symlink()
            and not runner.resolve().is_relative_to(root.resolve()), "Invalid Marcus temporary tool directory")
    original_prefix = 'set -euo pipefail\nbash tools/characters/install_marcus_blender.sh "$RUNNER_TEMP/marcus-blender"\n'
    require(script.startswith(original_prefix), "Marcus installer prefix changed")
    # Fresh mkdir/ln fail rather than overwrite a pre-existing directory or tool.
    # The complete exporter, validators, output paths and environment update stay verbatim.
    replacement = ('set -euo pipefail\nmkdir -- "$RUNNER_TEMP/marcus-blender"\n'
                   + 'ln -s -- ' + shlex.quote(executable) + ' "$RUNNER_TEMP/marcus-blender/blender"\n')
    translated = replacement + script[len(original_prefix):]
    return translated, {
        "original_step_sha256": original_hash, "installer_sha256": MARCUS_INSTALLER_SHA256,
        "toolchain_receipt_sha256": receipt_hash, "host_tools": observed, "blender_version": version,
        "blender_probe": capabilities, "probe_command": probe_command,
        "probe_output_sha256": hashlib.sha256(output.encode()).hexdigest(),
        "executed_script_sha256": hashlib.sha256(translated.encode()).hexdigest(),
        "translation": "Reused byte-bound Blender 4.3.2 host installation; authored export and validation retained",
        "official_archive_download_verified": False, "product_gate_removed": False,
    }


def infrastructure_step(step: dict, root: Path, environment: dict, toolchain: dict) -> tuple[str, dict] | None:
    """Translate reviewed infrastructure only; retain every product command."""
    title = step.get("name")
    script = step.get("run", "")
    if title == "Build the distinct authored Marcus family":
        return marcus_blender_step(step, root, environment, toolchain, allow_installer_fallback=True)
    evidence = {"original_step_sha256": hashlib.sha256(script.encode()).hexdigest(),
                "toolchain_receipt_sha256": toolchain["receipt_sha256"], "product_gate_removed": False}
    if title == "Install official checksum-verified Godot engine and Android templates":
        paths = toolchain["toolchain"]
        environment.update({"GODOT_BIN": paths["godot_bin"], "TEMPLATE_DIR": paths["template_dir"]})
        evidence["translation"] = "Reused freshly byte/version-verified official engine and complete Android templates"
        return "", evidence
    if title in ("Install Blender and verified glTF dependencies", "Verify Android-safe vegetation in a real Compatibility framebuffer"):
        if title.startswith("Install Blender"):
            packages = "blender python3-numpy python3-scipy python3-pil ffmpeg"
            evidence["host_tools"] = prerequisites(toolchain, ("blender", "ffmpeg", "/usr/bin/python3"), environment)
            evidence["python_modules"] = probe(["/usr/bin/python3", "-c",
                "import numpy,scipy,PIL; print(numpy.__version__,scipy.__version__,PIL.__version__)"], environment)
        else:
            packages = "xvfb xauth libgl1-mesa-dri"
            evidence["host_tools"] = prerequisites(toolchain, ("xvfb-run", "Xvfb", "xauth", "glxinfo"), environment)
            evidence["mesa_probe"] = probe(["xvfb-run", "-a", "glxinfo", "-B"], environment)
        prefix = "set -euo pipefail\nsudo apt-get update -q\nsudo apt-get install -y --no-install-recommends " + packages + "\n"
        require(script.startswith(prefix), "Infrastructure prefix changed; review the translation")
        # The Blender module probe / complete real framebuffer gate remain verbatim.
        remaining = "set -euo pipefail\n" + script[len(prefix):]
        evidence["translation"] = "Verified existing host prerequisites replace the two exact apt commands"
        evidence["executed_script_sha256"] = hashlib.sha256(remaining.encode()).hexdigest()
        return remaining, evidence
    if title == "Real framebuffer rendering setup":
        evidence["host_tools"] = prerequisites(toolchain, ("blender", "/usr/bin/python3", "xvfb-run", "Xvfb", "xauth", "glxinfo"), environment)
        evidence["python_modules"] = probe(["/usr/bin/python3", "-c", "import numpy,scipy,PIL; print(numpy.__version__,scipy.__version__,PIL.__version__)"], environment)
        evidence["mesa_probe"] = probe(["xvfb-run", "-a", "glxinfo", "-B"], environment)
        environment["GODOT_BIN"] = toolchain["toolchain"]["godot_bin"]
        for path in ("artifacts/visual", "prototype/assets/world"):
            (root / path).mkdir(parents=True, exist_ok=True)
        evidence["translation"] = "Verified host graphics prerequisites and official Godot replace this setup-only step"
        return "", evidence
    return None


def candidate_world_quality(root: Path, apk: Path, source: str, build: dict) -> str:
    world_quality = _module("imperathen_world_quality", root / "tools/imperathen_delivery_quality.py")
    world_receipt = LEGACY.regular(root, apk.with_suffix(".world-quality.json").relative_to(root).as_posix())
    return world_quality.verify(world_receipt, source, build.get("motion_source_fingerprint"),
                                root / world_quality.APPROVALS)


def verify_candidate(root: Path, receipt: dict, name: str) -> dict:
    """Read the existing builder's verified output; do not certify a dummy APK."""
    if name == "release":
        LEGACY.check_release_gate_receipt(root)
    mobile = root / "artifacts/mobile"
    apks = list(mobile.glob("IMPERATHEN-*.apk"))
    require(len(apks) == 1, "Expected exactly one new APK")
    apk = LEGACY.regular(root, apks[0].relative_to(root).as_posix())
    build_path = apk.with_suffix(".build.json")
    build = LEGACY.read_json(LEGACY.regular(root, build_path.relative_to(root).as_posix()).read_bytes())
    checksum = sha256(apk)
    expected_status = "verified_debug_apk" if name == "release" else "verified_test_snapshot_apk"
    require(build.get("status") == expected_status and build.get("source_commit") == receipt["product_source_commit"]
            and build.get("apk") == apk.name and build.get("apk_sha256") == checksum
            and build.get("apk_size_bytes") == apk.stat().st_size, "Builder receipt is stale or differs from actual APK")
    signing = build.get("signing_identity", {})
    require(signing.get("status") == "verified" and signing.get("apk_sha256") == checksum
            and isinstance(signing.get("signer_certificates_sha256"), list)
            and len(signing["signer_certificates_sha256"]) > 0
            and all(SHA256.fullmatch(x) for x in signing["signer_certificates_sha256"]),
            "Missing actual verified APK signing identity")
    validation = LEGACY.read_json(LEGACY.regular(root, apk.with_suffix(".validation.json").relative_to(root).as_posix()).read_bytes())
    require(validation.get("passed") is True, "Original APK validation did not pass")
    if name != "release":
        require(build.get("release_approved") is False and build.get("package") == "at.heinz.imperathen.qa"
                and build.get("update_compatible_with_installed_imperathen") is False
                and bool(SHA256.fullmatch(build.get("test_snapshot_evidence_sha256", ""))),
                "Snapshot identity/approval boundary changed")
        recovery = _module("snapshot_qa_recovery", root / "tools/ci/qa_signing_backup.py").validate(
            root, receipt["product_source_commit"])
        require(signing["signer_certificates_sha256"] == [recovery["qa_signer_sha256"]],
                "Snapshot APK signer differs from the preserved encrypted QA key")
        delivery = LEGACY.read_json(LEGACY.regular(root, "artifacts/mobile/DELIVERY_STATUS.json").read_bytes())
        capture_path = LEGACY.regular(root, "artifacts/test-snapshot/evolution-capture/capture-manifest.json")
        capture = LEGACY.read_json(capture_path.read_bytes())
        require(build.get("evolution_capture_manifest_sha256") == sha256(capture_path)
                and delivery.get("evolution_capture_manifest_sha256") == sha256(capture_path)
                and capture.get("status") == "captured_unreviewed" and capture.get("capture_completed") is True
                and capture.get("errors") == [] and capture.get("source_before") == capture.get("source_after")
                and capture.get("source_after", {}).get("source_commit") == receipt["product_source_commit"]
                and capture.get("source_after", {}).get("source_fingerprint") == build.get("motion_source_fingerprint"),
                "Snapshot APK and delivery must bind the exact current capture manifest")
        gate_path = LEGACY.regular(root, "artifacts/snapshot-motion/motion-gate.json")
        gate = LEGACY.read_json(gate_path.read_bytes())
        require(delivery.get("source_commit") == receipt["product_source_commit"]
                and delivery.get("source_fingerprint") == build.get("motion_source_fingerprint")
                and delivery.get("release_approved") is False
                and delivery.get("same_commit_dual_platform_acceptance") is False
                and delivery.get("motion_gate_sha256") == sha256(gate_path)
                and isinstance(delivery.get("open_motion_and_coverage_failures"), list)
                and delivery["open_motion_and_coverage_failures"] == gate.get("failures")
                and gate.get("source_commit") == receipt["product_source_commit"]
                and gate.get("source_fingerprint") == delivery["source_fingerprint"],
                "Snapshot must disclose the exact current motion and coverage failures")
    measured_quality = candidate_world_quality(root, apk, receipt["product_source_commit"], build)
    require(build.get("world_quality_sha256") == measured_quality,
            "World quality evidence must bind to the exact APK builder receipt")
    return {"path": apk.relative_to(root).as_posix(), "bytes": apk.stat().st_size, "sha256": checksum,
            "build_receipt_sha256": sha256(build_path), "world_quality_sha256": measured_quality, "signer_certificates_sha256": signing["signer_certificates_sha256"],
            "package": build["package"], "recipe": name, "release_approved": False,
            "physical_device_test": "not_run", "same_commit_dual_platform_acceptance": False}


def run_job(root: Path, name: str, kind: str, receipt: dict, output: Path,
            inherited: dict[str, str], toolchain: dict | None = None) -> int:
    spec, job = recipe(root, name, kind, execute=True)
    result = {**receipt, "recipe": name, "workflow": spec["path"], "workflow_sha256": spec["sha256"],
              "job": spec["jobs"][kind], "passed": False, "steps": [],
              "scope": "supplemental canonical-source execution; not a dual-platform acceptance"}
    module = LEGACY.source_module(root)
    output.mkdir(parents=True, exist_ok=False)
    report = output / "result.json"
    LEGACY.write_json(report, result)
    failed = False
    with tempfile.TemporaryDirectory(prefix="imperathen-cloud-") as folder:
        temporary = Path(folder)
        require(not temporary.resolve().is_relative_to(root), "Private temporary files must remain outside product source")
        (temporary / "workflow.env").touch(mode=0o600)
        environment = job_environment(root, job, receipt, temporary, inherited, name)
        if toolchain is not None:
            paths = toolchain["toolchain"]
            environment.update({"JAVA_HOME": paths["java_home"], "JAVA_HOME_17_X64": paths["java_home"],
                                "ANDROID_HOME": paths["android_sdk_root"], "ANDROID_SDK_ROOT": paths["android_sdk_root"]})
            environment["PATH"] = paths["java_home"] + "/bin" + os.pathsep + environment.get("PATH", os.defpath)
            LEGACY.write_json(output / "toolchain.json", toolchain)
            result["toolchain_receipt_sha256"] = toolchain["receipt_sha256"]
        api = None
        deadline = time.monotonic() + job["timeout-minutes"] * 60
        try:
            for index, step in enumerate(job["steps"]):
                title = step.get("name", step.get("uses"))
                entry = {"index": index, "name": title, "status": "skipped_after_required_failure"}
                result["steps"].append(entry)
                action = step.get("uses")
                if action == LEGACY.UPLOAD:
                    entry["status"] = "provider_artifact_collection_required"
                    entry["is_upload_or_release_confirmation"] = False
                    continue
                if failed and step.get("if") != "always()":
                    continue
                started = time.monotonic()
                print(f"IMPERATHEN_CLOUD_STEP {name}/{kind}/{index}: {title}", flush=True)
                try:
                    require(time.monotonic() < deadline, "Original workflow deadline exceeded")
                    if action == LEGACY.CHECKOUT:
                        entry["status"] = "canonical_github_source_verified"
                        continue
                    if title == LEGACY.WORKPLACE_STEP:
                        target = "artifacts/" + ("city" if kind == "build" else "visual") + "/workplaces/input-receipt.json"
                        LEGACY.write_json(root / target, LEGACY.stage_workplaces(root, module))
                        code = 0
                    elif title == LEGACY.REVIEWED_VOICE_STEP:
                        if api is None:
                            api = LEGACY.SnapshotAPI(LEGACY.regular(root, LEGACY.LOCK), temporary / "inputs")
                        voices = module.stage_voices(root, api, module.VOICE_RUN, temporary / "nullstand-reviewed-voices",
                                                     godot=environment.get("GODOT_BIN"),
                                                     evidence=root / "artifacts/voice/recovered-current")
                        voices["metadata_provenance"] = api.receipt()
                        LEGACY.write_json(root / "artifacts/voice/recovered-runtime-proof.json", voices)
                        code = 0
                    elif action == LEGACY.DOWNLOAD:
                        if api is None:
                            api = LEGACY.SnapshotAPI(LEGACY.regular(root, LEGACY.LOCK), temporary / "inputs")
                        value = LEGACY.download_artifacts(root, module, api, step["with"])
                        LEGACY.write_json(output / "inputs" / (str(step["with"]["run-id"]) + ".json"), value)
                        code = 0
                    else:
                        translated = infrastructure_step(step, root, environment, toolchain) if toolchain is not None else None
                        script = step["run"]
                        if translated is not None:
                            script, entry["infrastructure_translation"] = translated
                        code = LEGACY.execute_shell(script, root, step_environment(step, environment),
                                                    output / "logs" / f"{index:02d}.log", deadline) if script else 0
                        LEGACY.import_environment(temporary / "workflow.env", environment)
                    entry["exit_code"] = code
                    require(code == 0, "Original workflow step exited " + str(code))
                    entry["status"] = "passed"
                except Exception as error:
                    optional = step.get("continue-on-error") is True
                    entry["status"] = "original_optional_input_unavailable" if optional else "failed"
                    entry["error"] = f"{type(error).__name__}: {error}"
                    if not optional:
                        failed = True
                finally:
                    entry["elapsed_seconds"] = round(time.monotonic() - started, 3)
                    if api is not None:
                        LEGACY.write_json(output / "inputs/provenance.json", api.receipt())
                    LEGACY.write_json(report, result)
            if not failed and kind == "build":
                result["candidate"] = verify_candidate(root, receipt, name)
            if toolchain is not None:
                reread = toolchain_receipt(Path(toolchain["receipt_path"]), root, versions=False)
                require(reread["receipt_sha256"] == toolchain["receipt_sha256"], "Toolchain receipt changed during execution")
                result["toolchain_unchanged_after_execution"] = True
        except Exception as error:
            result["error"] = f"{type(error).__name__}: {error}"
            failed = True
        finally:
            result["passed"] = not failed
            result["release_approved"] = False
            result["same_commit_dual_platform_acceptance"] = False
            LEGACY.write_json(report, result)
    print("IMPERATHEN_CLOUD_" + ("TECHNICAL_JOB_PASS" if not failed else "BLOCKED"), flush=True)
    return int(failed)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--provider", choices=("gitlab", "render", "local"), required=True)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--expected-source-sha", required=True)
    parser.add_argument("--recipe", choices=tuple(RECIPES), required=True)
    parser.add_argument("--kind", choices=("build", "visual"), default="build")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--contract-only", action="store_true")
    parser.add_argument("--toolchain-receipt", type=Path)
    args = parser.parse_args()
    root, output = args.source_root.resolve(), args.output.resolve()
    try:
        require(not output.exists(), "Output already exists; do not reuse earlier evidence")
        context = provider_identity(args.provider, root, dict(os.environ))
        receipt = source_receipt(root, args.expected_source_sha, context)
        spec, _ = recipe(root, args.recipe, args.kind, execute=not args.contract_only)
        toolchain = toolchain_receipt(args.toolchain_receipt.resolve(), root) if args.toolchain_receipt else None
        if args.contract_only:
            output.mkdir(parents=True)
            LEGACY.write_json(output / "contract.json", {**receipt, "workflow": spec["path"],
                              "workflow_sha256": spec["sha256"], "execution_blocker": spec["execution_blocker"],
                              "scope": "canonical source and recipe contract only", "build_executed": False,
                              "game_tests_accepted": False, "apk_accepted": False})
            if toolchain is not None:
                LEGACY.write_json(output / "toolchain.json", toolchain)
            print("IMPERATHEN_CLOUD_CONTRACT_PASS (no build or release approval)")
            return 0
        return run_job(root, args.recipe, args.kind, receipt, output, dict(os.environ), toolchain)
    except Exception as error:
        print(f"IMPERATHEN_CLOUD_BLOCKED {type(error).__name__}: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
