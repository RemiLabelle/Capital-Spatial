#!/bin/sh
# Builds the proof sheet of the Eve entry cutscene: one row per moment, the time at the left, the port's still, then
# concept C's, 640 px wide each (ffmpeg hstack and vstack, the text with drawtext). Both folders hold t<seconds>.png
# stills (the port's from tools/eve_entry_frames.gd, C's cut from its mp4 with ffmpeg -ss <t> -i <mp4> -frames:v 1).
#   tools/eve_entry_proof_sheet.sh <ffmpeg executable> <port folder> <C folder> <out.png> [times...]
# The folders may contain spaces. With no times, the proof's twelve moments; a time such as 5 reads t5.0.png.
# FONT names the font file for the text; the default is Arial on Windows and DejaVu Sans elsewhere.
set -eu
ffmpeg=${1:?"give the ffmpeg executable"}
port=${2:?"give the folder of the port's stills"}
cfolder=${3:?"give the folder of C's stills"}
out=${4:?"give the output .png"}
shift 4
[ $# -gt 0 ] || set -- 0.3 1.5 2.6 3.5 5.0 6.8 8.5 9.8 10.4 11.4 12.5 14.0
case $(uname -s) in
	MINGW* | MSYS* | CYGWIN*) font=${FONT:-C\\:/Windows/Fonts/arial.ttf} ;;
	*) font=${FONT:-/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf} ;;
esac
width=640
height=360
label=90
graph=""
rows=""
i=0
# Each time is taken off the front of the arguments and its two inputs go on the back, as quoted arguments, so the
# folders may hold spaces; when the loop ends the arguments are the inputs. The times are written as the frames tool
# names its stills, one decimal (5 is t5.0.png).
count=$#
while [ "$count" -gt 0 ]; do
	t=$(printf '%.1f' "$1") || exit 1
	shift
	count=$((count - 1))
	[ -f "$port/t$t.png" ] || { echo "eve_entry_proof_sheet.sh: missing $port/t$t.png" >&2; exit 1; }
	[ -f "$cfolder/t$t.png" ] || { echo "eve_entry_proof_sheet.sh: missing $cfolder/t$t.png" >&2; exit 1; }
	set -- "$@" -i "$port/t$t.png" -i "$cfolder/t$t.png"
	a=$((i * 2))
	b=$((i * 2 + 1))
	tag="fontfile='$font':fontcolor=yellow:fontsize=22:x=6:y=4"
	graph="$graph[$a:v]scale=$width:$height,drawtext=$tag:text='port'[p$i];"
	graph="$graph[$b:v]scale=$width:$height,drawtext=$tag:text='C'[c$i];"
	graph="${graph}color=c=0x141414:s=${label}x${height},"
	graph="${graph}drawtext=fontfile='$font':text='$t s':fontcolor=white:fontsize=22:x=10:y=(h-text_h)/2[l$i];"
	graph="$graph[l$i][p$i][c$i]hstack=inputs=3[r$i];"
	rows="$rows[r$i]"
	i=$((i + 1))
done
"$ffmpeg" -hide_banner -loglevel error -y "$@" -filter_complex "${graph}${rows}vstack=inputs=$i" -frames:v 1 "$out"
[ -s "$out" ] || { echo "eve_entry_proof_sheet.sh: FAILED: no sheet written" >&2; exit 1; }
echo "wrote $out"
