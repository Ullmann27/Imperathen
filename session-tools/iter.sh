#!/usr/bin/env bash
# usage: iter.sh <tag>  — pipeline, install, pins, import, grip test, hand shots
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad; W=/home/user/Imperathen-wt; tag=$1
cd $W || exit 1
old=$(sha256sum prototype/assets/characters/hero_meshy_italia_civil_?.glb prototype/assets/animations/accad_youth_civil_motion.json | cut -d' ' -f1)
rm -rf $S/stage/civil-$tag $S/stage/proto-$tag; mkdir -p $S/stage/proto-$tag/assets/characters $S/stage/proto-$tag/assets/animations
python3 tools/characters/stage_youth_civil.py --source $S/stage/orig/prototype/assets/characters --accad-archive $S/inputs/accad/accad-male2.zip --work $S/stage/civil-$tag --prototype $S/stage/proto-$tag > $S/stage/civil-$tag.log 2>&1 || { echo "STAGE FAILED"; tail -5 $S/stage/civil-$tag.log; exit 1; }
cp $S/stage/proto-$tag/assets/characters/hero_meshy_italia_civil_?.glb prototype/assets/characters/; cp $S/stage/proto-$tag/assets/animations/accad_youth_civil_motion.json prototype/assets/animations/
new=$(sha256sum prototype/assets/characters/hero_meshy_italia_civil_?.glb prototype/assets/animations/accad_youth_civil_motion.json | cut -d' ' -f1)
python3 - "$old" "$new" <<'P'
import sys
from pathlib import Path
old, new = sys.argv[1].split(), sys.argv[2].split()
for f in ("tools/integration/stage_local_originals.py", "tools/ci/valdora_gait_contact_gate.py"):
    p = Path(f); t = p.read_text(); n = 0
    for a, b in zip(old, new):
        n += t.count(a); t = t.replace(a, b)
    p.write_text(t); print("pins", f, n)
print("digests", [x[:8] for x in new])
P
XDG_DATA_HOME=$S/xdg-shot/data XDG_CONFIG_HOME=$S/xdg-shot/config XDG_CACHE_HOME=$S/xdg-shot/cache timeout 900 $S/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path prototype --import > $S/import-$tag.log 2>&1; echo "import rc=$?"
bash $S/gt.sh i01_well_grip_test --output=$S/grip/report-$tag.json | cut -c1-160; grep "^FAIL" $S/logs/night/i01_well_grip_test.log | cut -c1-300
cp $S/zz_model_shot.gd prototype/tests/zz_model_shot.gd; rm -rf $S/shots/$tag; bash $S/shot.sh $S/shots/$tag; rm -f prototype/tests/zz_model_shot.gd prototype/tests/zz_model_shot.gd.uid
