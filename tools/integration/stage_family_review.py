#!/usr/bin/env python3
"""Materialize only the verified family and workplace inputs for disposable CI."""
import argparse
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import stage_local_originals as youth
import stage_nullstand_build_inputs as workplaces

REVISION = "f09c95ffd796c38867a24cbd3870d609cb04e195"
BASE = f"https://raw.githubusercontent.com/Ullmann27/Imperathen/{REVISION}"
MANIFEST_SHA = "1e2c1645d31e1b63f41570d22759702289cd5d033cf21456ee52fe29d61f4b93"


def fetch(relative, target, digest):
    subprocess.run(["curl", "--fail", "--silent", "--show-error", "--location",
                    "--proto", "=https", "--retry", "3", "--max-time", "180",
                    f"{BASE}/{relative}", "--output", str(target)], check=True)
    if youth.sha(target) != digest:
        raise ValueError(f"Archive SHA-256 mismatch: {relative}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--campaign", action="store_true", help="Include the four additional actors on the tested route to the smithy")
    group.add_argument("--world-acceptance", action="store_true", help="Include the archived named village and separate arena cast for the world gates")
    args = parser.parse_args()
    root = youth.ROOT
    directory = workplaces.FABRICA_DIRECTORY
    cast = ["story_julia", "story_silvanus"]
    if args.campaign or args.world_acceptance:
        cast += ["story_marcus", "story_aurelia", "story_cassia", "unit_legacy_blacksmith"]
    if args.world_acceptance:
        cast += ["unit_legacy_tunic_villager", "story_decimus", "story_severus", "story_gaius",
                 "story_felix", "story_octavia", "story_titus"]
    runtime = [f"prototype/assets/meshy/characters/{asset}_{lod}.glb" for asset in cast for lod in range(4)]
    if args.world_acceptance:
        runtime += [f"prototype/assets/characters/marcus_quality_{lod}.glb" for lod in range(4)]
        runtime.append("prototype/assets/characters/marcus_eye_calibration.json")
    runtime += [directory + name for name in workplaces.workplace_input_files(root)]
    runtime += [directory + Path(name).stem + suffix for name in workplaces.WORKPLACE_FILES
                for suffix in (".tscn", "_collision.tres")]
    runtime.append(directory + "build_manifest.json")
    with tempfile.TemporaryDirectory(prefix="imperathen-family-") as temp:
        scratch = Path(temp)
        manifest = scratch / "MANIFEST.sha256"
        fetch("MANIFEST.sha256", manifest, MANIFEST_SHA)
        pins = {path: digest for digest, path in (line.split("  ", 1) for line in manifest.read_text().splitlines())}
        prebuilt = scratch / "youth"
        prebuilt.mkdir()
        sums = []
        pending = []
        for item in [*youth.OUTPUTS, *runtime]:
            archive = "runtime/" + item
            digest = pins["./" + archive]
            local = youth.regular_beneath(root, item)
            if youth.tracked(item) or not youth.ignored(item):
                raise ValueError(f"Not an ignored runtime input: {item}")
            if item in youth.OUTPUTS:
                target = prebuilt / local.name
                sums.append(f"{digest}  {local.name}\n")
                if local.is_file() and youth.sha(local) == digest:
                    shutil.copyfile(local, target)
                    continue
            else:
                if local.exists():
                    if youth.sha(local) != digest:
                        raise ValueError(f"Refusing to overwrite a different local input: {item}")
                    continue
                target = scratch / item
                target.parent.mkdir(parents=True, exist_ok=True)
                pending.append((target, local))
            fetch(archive, target, digest)
        (prebuilt / "SHA256SUMS").write_text("".join(sums))
        stage = str(root / "tools/integration/stage_local_originals.py")
        subprocess.run([sys.executable, stage, "--prebuilt", str(prebuilt)], check=True)
        subprocess.run([sys.executable, stage, "--check"], check=True)
        for source, dest in pending:
            dest.parent.mkdir(parents=True, exist_ok=True)
            with dest.open("xb") as output, source.open("rb") as stream:
                shutil.copyfileobj(stream, output)
        for item in runtime:
            if youth.sha(root / item) != pins["./runtime/" + item]:
                raise ValueError(f"Installed bytes differ from archive: {item}")
        workplaces.validate_workplace_bake(root)
        print(f"FAMILY_REVIEW_STAGED archive={REVISION} cast={','.join(cast)} workplaces=2 youth_outputs=10")


if __name__ == "__main__":
    main()
