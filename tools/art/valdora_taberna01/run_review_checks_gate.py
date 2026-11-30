#!/usr/bin/env python3
"""Exercise actual Godot winding and technical-stage pixel rejection fixtures."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil

from run_engine_gate import ROOT, SOURCE, run, sha256

FILES = ("scripts/tests/asset_review_checks.gd", "scripts/tests/asset_review_checks_test.gd",
         "scripts/tests/asset_render_materials.gd", "shaders/valdora_prop_mobile.gdshader")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--negative-asset", type=Path)
    parser.add_argument("--negative-contract", type=Path)
    parser.add_argument("--negative-image", type=Path)
    args = parser.parse_args()
    engine = shutil.which(args.godot)
    if engine is None:
        parser.error("Godot executable unavailable")
    if bool(args.negative_asset) != bool(args.negative_contract):
        parser.error("Negative asset requires its explicit contract")
    output = args.output.resolve()
    if not output.is_relative_to(ROOT):
        parser.error("Evidence must remain inside this IMPERATHEN workspace")
    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        parser.error("Existing evidence must not be overwritten")
    project = output / "project"
    hashes: dict[str, str] = {}
    for relative in FILES:
        target = project / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(SOURCE / relative, target)
        hashes[relative] = sha256(SOURCE / relative)
        if sha256(target) != hashes[relative]:
            raise RuntimeError("Source copy integrity failed")
    (project / "project.godot").write_text('config_version=5\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    environment = os.environ.copy()
    environment.update({"IMPERATHEN_ISOLATED_TEST": "1", "GODOT_SILENCE_ROOT_WARNING": "1",
                        "XDG_CONFIG_HOME": str(output / "config"), "XDG_DATA_HOME": str(output / "data")})
    inputs: dict[str, str] = {}
    arguments = ["--script", "res://scripts/tests/asset_review_checks_test.gd", "--", "--output", str(output / "report.json")]
    for name in ("negative_asset", "negative_contract", "negative_image"):
        value = getattr(args, name)
        if value is not None:
            value = value.resolve(strict=True)
            if not value.is_relative_to(ROOT) or not value.is_file():
                parser.error("Negative fixture must be a regular workspace file")
            inputs[str(value)] = sha256(value)
            arguments.extend(["--" + name.replace("_", "-"), str(value)])
    record = run(engine, project, output, "native_review_checks", arguments, environment, 180)
    report_path = output / "report.json"
    receipt = json.loads(report_path.read_text()) if report_path.is_file() else {}
    unchanged = all(sha256(SOURCE / name) == digest for name, digest in hashes.items()) and all(sha256(Path(name)) == digest for name, digest in inputs.items())
    passed = record["passed"] and receipt.get("passed") is True and unchanged
    summary = {"passed": passed, "checks": receipt.get("checks", 0), "record": record,
               "sources_sha256": hashes, "negative_inputs_sha256": inputs, "all_inputs_unchanged": unchanged,
               "gpu_render": "NOT_PERFORMED", "visual_acceptance": "NOT_GRANTED"}
    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    print("ASSET_REVIEW_GATE", "PASS" if passed else "FAIL", "checks=" + str(summary["checks"]))
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
