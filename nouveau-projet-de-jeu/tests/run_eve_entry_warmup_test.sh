#!/bin/sh
# Runs tests/eve_entry_warmup_test.gd, windowed at 1920x1080, on GL and then on ANGLE, each on a new user dir, on a
# throwaway copy of the whole project in a new temporary folder: Godot's shader cache lives under user://, so a new
# user dir (config/use_custom_user_dir with a new config/custom_user_dir_name in the copy's project.godot) starts with
# it empty. The copy and both user dirs are deleted after.
# The GPU driver's own cache is left alone: NVIDIA's GL driver keeps one (%LOCALAPPDATA%/NVIDIA/GLCache), so the GL run
# is nearly warm whatever Godot's cache holds. ANGLE has none: the ANGLE run is the one that proves a cold start.
# Usage: tests/run_eve_entry_warmup_test.sh <godot executable>
set -e
project=$(cd "$(dirname "$0")/.." && pwd)
godot=${1:?"give the Godot executable"}
case $(uname -s) in
	MINGW* | MSYS* | CYGWIN*) data=$APPDATA ;;
	Darwin) data="$HOME/Library/Application Support" ;;
	*) data=${XDG_DATA_HOME:-$HOME/.local/share} ;;
esac
copy=$(mktemp -d)
gl_dir="eve_entry_warmup_gl_$$"
angle_dir="eve_entry_warmup_angle_$$"
cleanup() {
	rm -rf "$copy"
	rm -rf "${data:?}/$gl_dir" "${data:?}/$angle_dir"
}
trap cleanup EXIT
cp -r "$project/." "$copy/"
(cd "$copy" && dotnet build "Nouveau projet de jeu.sln" -nologo -v q)
# Puts the copy's user dir on the new name $2, then runs the test on the rendering driver $1. The project file is
# rewritten through a temporary file and moved back, as GNU and BSD sed disagree on -i and on a newline in "a".
run_on() {
	awk -v name="$2" '
		/^config\/use_custom_user_dir=/ || /^config\/custom_user_dir_name=/ { next }
		{ print }
		/^config\/name=/ { print "config/use_custom_user_dir=true"; print "config/custom_user_dir_name=\"" name "\"" }
	' "$copy/project.godot" > "$copy/project.godot.new"
	mv "$copy/project.godot.new" "$copy/project.godot"
	"$godot" --path "$copy" --resolution 1920x1080 --rendering-driver "$1" -s res://tests/eve_entry_warmup_test.gd
}
status=0
run_on opengl3 "$gl_dir" || status=$?
run_on opengl3_angle "$angle_dir" || status=$?
exit $status
