#!/usr/bin/env bash
# Stage the checksum-bound originals and the engine for the Valdora gates.
set -euo pipefail
work="${1:?usage: valdora_gait_contact_stage.sh <work-dir>}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$work/godot" "$work/evidence"
cd "$root"

RUNNER_TEMP="${RUNNER_TEMP:-$work}" bash tools/integration/stage_family_review.sh --world-acceptance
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
"$work/godot/$file" --headless --path prototype --import --quit > "$work/evidence/import.log" 2>&1
echo "$work/godot/$file" > "$work/godot_bin"
echo "VALDORA_GAIT_CONTACT_STAGED $work/godot/$file"
