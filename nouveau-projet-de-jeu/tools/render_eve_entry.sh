#!/bin/sh
# Renders the Eve entry cutscene to an mp4 with sound: Godot's Movie Maker writes PNG frames and a WAV from the preview
# scene (which covers its warm-up in black, plays the opening and quits 0.3 s after it), then ffmpeg encodes H.264
# (crf 18) with AAC. Run it from anywhere:
#   tools/render_eve_entry.sh <godot executable> <ffmpeg executable> <out.mp4>
# Movie Maker records the project's viewport size, not --resolution (project.godot keeps the 1152x648 window), so the
# script writes the size to a temporary override.cfg beside project.godot and removes it when it ends.
# The video starts with the covered (black) warm-up frames, so its time is the run's plus their length. Fails (exit 1)
# on errors in Godot's log, a missing or empty video, or a video without sound.
set -u
godot=${1:?"give the Godot executable"}
ffmpeg=${2:?"give the ffmpeg executable"}
out=${3:?"give the output .mp4"}
project=$(cd "$(dirname "$0")/.." && pwd)
fps=60
resolution=1280x720
fail() { echo "render_eve_entry.sh: FAILED: $*" >&2; exit 1; }
# ffprobe sits beside ffmpeg when ffmpeg is given as a path (either kind of slash), else it is looked up on PATH.
find_probe() {
	case "$1" in
		*/* | *\\*) printf '%s/ffprobe' "$(printf '%s' "$1" | sed 's|[/\\][^/\\]*$||')" ;;
		*) command -v ffprobe ;;
	esac
}

mkdir -p "$(dirname "$out")"
out=$(cd "$(dirname "$out")" && pwd)/$(basename "$out")
override="$project/override.cfg"
[ ! -e "$override" ] || fail "$override exists: this script writes and removes it"
frames=$(mktemp -d)
# From here override.cfg is this run's own, so every way out removes it; a signal exits, which runs the EXIT trap.
trap 'rm -rf "$frames"; rm -f "$override"' EXIT
trap 'exit 1' INT TERM HUP
log="${out%.mp4}.log"

(cd "$project" && dotnet build "Nouveau projet de jeu.sln" -nologo -v q) || fail "dotnet build failed"
printf '[display]\n\nwindow/size/viewport_width=1280\nwindow/size/viewport_height=720\n' > "$override"

"$godot" --path "$project" --resolution $resolution --fixed-fps $fps --write-movie "$frames/frame.png" \
	res://assets/cutscenes/eve_entry/eve_entry_preview.tscn -- --quit-after-finished > "$log" 2>&1
status=$?
echo "render_eve_entry.sh: Godot exited with $status"
[ "$status" -eq 0 ] || fail "Godot exited with $status (see $log)"
# Engine and script errors; Godot's exit-time leak notices are not.
if grep -E "SCRIPT ERROR|ERROR:|Unhandled exception|Parse Error" "$log" \
		| grep -vE "resources still in use at exit|ObjectDB instances were leaked"; then
	fail "Godot reported errors (see $log)"
fi

count=$(ls "$frames"/frame*.png 2>/dev/null | wc -l)
[ "$count" -gt 0 ] || fail "no frames were written (see $log)"
[ -s "$frames/frame.wav" ] || fail "no sound was written (see $log)"
echo "render_eve_entry.sh: $count frames at $fps a second"

"$ffmpeg" -hide_banner -loglevel error -y -framerate $fps -i "$frames/frame%08d.png" -i "$frames/frame.wav" \
	-map 0:v -map 1:a -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p -movflags +faststart \
	-c:a aac -b:a 192k -shortest "$out" || fail "ffmpeg could not encode"
[ -s "$out" ] || fail "the video is empty"
probe=$(find_probe "$ffmpeg")
[ -n "$probe" ] || fail "no ffprobe on PATH (ffmpeg was given without a folder)"
streams=$("$probe" -v error -show_entries stream=codec_type -of csv=p=0 "$out" | tr '\n' ' ')
case "$streams" in *video*) ;; *) fail "no video stream in $out" ;; esac
case "$streams" in *audio*) ;; *) fail "no sound in $out" ;; esac
duration=$("$probe" -v error -show_entries format=duration -of csv=p=0 "$out")
echo "render_eve_entry.sh: OK $out: $count frames, ${duration} s, streams: $streams"
