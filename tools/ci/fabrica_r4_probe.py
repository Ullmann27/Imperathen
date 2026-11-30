#!/usr/bin/env python3
"""Manual, supplemental native Fabrica R4 probe on fresh canonical GitHub source.

This bounded fixture imports the exact production workplace inputs and scripts.
It does not execute the full game recipe, export an APK or grant release approval.
"""
from __future__ import annotations

from datetime import datetime, timezone
import importlib.util
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import traceback

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location("fabrica_r4_private_canonical", HERE / "canonical_source.py")
CS = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CS)
CI = CS.CI
# A private module instance keeps the already running canonical jobs unchanged.
PROBE_REF = "refs/heads/integration/aeterna-resume-r4-20261130"
CS.CANONICAL_REF = PROBE_REF
SOURCES = (
    "prototype/scripts/world/village/authored_workplace_catalog.gd",
    "prototype/scripts/world/village/authored_workplaces.gd",
    "prototype/scripts/visuals/gltf_vertex_colors.gd",
    "prototype/tests/fabrica_r4_runtime_test.gd",
    "prototype/tests/authored_workplace_bellows_test.gd",
    "tools/world/build_authored_workplaces.gd",
)
PROJECT = """config_version=5

[application]
config/name="IMPERATHEN supplemental Fabrica R4 native probe"

[physics]
common/physics_ticks_per_second=60

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
"""


def original_failure_pattern(source: Path):
    # check_prototype imports sibling tools; keep that original import path local.
    sys.path.insert(0, str(source / "tools"))
    try:
        return CI._module("fabrica_r4_original_check_rules", source / "tools/check_prototype.py").FAILURE
    finally:
        sys.path.pop(0)


def prepare_fixture(source: Path, fixture: Path, staged: dict, module) -> list[dict]:
    """Copy unchanged production bytes; no import cache or substitute geometry."""
    CI.require(not fixture.exists() and not fixture.is_symlink(), "Native fixture already exists")
    files = staged.get("files", [])
    CI.require(isinstance(files, list) and len(files) == 11, "All eleven workplace originals are required")
    paths = [*SOURCES, module.FABRICA_MANIFEST, *(record["path"] for record in files)]
    CI.require(len(set(paths)) == len(paths), "Duplicate native fixture input")
    inputs = [(relative, CI.LEGACY.regular(source, relative)) for relative in paths]
    fixture.mkdir()
    records = []
    for relative, original in inputs:
        target = fixture / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(original, target)
        checksum = CI.sha256(original)
        CI.require(CI.sha256(target) == checksum, "Native fixture copy differs: " + relative)
        records.append({"path": relative, "bytes": original.stat().st_size, "sha256": checksum})
    (fixture / "prototype/project.godot").write_text(PROJECT, encoding="utf-8")
    return records


def verify_fixture(fixture: Path, records: list[dict]) -> None:
    for record in records:
        path = CI.LEGACY.regular(fixture, record["path"])
        CI.require(path.stat().st_size == record["bytes"] and CI.sha256(path) == record["sha256"],
                   "Native execution changed an original input: " + record["path"])
    CI.require((fixture / "prototype/project.godot").read_text(encoding="utf-8") == PROJECT,
               "Native fixture configuration changed")


def run_logged(command: list[str], cwd: Path, environment: dict, log: Path,
               timeout: int, failure_pattern=None, marker: str | None = None) -> dict:
    """Keep original output and reject native errors even with process exit zero."""
    print("IMPERATHEN_FABRICA_R4_STEP " + log.stem, flush=True)
    started = datetime.now(timezone.utc).isoformat()
    error = None
    code = None
    with log.open("xb") as stream:
        try:
            result = subprocess.run(command, cwd=cwd, env=environment, stdout=stream,
                                    stderr=subprocess.STDOUT, timeout=timeout, check=False)
            code = result.returncode
        except (OSError, subprocess.TimeoutExpired) as failure:
            error = str(failure)
            stream.write(("\nPROBE_PROCESS_ERROR " + error + "\n").encode("utf-8"))
    content = log.read_text(encoding="utf-8", errors="replace")
    passed = (code == 0 and error is None
              and (failure_pattern is None or failure_pattern.search(content) is None)
              and (marker is None or marker in content))
    return {"command": command, "started_at_utc": started,
            "finished_at_utc": datetime.now(timezone.utc).isoformat(),
            "exit_code": code, "error": error, "passed": passed, "required_marker": marker,
            "log": log.name, "log_bytes": log.stat().st_size, "log_sha256": CI.sha256(log)}


def verify_engine(source: Path, tools: Path, receipt: Path, bootstrap) -> Path:
    """Reuse the original installer's complete engine byte verification."""
    pins = CI.LEGACY.read_json(CI.LEGACY.regular(source, "config/local-android-toolchain.json").read_bytes())
    installed = CI.LEGACY.read_json(receipt.read_bytes())
    CI.require(installed.get("provider") == "gitlab"
               and installed.get("toolchain_lock_sha256") == CI.sha256(source / "config/local-android-toolchain.json")
               and set(installed.get("tools", {})) == {"engine"}
               and installed.get("complete") is False,
               "Expected only the original pinned engine, not a claimed complete Android toolchain")
    checked = bootstrap.reusable(tools / "engine", tools / "receipts/engine.json", pins["godot_engine"])
    CI.require(checked is not None and checked == installed["tools"]["engine"],
               "Installed engine receipt differs from its actual byte closure")
    engine = tools / "engine/godot"
    CI.require(engine.is_file() and os.access(engine, os.X_OK), "Native engine is unavailable")
    return engine


def verify_native_report(path: Path) -> dict:
    result = CI.LEGACY.read_json(path.read_bytes())
    CI.require(result.get("passed") is True and result.get("failures") == []
               and type(result.get("checks")) is int and result["checks"] > 0,
               "Native report did not pass actual checks: " + path.name)
    for flag in ("render_accepted", "full_world_accepted", "android_accepted", "release_approved"):
        CI.require(result.get(flag) is False, "Focused native report overstates acceptance: " + flag)
    return {"path": path.name, "bytes": path.stat().st_size, "sha256": CI.sha256(path),
            "checks": result["checks"], "passed": True}


def execute(incoming: dict[str, str]) -> int:
    context = CI.provider_identity("gitlab", Path("."), incoming)
    control = Path(incoming["CI_PROJECT_DIR"]).resolve()
    environment = CS.execution_environment(incoming)
    output = control / "artifacts/fabrica-r4-native"
    CI.require(not output.exists() and not output.is_symlink(), "Probe evidence already exists")
    output.mkdir(parents=True)
    source = control / "fabrica-r4-canonical-source"
    fixture = control / "fabrica-r4-native-fixture"
    tools = control / "fabrica-r4-engine"
    cache = control / "fabrica-r4-downloads"
    state = control / "fabrica-r4-private-state"
    manifest = {**context, "schema": "imperathen.fabrica-r4-native-probe/v1",
                "scope": "supplemental_native_workplace_projection",
                "canonical_ref": PROBE_REF, "passed": False, "steps": [],
                "full_recipe_executed": False, "apk_built": False,
                "render_accepted": False, "full_world_accepted": False,
                "android_accepted": False, "release_approved": False,
                "same_commit_dual_platform_acceptance": False, "physical_device_test": "not_run"}

    def run(name, command, timeout, *, native=False, marker=None):
        record = run_logged(command, source, environment, output / (name + ".log"),
                            timeout, failure_pattern if native else None, marker)
        manifest["steps"].append(record)
        CI.require(record["passed"], "Required probe step failed: " + name)

    result_code = 1
    try:
        resolved = CS.checkout_fresh(source, environment)
        manifest["git_resolution"] = resolved
        for relative, controller in (
            ("tools/ci/fabrica_r4_probe.py", Path(__file__)),
            ("tools/ci/canonical_source.py", HERE / "canonical_source.py"),
        ):
            CI.require(CI.sha256(CI.LEGACY.regular(source, relative)) == CI.sha256(controller),
                       "Probe controller differs from the canonical source: " + relative)
        receipt = CI.source_receipt(source, resolved["resolved_commit"], context)
        CI.require(receipt["product_source_tree"] == resolved["resolved_tree"],
                   "Independent GitHub tree lookup differs from the actual fresh checkout")
        CI.LEGACY.write_json(output / "source.json", receipt)
        manifest.update({key: receipt[key] for key in
                         ("product_source_commit", "product_source_tree", "source_tree_entries_sha256")})
        module = CI._module("fabrica_r4_original_stager", source / "tools/integration/stage_nullstand_build_inputs.py")
        failure_pattern = original_failure_pattern(source)
        bootstrap = CI._module("fabrica_r4_original_bootstrap", source / "tools/ci/bootstrap_local_android.py")
        CI.LEGACY.regular(source, "tests/fabrica_r4_probe_test.py")
        run("adapter-controls", [sys.executable, "-B", "-m", "unittest",
                                "tests.fabrica_r4_probe_test", "-v"], 300)
        CI.require(re.search(r"^Ran [1-9][0-9]* tests? in ",
                             (output / "adapter-controls.log").read_text(), re.MULTILINE) is not None,
                   "Native probe control suite did not execute actual tests")
        module.fabrica_manifest(source)
        staged = CI.LEGACY.stage_workplaces(source, module)
        CI.LEGACY.write_json(output / "materialization.json", staged)
        inputs = prepare_fixture(source, fixture, staged, module)
        CI.LEGACY.write_json(output / "fixture-inputs.json", {
            "product_source_commit": receipt["product_source_commit"],
            "product_source_tree": receipt["product_source_tree"],
            "scope": "exact workplace source subset; supplemental native fixture",
            "files": inputs, "project_configuration": PROJECT,
            "release_approved": False})
        CI.require(not tools.exists() and not cache.exists() and not state.exists(),
                   "Native probe tools and private state must be fresh")
        tool_receipt = output / "engine-installation.json"
        run("engine-installation", [sys.executable, "-B", str(source / "tools/ci/bootstrap_local_android.py"),
             "--provider", "gitlab", "--tool-root", str(tools), "--download-cache", str(cache),
             "--receipt", str(tool_receipt), "--components", "engine"], 900)
        engine = verify_engine(source, tools, tool_receipt, bootstrap)
        for variable in ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"):
            location = state / variable.lower()
            location.mkdir(parents=True)
            environment[variable] = str(location)
        environment.update({"IMPERATHEN_ISOLATED_TEST": "1", "GODOT_SILENCE_ROOT_WARNING": "1"})
        project = fixture / "prototype"
        base = [str(engine), "--headless", "--path", str(project)]
        run("native-import", [*base, "--editor", "--import"], 1200, native=True)
        run("native-bake", [*base, "--script", str(fixture / "tools/world/build_authored_workplaces.gd")],
            600, native=True, marker="AUTHORED_WORKPLACES_BUILD PASS")
        CI.LEGACY.write_json(output / "validated-bake.json", module.validate_workplace_bake(fixture))
        for label, script, marker in (
            ("r4-runtime", "fabrica_r4_runtime_test.gd", "FABRICA_R4_RUNTIME PASS"),
            ("live-bellows", "authored_workplace_bellows_test.gd", "AUTHORED_WORKPLACE_BELLOWS PASS"),
        ):
            report = output / (label + ".json")
            run(label, [*base, "--fixed-fps", "60", "--script", "res://tests/" + script,
                        "--", "--report", str(report)], 600, native=True, marker=marker)
            manifest[label] = verify_native_report(report)
        verify_fixture(fixture, inputs)
        verify_engine(source, tools, tool_receipt, bootstrap)
        identity = CI.PARITY.source_identity(source, receipt["product_source_commit"], receipt["product_source_tree"])
        CI.PARITY.inspect_materialized(source, identity)
        CI.require(CS.remote_head(environment) == resolved["resolved_commit"],
                   "Probe source branch moved; preserve evidence and rerun the new source")
        manifest.update({"inputs_unchanged_after_execution": True, "engine_unchanged_after_execution": True,
                         "tracked_source_unchanged_after_execution": True, "passed": True})
        print("IMPERATHEN_FABRICA_R4_NATIVE_PASS", flush=True)
        result_code = 0
    except Exception as error:
        manifest["error"] = f"{type(error).__name__}: {error}"
        print("IMPERATHEN_FABRICA_R4_NATIVE_BLOCKED " + manifest["error"], file=sys.stderr, flush=True)
        traceback.print_exc()
    finally:
        baked = fixture / "prototype/assets/architecture/workplaces/build_manifest.json"
        try:
            if baked.is_file() and not baked.is_symlink():
                shutil.copyfile(baked, output / "native-bake-receipt.json")
        except OSError as error:
            manifest["diagnostic_copy_error"] = str(error)
            manifest["passed"] = False
            result_code = 1
        manifest["completed_at_utc"] = datetime.now(timezone.utc).isoformat()
        CI.LEGACY.write_json(output / "job.json", manifest)
    return result_code


def main() -> int:
    try:
        return execute(dict(os.environ))
    except Exception as error:
        print(f"IMPERATHEN_FABRICA_R4_NATIVE_BLOCKED {type(error).__name__}: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
