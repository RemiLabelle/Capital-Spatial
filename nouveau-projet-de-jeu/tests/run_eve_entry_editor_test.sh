#!/bin/sh
# Runs tests/eve_entry_editor_test.gd inside the Godot editor, on a throwaway copy of the whole project: the editor
# writes its own files (.godot/, the saved scenes), which must never land in the real project.
# Usage: tests/run_eve_entry_editor_test.sh <godot executable> [copy directory]
# Without a copy directory the copy is a new temporary folder, deleted after. With one, the copy is kept, so the scenes
# the editor saved can be read (or copied over the committed ones).
set -e
project=$(cd "$(dirname "$0")/.." && pwd)
godot=${1:?"give the Godot executable"}
keep=${2:-}
copy=${keep:-$(mktemp -d)}
mkdir -p "$copy"
cp -r "$project/." "$copy/"
(cd "$copy" && dotnet build "Nouveau projet de jeu.sln" -nologo -v q)
status=0
"$godot" --headless --editor --path "$copy" -s res://tests/eve_entry_editor_test.gd || status=$?
[ -n "$keep" ] || rm -rf "$copy"
exit $status
