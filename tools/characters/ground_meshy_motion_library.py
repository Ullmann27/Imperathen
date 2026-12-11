#!/usr/bin/env python3
"""Store what each Meshy clip must be lifted to stand on the floor.

Meshy's clips do not stand on the floor: its standing clips carry the soles
some three centimetres below it, its walk up to three above. The reports come
from tools/characters/scan_meshy_soles.py, which reads the lowest vertex of
the feet on the real skinned triangles. A clip is lifted by what its soles
stand off the floor for most of the clip (15th percentile of all frames, so
one deep step or a short hop does not decide). Hanging, climbing, swimming
and falling clips are left as delivered.

  # library clips, measured on the donor figure
  python3 tools/characters/ground_meshy_motion_library.py --library REPORT.json
  # every figure's own clips and the library clips as that figure takes them,
  # from godot --headless --path prototype -s res://tests/meshy_sole_contact_test.gd -- --bake=BAKE.json
  python3 tools/characters/ground_meshy_motion_library.py --bake BAKE.json

The library values in the catalog (measured on the donor) serve a figure that
has no measurement of its own; a measured figure uses its own, because the
same motion does not stand every body at the same height (Decimus stands
2.6 cm higher than the donor in the same clip).
"""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "prototype/assets/meshy/motions/catalog.json"
OWN = ROOT / "prototype/assets/meshy/characters/ground.json"
OFF_GROUND = ("Climbing", "FallingFreely", "HangingfromLedge", "Swimming")
# Clips whose carried form does not match the delivered one at the feet
# (found by comparing the donor's carried clip with Meshy's own on the same
# triangles); they keep the donor's value until the carrying is repaired.
UNSURE: tuple = ()
# Below this the sole is taken to stand: a third of a centimetre.
LEAST_M = 0.003
# A figure's own falls end with the body on the ground, not on its soles: the
# fighters' death, dying_backwards and knock_down (11.12.2026). Their soles say
# nothing about where the body lies, so they are left as delivered.
FALLS = ("death", "dying_backwards", "knock_down")


def lift(row: dict) -> float:
    off = float(row["p15_m"])
    return 0.0 if abs(off) < LEAST_M else round(-off, 4)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--library", action="store_true")
    parser.add_argument("--bake", action="store_true")
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    report = json.loads(args.report.read_text())
    if args.library:
        catalog = json.loads(CATALOG.read_text())
        clips = catalog["clips"]
        missing = sorted(set(clips) - set(report["clips"]))
        if missing:
            raise SystemExit("Clips without a measurement: %s" % missing[:8])
        changed = 0
        for key, entry in clips.items():
            entry.pop("ground_m", None)
            if entry["sub_category"] in OFF_GROUND:
                continue
            value = lift(report["clips"][key])
            if value:
                entry["ground_m"] = value
                changed += 1
        CATALOG.write_text(json.dumps(catalog, indent=1, sort_keys=True) + "\n")
        print(f"library: {changed} of {len(clips)} clips lifted or lowered")
    elif args.bake:
        catalog = json.loads(CATALOG.read_text())["clips"]
        stored = {
            "schema": "imperathen.meshy-figure-ground/v1",
            "note": "Metres each clip is lifted on each figure so its soles stand on the floor: the figure's own Meshy clips and the library clips as that figure takes them. Measured on the real triangles of the feet by tests/meshy_sole_contact_test.gd --bake.",
            "figures": {}}
        for figure, tables in sorted(report["figures"].items()):
            own = {key: lift(row) for key, row in sorted(tables["own"].items()) if lift(row) and key not in FALLS}
            library = {key: lift(row) for key, row in sorted(tables["library"].items())
                       if catalog[key]["sub_category"] not in OFF_GROUND and key not in UNSURE}
            stored["figures"][figure] = {"own": own, "library": library}
            print(f"{figure}: {len(own)} own and {sum(1 for v in library.values() if v)} of {len(library)} library clips lifted or lowered")
        # A figure whose private model is not installed where the bake ran was
        # not measured: it keeps what an earlier bake measured on it, and its
        # clips without a value take the catalog's (the donor's) lift.
        earlier = json.loads(OWN.read_text()).get("figures", {}) if OWN.exists() else {}
        for figure in sorted(set(earlier) - set(stored["figures"])):
            stored["figures"][figure] = earlier[figure]
            print(f"{figure}: not measured here, earlier values kept")
        OWN.write_text(json.dumps(stored, indent=1, sort_keys=True) + "\n")
    else:
        raise SystemExit("--library or --bake")


if __name__ == "__main__":
    main()
