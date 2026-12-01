#!/usr/bin/env python3
"""Reproduce the CI workplace bake locally before running tools/check_prototype.py.

Mirrors .github/workflows/fold7-playable-snapshot.yml:
  1. "Stage only the exact reviewed Taberna and Fabrica originals"
     (Taberna from Actions artifact 15318821940, pinned size + SHA-256;
      Fabrica R4 from the committed production_payloads/fabrica_r4 parts)
  2. "Bake original workplace collisions and routes before source fingerprints"
     (import, build_authored_workplaces.gd, verify-workplace-bake, import,
      bake_valdora_route_grid.gd)
Without it every test that builds the Valdora village logs
"Missing offline workplace bake: res://assets/architecture/workplaces/valdora_*_01.tscn"
and fails the runner's ^ERROR: rule (e.g. campaign_market_visit,
political_reference_playthrough, childhood_integration).

The archive comes from --archive (a local copy) or is downloaded once with the
already logged-in GitHub CLI (`gh api`) into --cache. All outputs are git-ignored;
bake_valdora_route_grid.gd rewrites the tracked valdora_walk_grid.json exactly
like CI does - never commit that local change.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
WORKPLACES = ROOT / "prototype/assets/architecture/workplaces"


def load_stager():
    spec = importlib.util.spec_from_file_location("nullstand", ROOT / "tools/integration/stage_nullstand_build_inputs.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def sha(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


class NoNetwork:
    def fetch(self, *_):
        raise SystemExit("Taberna original must be staged before calling the stager")


def stage_taberna(stager, archive: Path | None, cache: Path) -> None:
    target = WORKPLACES / "valdora_taberna_01.glb"
    expected_sha, expected_bytes = stager.WORKPLACE_FILES["valdora_taberna_01.glb"]
    if target.is_file() and target.stat().st_size == expected_bytes and sha(target) == expected_sha:
        return
    if archive is None:
        cache.mkdir(parents=True, exist_ok=True)
        archive = cache / f"artifact-{stager.WORKPLACE_ARTIFACT}.zip"
        if not archive.is_file():
            with archive.open("wb") as handle:
                subprocess.run(["gh", "api", f"repos/{stager.REPOSITORY}/actions/artifacts/{stager.WORKPLACE_ARTIFACT}/zip"],
                               stdout=handle, check=True)
    if archive.stat().st_size != stager.WORKPLACE_ARCHIVE_BYTES or sha(archive) != stager.WORKPLACE_ARCHIVE_SHA256:
        raise SystemExit(f"IMPERATHEN_WORKPLACE_ARCHIVE_MISMATCH {archive}")
    with zipfile.ZipFile(archive) as bundle:
        names = [name for name in bundle.namelist() if Path(name).name == "valdora_taberna_01.glb"]
        if len(names) != 1:
            raise SystemExit("IMPERATHEN_WORKPLACE_ARCHIVE_MISMATCH: no unique Taberna original")
        target.write_bytes(bundle.read(names[0]))
    if sha(target) != expected_sha:
        raise SystemExit("IMPERATHEN_WORKPLACE_ARCHIVE_MISMATCH: Taberna original SHA-256 differs")


def godot(engine: str, arguments: list[str], marker: str | None, environment: dict) -> None:
    result = subprocess.run([engine, "--headless", "--path", str(ROOT / "prototype"), *arguments], cwd=ROOT,
                            env=environment, text=True, capture_output=True)
    output = result.stdout + result.stderr
    if result.returncode != 0 or (marker and marker not in output):
        print(output[-4000:])
        raise SystemExit(f"IMPERATHEN_WORKPLACE_BAKE_FAILED during {' '.join(arguments)}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--archive", type=Path, help="Local copy of the pinned workplace artifact ZIP")
    parser.add_argument("--cache", type=Path, default=Path(tempfile.gettempdir()) / "imperathen-workplace-cache")
    parser.add_argument("--report", type=Path, default=Path(tempfile.gettempdir()) / "imperathen-workplace-bake.json")
    args = parser.parse_args()
    engine = shutil.which(args.godot) or args.godot
    stager = load_stager()
    stage_taberna(stager, args.archive, args.cache)
    stager.stage_workplaces(ROOT, NoNetwork())
    with tempfile.TemporaryDirectory(prefix="imperathen-bake-") as home:
        environment = dict(os.environ, GODOT_SILENCE_ROOT_WARNING="1")
        for variable in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            environment[variable] = str(Path(home) / variable.lower())
        godot(engine, ["--import", "--quit"], None, environment)
        godot(engine, ["--script", str(ROOT / "tools/world/build_authored_workplaces.gd")], "AUTHORED_WORKPLACES_BUILD PASS", environment)
        stager.save(args.report, stager.validate_workplace_bake(ROOT))
        godot(engine, ["--import", "--quit"], None, environment)
        godot(engine, ["--script", str(ROOT / "tools/world/bake_valdora_route_grid.gd")], "VALDORA_ROUTE_GRID", environment)
    print("IMPERATHEN_WORKPLACE_BAKE_READY", args.report)


if __name__ == "__main__":
    main()
