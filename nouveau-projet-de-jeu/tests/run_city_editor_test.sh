#!/bin/sh
# Runs tests/city_editor_test.gd inside the Godot editor, on a throwaway copy of the whole project: the editor writes
# its own files (.godot/, the saved scenes), which must never land in the real project. The copy is deleted after.
# Usage: tests/run_city_editor_test.sh <godot executable> [copy directory, default: a new temporary one]
set -e
project=$(cd "$(dirname "$0")/.." && pwd)
godot=${1:?"give the Godot executable"}
copy=${2:-$(mktemp -d)}
mkdir -p "$copy"
cp -r "$project/." "$copy/"
(cd "$copy" && dotnet build "Nouveau projet de jeu.sln" -nologo -v q)
status=0
"$godot" --headless --editor --path "$copy" -s res://tests/city_editor_test.gd || status=$?
rm -rf "$copy"
exit $status
