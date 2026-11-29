"""Render the existing final Taberna's rear rooms without rewriting its BLEND.

blender --background --factory-startup --python-exit-code 1 \
  --python tools/art/valdora_taberna01/render_interior.py -- \
  --source /absolute/valdora_taberna_01.blend --output /absolute/new-empty-folder
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from build import TechnicalReview, sha256


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if not bpy.app.background or bpy.data.filepath or "--factory-startup" not in sys.argv:
        raise RuntimeError("Use a fresh background --factory-startup process")
    source = args.source.resolve(strict=True)
    if source.suffix.lower() != ".blend" or not source.is_file():
        parser.error("source must be an existing BLEND file")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        parser.error("output must be empty; previous renders are preserved")
    digest = sha256(source)
    bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False, use_scripts=False)
    expected = {"03_Back", "07_Roof", "10_Kitchen", "11_Guest_A", "12_Guest_B"}
    if not expected <= set(bpy.data.collections.keys()):
        raise RuntimeError("This review requires the real Taberna room collections")
    options = argparse.Namespace(render_engine="cycles", samples=64, width=1400,
                                 height=1000, threads=8, include_blockout=False,
                                 views="rear_cutaway")
    renderer = TechnicalReview(output, options)
    renderer(bpy.context.scene, "textured")
    unchanged = sha256(source) == digest
    receipt = {"source": str(source), "source_sha256": digest, "source_unchanged": unchanged,
               "blender": bpy.app.version_string, "renders": renderer.records,
               "geometry_reexported": False, "visual_acceptance": "NOT_PERFORMED",
               "recipe_sha256": sha256(Path(__file__)), "renderer_source_sha256": sha256(HERE / "build.py")}
    (output / "interior_review.json").write_text(json.dumps(receipt, indent=2) + "\n")
    if not unchanged:
        raise RuntimeError("Source BLEND changed during read-only review")
    print("TABERNA_INTERIOR_REVIEW_PASS source_unchanged=true")


if __name__ == "__main__":
    main()
