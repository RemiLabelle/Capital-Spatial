#!/bin/sh
# Runs tests/eve_entry_timeline_test.gd and tests/eve_entry_parts_test.gd headless, <runs> times each (default 20),
# with a tiny first-generation heap (DOTNET_GCgen0size, default 40000 bytes, or $GEN0) so the .NET garbage collector
# and its finalizer thread run often during loading. It fails when a run exits non-zero or prints "Handle is not
# initialized" or "gchandle": the crash a RefCounted wrapper dropped by C# while its native object lives causes when
# the finalizer thread races a main-thread fetch.
# Usage: tests/run_eve_entry_gc_stress.sh <godot executable> [runs]
set -u
project=$(cd "$(dirname "$0")/.." && pwd)
godot=${1:?"give the Godot executable"}
runs=${2:-20}
DOTNET_GCgen0size=${GEN0:-40000}
export DOTNET_GCgen0size
log=$(mktemp)
trap 'rm -f "$log"' EXIT INT TERM
(cd "$project" && dotnet build "Nouveau projet de jeu.sln" -nologo -v q) || exit 1
failures=0
for test in eve_entry_timeline_test eve_entry_parts_test; do
	i=1
	while [ "$i" -le "$runs" ]; do
		status=0
		"$godot" --headless --path "$project" --fixed-fps 60 -s "res://tests/$test.gd" >"$log" 2>&1 || status=$?
		if [ "$status" -ne 0 ] || grep -q -e "Handle is not initialized" -e "gchandle" "$log"; then
			failures=$((failures + 1))
			echo "FAIL  $test run $i (exit $status)"
			grep -e "Handle is not initialized" -e "gchandle" "$log" | head -n 2
		fi
		i=$((i + 1))
	done
	echo "$test: $runs runs done"
done
echo "gen0size $DOTNET_GCgen0size: $failures crashing or failing runs of $((runs * 2))"
[ "$failures" -eq 0 ]
