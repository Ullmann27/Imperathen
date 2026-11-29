#!/usr/bin/env python3
"""Run native resource and real editor-post-import color regression in isolation."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess

from run_engine_gate import ROOT, SOURCE, run, sha256

FILES = (
    "scripts/visuals/gltf_vertex_colors.gd",
    "import/gltf_vertex_color_post_import.gd",
    "scripts/tests/gltf_vertex_colors_test.gd",
    "scripts/tests/vertex_color_reimport_plugin.gd",
)
REIMPORT_PLUGIN = "res://addons/imperathen_vertex_reimport/plugin.cfg"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--timeout", type=int, default=180)
    args = parser.parse_args()
    engine = shutil.which(args.godot)
    if engine is None:
        parser.error("Godot executable unavailable")
    if not 1 <= args.timeout <= 3600:
        parser.error("Timeout must be in 1..3600 seconds")
    output = args.output.resolve()
    if not output.is_relative_to(ROOT):
        parser.error("Evidence must remain inside the authorized IMPERATHEN workspace")
    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        parser.error("Output must be empty; earlier evidence is retained")
    project = output / "project"
    source_hashes: dict[str, str] = {}
    for relative in FILES:
        source = SOURCE / relative
        destination = "addons/imperathen_vertex_reimport/plugin.gd" if relative.endswith("vertex_color_reimport_plugin.gd") else relative
        target = project / destination
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)
        source_hashes[relative] = sha256(source)
        if sha256(target) != source_hashes[relative]:
            raise RuntimeError("Source copy failed: " + relative)
    project_text = (
        'config_version=5\n[application]\nconfig/name="IMPERATHEN Vertex Color Regression"\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    (project / "project.godot").write_text(project_text, encoding="utf-8")
    environment = os.environ.copy()
    environment.update({"IMPERATHEN_ISOLATED_TEST": "1", "GODOT_SILENCE_ROOT_WARNING": "1",
                        "XDG_CONFIG_HOME": str(output / "isolated_config"),
                        "XDG_DATA_HOME": str(output / "isolated_data")})
    records: list[dict] = []
    for phase in ("initial_import", "unit", "raw_import", "configure", "post_import", "imported"):
        if phase == "post_import":
            # Activate the fixture only after raw import and explicit configuration.
            # This uses the native editor lifecycle; no timestamp sleeps/cache edits.
            plugin = project / "addons/imperathen_vertex_reimport/plugin.cfg"
            plugin.write_text('[plugin]\nname="IMPERATHEN isolated reimport"\n'
                              'description="Native import regression"\nauthor="IMPERATHEN"\n'
                              'version="1.0"\nscript="plugin.gd"\n', encoding="utf-8")
            (project / "project.godot").write_text(
                project_text + '\n[editor_plugins]\nenabled=PackedStringArray("' + REIMPORT_PLUGIN + '")\n', encoding="utf-8")
            arguments = ["--editor", "--", "--reimport-report", str(output / "post_import_report.json")]
        elif phase.endswith("import"):
            arguments = ["--editor", "--import"]
        else:
            arguments = ["--script", "res://scripts/tests/gltf_vertex_colors_test.gd", "--", "--mode", phase,
                         "--output", str(output / (phase + "_report.json"))]
        records.append(run(engine, project, output, phase, arguments, environment, args.timeout))
        if not records[-1]["passed"]:
            break
    receipts = {phase: json.loads((output / (phase + "_report.json")).read_text(encoding="utf-8"))
                for phase in ("unit", "configure", "post_import", "imported") if (output / (phase + "_report.json")).is_file()}
    unchanged = all(sha256(SOURCE / name) == digest for name, digest in source_hashes.items())
    fixture = project / "fixtures/vertex_color_fixture.glb"
    fixture_hash = sha256(fixture) if fixture.is_file() else None
    original_preserved = fixture_hash is not None and all(
        receipts.get(phase, {}).get("fixture_sha256") == fixture_hash for phase in ("configure", "post_import", "imported"))
    passed = unchanged and original_preserved and len(records) == 6 and all(row["passed"] for row in records) and len(receipts) == 4 and all(row.get("passed") is True for row in receipts.values())
    report = {"passed": passed, "engine": subprocess.check_output([engine, "--version"], text=True).strip(),
              "records": records, "sources_sha256": source_hashes, "sources_unchanged": unchanged,
              "fixture_sha256": fixture_hash, "fixture_unchanged": original_preserved,
              "checks": sum(int(row.get("checks", 0)) for row in receipts.values()),
              "gpu_render": "NOT_PERFORMED", "android": "NOT_PERFORMED"}
    (output / "summary.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("VERTEX_COLOR_GATE", "PASS" if passed else "FAIL", "checks=" + str(report["checks"]))
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
