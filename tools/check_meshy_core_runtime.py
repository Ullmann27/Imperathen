#!/usr/bin/env python3
"""Run the original and recovered-model native CharacterCore acceptance checks."""
import argparse
import json
import os
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
FAMILIES = ("unit_legacy_mail_soldier", "unit_legacy_roman_legionary_segmentata", "unit_legacy_gladiator")


def run(godot: str, report: Path) -> bool:
    cases = [
        ("original-phase1", "character_core_phase1_test.gd", "CHARACTER_PHASE1_PASS", []),
        ("original-phase2", "character_equipment_phase2_test.gd", "CHARACTER_PHASE2_PASS", []),
        ("recovered-meshy", "meshy_character_core_test.gd", "MESHY_CORE_PASS", []),
    ]
    cases.extend(("equipment-"+name, "character_equipment_phase2_test.gd",
                  "CHARACTER_PHASE2_PASS", ["--", "--meshy-family="+name]) for name in FAMILIES)
    cases.append(("real-watch", "city_watch_test.gd", "CITY_WATCH_RESULT", []))
    report.mkdir(parents=True, exist_ok=True)
    results = []
    for name, script, marker, extra in cases:
        args = [godot, "--headless", "--path", str(ROOT/"prototype"), "--fixed-fps", "60",
                "--script", "res://tests/"+script] + extra
        env = dict(os.environ, IMPERATHEN_ISOLATED_TEST="1", IMPERATHEN_REQUIRE_RECOVERED_MESHY="1")
        log = report/(name+".log")
        status = None
        try:
            with log.open("wb") as stream:
                status = subprocess.run(args, cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=600).returncode
        except subprocess.TimeoutExpired:
            pass
        lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
        fatal = [line for line in lines if "SCRIPT ERROR:" in line or "Parse Error:" in line or line.startswith("ERROR:") or line.startswith("MESHY_CORE_FAIL") or line.startswith("CHARACTER_PHASE1_FAIL") or line.startswith("CHARACTER_PHASE2_FAIL")]
        matched = any(line.strip()==marker for line in lines)
        if name=="real-watch":
            reports = [line for line in lines if line.startswith(marker+" ")]
            matched = bool(reports) and not json.loads(reports[-1].split(" ",1)[1])["failures"]
        passed = status==0 and matched and not fatal
        results.append({"name":name,"exit_code":status,"passed":passed,"fatal":fatal[:20]})
        print(name, "PASS" if passed else "FAIL", flush=True)
        for line in lines[-12:]:
            print(line)
    (report/"summary.json").write_text(json.dumps(results,indent=2)+"\n",encoding="utf-8")
    return all(r["passed"] for r in results)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",required=True)
    parser.add_argument("--report",type=Path,required=True)
    args = parser.parse_args()
    raise SystemExit(0 if run(args.godot,args.report) else 1)


if __name__=="__main__":
    main()
