"""Probe incomplete owner installations without editing or copying the project cache."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import shutil
import tempfile


OWNERS = {"sextus": "unit_legacy_blacksmith", "vibius": "unit_legacy_tunic_villager",
          # A story parent and a resident of the village layout: the same rule for every named figure.
          "julia": "story_julia", "felix": "story_felix"}
ASSET_FOLDER = Path("assets/meshy/characters")


def link_fixture(source, target, missing, relative=Path()):
    split = {Path(), Path("assets"), Path("assets/meshy"), ASSET_FOLDER, Path(".godot"), Path(".godot/imported")}
    target.mkdir(exist_ok=True)
    for entry in source.iterdir():
        name = entry.name
        path = relative / name
        if relative == ASSET_FOLDER and (
            name in missing or name.removesuffix(".import") in missing
        ):
            continue
        if relative == Path(".godot/imported") and any(name.startswith(glb + "-") for glb in missing):
            continue
        if path in split:
            link_fixture(entry, target / name, missing, path)
        else:
            (target / name).symlink_to(entry.resolve(), target_is_directory=entry.is_dir())


def probe(project, godot, owner, levels, output):
    case = owner + "-" + "-".join(map(str,levels))
    absent = {f"{OWNERS[owner]}_{tier}.glb" for tier in levels}
    if not all((project / ASSET_FOLDER / name).exists() for name in absent):
        raise SystemExit(f"Current unchanged source must contain all original tiers before testing {case}")
    with tempfile.TemporaryDirectory(prefix="imperathen-cast-", dir=output) as temp:
        sandbox = Path(temp)
        test_project = sandbox / "prototype"
        link_fixture(project, test_project, absent)
        report = sandbox / "fresh-report.json"
        log = output / (case + ".log")
        env = dict(os.environ, IMPERATHEN_ISOLATED_TEST="1", XDG_DATA_HOME=str(sandbox/"user"))
        args = [godot, "--headless", "--path", str(test_project), "--fixed-fps", "60", "--script",
                "res://tests/adult_cast_inventory_test.gd", "--", "--missing-owner="+owner, "--report="+str(report)]
        with log.open("wb") as stream:
            run = subprocess.run(args, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=360)
        if not report.exists():
            raise SystemExit(f"Failed to capture an original missing-LOD observation: {log}")
        data = json.loads(report.read_text())
        shutil.copyfile(report, output / (case + ".json"))
    own = next((row for key, row in data["rollen"].items()
                if key.split("/")[0] in ("village_story", "village_frontier") and key.endswith("/" + owner)), {})
    present = {str(i) for i in range(4) if data["originale"][owner]["files"][i]["verified"]}
    expected = {str(i) for i in range(4) if i not in levels}
    protected = (run.returncode == 1 and not data["besetzung_vollstaendig"] and data["schutz_ok"]
                 and own.get("observed") and own.get("cast_complete") is False
                 and len(own.get("lods",[])) == 4 and max(t["visible_meshes"] for t in own["lods"]) == 0
                 and expected == present)
    print(f"ADULT_CAST_MISSING {case} wrong_geometry_hidden={protected} full_cast_complete={data['besetzung_vollstaendig']}")
    return protected


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[2]/"prototype")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    project = args.project.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True,exist_ok=True)
    if output.is_relative_to(project):
        parser.error("--output must be outside the live project")
    if not (project/".godot"/"imported").is_dir():
        parser.error("Use a prepared imported native project")
    results = [probe(project,args.godot,owner,tiers,output)
               for owner,tiers in [("sextus",[2]),("vibius",[0,1,2,3]),("julia",[1]),("felix",[0,1,2,3])]]
    return 0 if all(results) else 1


if __name__ == "__main__":
    raise SystemExit(main())
