#!/bin/sh
# Runs tests/route_editor_test.gd inside the Godot editor, on a throwaway copy of the project: the editor writes
# its own files (.godot/, the test scene), which must never land in the real project.
# Usage: tests/run_route_editor_test.sh <godot executable> [copy directory, default: a new temporary one]
# The copy holds only what the routes need: project.godot, the C# project and scripts/routes.
set -e
project=$(cd "$(dirname "$0")/.." && pwd)
godot=${1:?"give the Godot executable"}
copy=${2:-$(mktemp -d)}
mkdir -p "$copy/scripts" "$copy/tests"
cp "$project/project.godot" "$project/icon.svg" "$project/Nouveau projet de jeu.csproj" "$project/Nouveau projet de jeu.sln" "$copy/"
# The main scene is not in the copy: without this line the editor would report its unknown UID as an error.
sed -i '/^run\/main_scene=/d' "$copy/project.godot"
cp -r "$project/scripts/routes" "$copy/scripts/"
cp "$project/tests/route_editor_test.gd" "$copy/tests/"
(cd "$copy" && dotnet build "Nouveau projet de jeu.sln" -nologo -v q)
status=0
"$godot" --headless --editor --path "$copy" -s res://tests/route_editor_test.gd || status=$?
rm -rf "$copy"
exit $status
