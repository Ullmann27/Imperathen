#!/usr/bin/env bash
# Run one Godot test script headless in a fresh, throw-away user profile and
# print a one-line summary. Every run starts from an empty profile so no save
# game, setting or cache from an earlier run can change the result.
#
#   tools/dev/run_godot_test.sh <test> [test args...]
#   tools/dev/run_godot_test.sh i01_flow_test
#   tools/dev/run_godot_test.sh i01_playthrough_test --bis-marcus
#
# <test> is the file name under prototype/tests/ without ".gd". Arguments after
# it are handed to the test behind Godot's "--".
#
# Environment (all optional):
#   GODOT       Godot 4.7.2 binary (default: "godot" on PATH)
#   LOG_DIR     where the full log goes (default: $TMPDIR/imperathen-tests/logs)
#   PROFILE_DIR where the fresh profiles live (default: $TMPDIR/imperathen-tests/profiles)
#   TEST_TIMEOUT seconds before the run is stopped (default: 400)
#   IMPERATHEN_REQUIRE_ORIGINAL_YOUTH / IMPERATHEN_REQUIRE_MARCUS
#               default 1: tests demand the private figures (civil youth,
#               village Marcus). Set to 0 only on a checkout without the
#               private figures, and say so in the report - a run with 0 is
#               no acceptance of those figures.
#
# Exit code: the test's own (124 = timeout). The summary line counts script and
# parse errors and shows the last PASS/FAIL/RESULT/checks= lines of the log.
set -u
if [ $# -lt 1 ]; then
	sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'
	exit 2
fi
test_name=${1%.gd}; shift
repo_root=$(cd "$(dirname "$0")/../.." && pwd)
godot=${GODOT:-godot}
base=${TMPDIR:-/tmp}/imperathen-tests
log_dir=${LOG_DIR:-$base/logs}
profile=${PROFILE_DIR:-$base/profiles}/$test_name
if [ ! -f "$repo_root/prototype/tests/$test_name.gd" ]; then
	echo "no such test: prototype/tests/$test_name.gd" >&2
	exit 2
fi
if ! command -v "$godot" >/dev/null 2>&1; then
	echo "Godot not found: set GODOT to the Godot 4.7.2 binary" >&2
	exit 2
fi
rm -rf "${profile:?}"
mkdir -p "$profile/data" "$profile/config" "$profile/cache" "$log_dir"
log=$log_dir/$test_name.log
export XDG_DATA_HOME=$profile/data XDG_CONFIG_HOME=$profile/config XDG_CACHE_HOME=$profile/cache
export IMPERATHEN_ISOLATED_TEST=1
export IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=${IMPERATHEN_REQUIRE_ORIGINAL_YOUTH:-1}
export IMPERATHEN_REQUIRE_MARCUS=${IMPERATHEN_REQUIRE_MARCUS:-1}
cd "$repo_root" || exit 2
started=$(date +%s)
if [ $# -gt 0 ]; then
	timeout "${TEST_TIMEOUT:-400}" "$godot" --headless --path prototype --fixed-fps 60 \
		-s "res://tests/$test_name.gd" -- "$@" > "$log" 2>&1
else
	timeout "${TEST_TIMEOUT:-400}" "$godot" --headless --path prototype --fixed-fps 60 \
		-s "res://tests/$test_name.gd" > "$log" 2>&1
fi
rc=$?
errors=$(grep -Ec 'SCRIPT ERROR|Parse Error' "$log")
tail_lines=$(grep -E 'PASS|FAIL|RESULT|checks=|NATIVE' "$log" | tail -2 | cut -c1-220 | tr '\n' ' ')
echo "$test_name rc=$rc $(( $(date +%s) - started ))s script_errors=$errors | $tail_lines"
echo "log: $log"
exit $rc
