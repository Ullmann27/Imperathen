#!/usr/bin/env bash
# usage: fresh_import.sh A|B — first and second import of a clean copy, then the texture probe
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
v=$1; D=$S/clean$v; X=$S/xdg-run/fresh$v; rm -rf "$X"; mkdir -p "$X"
export XDG_DATA_HOME=$X/data XDG_CONFIG_HOME=$X/config XDG_CACHE_HOME=$X/cache IMPERATHEN_ISOLATED_TEST=1
G=$S/godot/Godot_v4.7.2-stable_linux.x86_64
timeout 1500 $G --headless --path $D/prototype --import > $S/ci/fresh$v-import1.log 2>&1
timeout 900 $G --headless --path $D/prototype --import > $S/ci/fresh$v-import2.log 2>&1
timeout 300 $G --headless --path $D/prototype -s res://tests/zz_tex_probe.gd > $S/ci/fresh$v-probe.log 2>&1
echo "variant=$v import1_errors=$(grep -ac 'ERROR:' $S/ci/fresh$v-import1.log) import2_errors=$(grep -ac 'ERROR:' $S/ci/fresh$v-import2.log) pngs=$(ls $D/prototype/assets/world_expansion/architecture/*.png 2>/dev/null | wc -l)"
grep -a TEX_PROBE $S/ci/fresh$v-probe.log | cut -c1-420; (cd $D && ls prototype/.godot/imported | grep -c "basecolor.png.*ctex")
