#!/usr/bin/env bash
# Stage the private runtime figures and the engine for the Valdora sole-contact
# gate. Nothing staged here is committed; the GLBs stay ignored local files.
# Needs: python3 with numpy, scipy and Pillow, curl, unzip, xz-utils.
set -euo pipefail
work="${1:?usage: valdora_gait_contact_stage.sh <work-dir>}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$work/godot" "$work/youth-mocap" "$work/evidence"
cd "$root"

python3 tools/characters/stage_original_youth.py --archive "$work/original-youth-runtime.zip" --report "$work/evidence/original-youth-status.json"
curl -fLsS --retry 3 --connect-timeout 15 --max-time 90 'https://accad.ohio-state.edu/sites/accad.osu.edu/files/Male2_bvh.zip' -o "$work/accad-male2.zip"
# Civil derivative first: the armoured retarget overwrites its pristine inputs.
OPENBLAS_NUM_THREADS=2 OMP_NUM_THREADS=2 python3 tools/characters/stage_youth_civil.py \
  --source prototype/assets/characters --accad-archive "$work/accad-male2.zip" --work "$work/youth-civil"
OPENBLAS_NUM_THREADS=2 OMP_NUM_THREADS=2 python3 tools/characters/retarget_accad_youth.py \
  --archive "$work/accad-male2.zip" --input prototype/assets/characters --output "$work/youth-mocap" --report "$work/evidence/youth-mocap-report.json"
cp "$work"/youth-mocap/hero_meshy_italia_*.glb prototype/assets/characters/
cp "$work/evidence/youth-mocap-report.json" prototype/assets/animations/accad_youth_motion.json
for lod in 0 1 2 3; do test -s "prototype/assets/characters/hero_meshy_italia_civil_$lod.glb"; done

bash tools/characters/install_marcus_blender.sh "$work/marcus-blender"
"$work/marcus-blender/blender" -b -t 2 --python-exit-code 1 -P tools/characters/build_marcus.py -- --evidence "$work/evidence/marcus"
python3 tools/characters/validate_hero.py prototype/assets/characters/marcus_quality_{0,1,2,3}.glb --report "$work/evidence/marcus-validation.json"

version="${GODOT_VERSION:-4.7.2}"
file="Godot_v${version}-stable_linux.x86_64"
base="https://github.com/godotengine/godot-builds/releases/download/${version}-stable"
( cd "$work/godot"
  curl -fL --retry 3 "$base/SHA512-SUMS.txt" -o SHA512-SUMS.txt
  curl -fL --retry 3 "$base/$file.zip" -o "$file.zip"
  expected="$(awk -v name="$file.zip" '$NF == name || $NF == "*" name {print $1}' SHA512-SUMS.txt)"
  test -n "$expected" && test "$expected" = "$(sha512sum "$file.zip" | awk '{print $1}')"
  unzip -oq "$file.zip" && chmod +x "$file" )
"$work/godot/$file" --headless --path prototype --import --quit > "$work/evidence/import.log" 2>&1 || true
echo "$work/godot/$file" > "$work/godot_bin"
echo "VALDORA_GAIT_CONTACT_STAGED $work/godot/$file"
