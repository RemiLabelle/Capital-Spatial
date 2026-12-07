#!/usr/bin/env bash
# Makes the Eve entry cutscene's sound kit with ffmpeg's own sources (no downloads): loops cross-faded onto themselves
# so they loop without a seam, one-shots normalised. Every noise source is seeded and aevalsrc's random() is
# deterministic, so the same ffmpeg build writes the same eight files, byte for byte.
# Usage: bash tools/make_eve_entry_sounds.sh <ffmpeg> <output folder>   (bash: it uses pipefail and local)
# For example: bash tools/make_eve_entry_sounds.sh "$FF" assets/cutscenes/eve_entry/sfx
# Writes 44.1 kHz, 16-bit rumble_loop, roar_loop, wind_loop, cockpit_hum_loop, alarm, boom, whoosh and crackle (.wav).
set -euo pipefail
if [ "$#" -ne 2 ]; then
  echo "usage: $0 <ffmpeg> <output folder>" >&2
  exit 2
fi
FF="$1"
OUT="$2"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT"
R=44100

ff() { "$FF" -hide_banner -loglevel error -y "$@"; }

# loop NAME SECONDS CROSSFADE FILTERGRAPH(that makes [out] of SECONDS+CROSSFADE seconds) PEAK_DB
loop() {
  local name=$1 len=$2 xf=$3 graph=$4
  ff -filter_complex "$graph" -map "[out]" -ar $R -c:a pcm_s16le "$TMP/${name}_raw.wav"
  ff -i "$TMP/${name}_raw.wav" -filter_complex \
    "[0]atrim=0:${len},asetpts=PTS-STARTPTS,afade=t=in:d=${xf}:curve=qsin[a];[0]atrim=${len}:$(awk "BEGIN{print $len + $xf}"),asetpts=PTS-STARTPTS,afade=t=out:d=${xf}:curve=qsin,apad=whole_dur=${len}[b];[a][b]amix=inputs=2:normalize=0:duration=first[m]" \
    -map "[m]" -ar $R -c:a pcm_s16le "$TMP/${name}_loop.wav"
  normalize "$TMP/${name}_loop.wav" "$OUT/${name}.wav" "$5"
}

# normalize IN OUT PEAK_DB
normalize() {
  local peak gain
  peak=$("$FF" -hide_banner -i "$1" -af volumedetect -f null - 2>&1 | sed -n 's/.*max_volume: \(-\?[0-9.]*\) dB.*/\1/p')
  gain=$(awk "BEGIN{print $3 - ($peak)}")
  ff -i "$1" -af "volume=${gain}dB" -ar $R -c:a pcm_s16le "$2"
  echo "$(basename "$2"): peak $peak dB -> $3 dB"
}

stereo_noise() { # colour seconds seedL seedR label
  echo "anoisesrc=d=$2:c=$1:r=$R:a=0.8:s=$3[$5l];anoisesrc=d=$2:c=$1:r=$R:a=0.8:s=$4[$5r];[$5l][$5r]join=inputs=2:channel_layout=stereo[$5]"
}

# Deep brown-noise rumble, slow swell (3 swells in 6 s).
loop rumble_loop 6 1 "$(stereo_noise brown 7 11 12 n);[n]lowpass=f=150,lowpass=f=150,lowpass=f=320,tremolo=f=0.5:d=0.35[out]" -6

# Plasma roar: band of pink noise around 600 Hz over a low body, a slow wobble and a jet-like swirl.
loop roar_loop 6 1 "$(stereo_noise pink 7 21 22 p);$(stereo_noise brown 7 23 24 b);[p]bandpass=f=650:width_type=o:w=2.2,flanger=delay=4:depth=3:speed=0.5:regen=20[pp];[b]lowpass=f=260[bb];[pp][bb]amix=inputs=2:weights=1 0.9:normalize=0,tremolo=f=0.5:d=0.25,tremolo=f=6:d=0.12[out]" -6

# High airy wind, gusting (2 gusts in 8 s).
loop wind_loop 8 1.5 "$(stereo_noise pink 9.5 31 32 w);[w]highpass=f=700,lowpass=f=5200,bandpass=f=1800:width_type=o:w=2.5,tremolo=f=0.25:d=0.55[out]" -6

# Low electrical hum: whole-hertz harmonics, so 4 s is a whole number of periods (seamless without a crossfade).
ff -filter_complex "aevalsrc=exprs='(0.30*sin(2*PI*60*t)+0.16*sin(2*PI*120*t)+0.07*sin(2*PI*180*t)+0.04*sin(2*PI*300*t))*(0.85+0.15*sin(2*PI*0.5*t))|(0.30*sin(2*PI*60*t+0.4)+0.16*sin(2*PI*120*t+0.9)+0.07*sin(2*PI*180*t)+0.04*sin(2*PI*300*t+1.3))*(0.85+0.15*sin(2*PI*0.5*t))':s=$R:d=4[out]" -map "[out]" -ar $R -c:a pcm_s16le "$TMP/cockpit_hum_raw.wav"
normalize "$TMP/cockpit_hum_raw.wav" "$OUT/cockpit_hum_loop.wav" -8

# Alarm: two short beeps, high then low, square-ish tones with soft edges.
ff -filter_complex "aevalsrc=exprs='(between(t,0.0,0.16)*(sin(2*PI*1320*t)+0.33*sin(2*PI*3960*t)+0.2*sin(2*PI*6600*t))*min(1,min(t/0.005,(0.16-t)/0.005)))+(between(t,0.24,0.40)*(sin(2*PI*990*t)+0.33*sin(2*PI*2970*t)+0.2*sin(2*PI*4950*t))*min(1,min((t-0.24)/0.005,(0.40-t)/0.005)))':s=$R:d=0.5:c=mono,aformat=channel_layouts=stereo[out]" -map "[out]" -ar $R -c:a pcm_s16le "$TMP/alarm_raw.wav"
normalize "$TMP/alarm_raw.wav" "$OUT/alarm.wav" -3

# Sonic boom / punching through the cloud deck: a sharp crack, a falling sub thump and a long low roll.
ff -filter_complex "anoisesrc=d=0.06:c=white:r=$R:a=1:s=41,lowpass=f=2500,afade=t=out:d=0.06:curve=exp,apad=whole_dur=3[crack];aevalsrc=exprs='sin(2*PI*(52*t-7*t*t))*exp(-1.7*t)*min(1,t/0.004)':s=$R:d=3[thump];anoisesrc=d=3:c=brown:r=$R:a=1:s=42,lowpass=f=220,lowpass=f=220,afade=t=in:d=0.02,afade=t=out:st=0.1:d=2.8:curve=exp[roll];[crack][thump][roll]amix=inputs=3:weights=0.55 1 1.1:normalize=0,aformat=channel_layouts=stereo[out]" -map "[out]" -ar $R -c:a pcm_s16le "$TMP/boom_raw.wav"
normalize "$TMP/boom_raw.wav" "$OUT/boom.wav" -2

# Plasma crackle: sparse random snaps, bright, in bursts.
ff -filter_complex "aevalsrc=exprs='if(lt(random(0),0.0035),random(1)*2-1,0)*(0.5+0.5*sin(2*PI*2.2*t))|if(lt(random(2),0.0035),random(3)*2-1,0)*(0.5+0.5*sin(2*PI*2.2*t+1.7))':s=$R:d=1.6,highpass=f=1200,lowpass=f=8000,aecho=0.8:0.5:7|13:0.4|0.3,afade=t=in:d=0.05,afade=t=out:st=1.2:d=0.4[out]" -map "[out]" -ar $R -c:a pcm_s16le "$TMP/crackle_raw.wav"
normalize "$TMP/crackle_raw.wav" "$OUT/crackle.wav" -4

# Whoosh: a pass-by, the low band first and the high band after its peak.
ff -filter_complex "$(stereo_noise pink 1.6 51 52 a);$(stereo_noise pink 1.6 53 54 c);[a]bandpass=f=500:width_type=o:w=1.5,afade=t=in:d=0.55:curve=exp,afade=t=out:st=0.6:d=0.7:curve=exp[lo];[c]bandpass=f=2200:width_type=o:w=1.5,afade=t=in:st=0.25:d=0.5:curve=exp,afade=t=out:st=0.75:d=0.6:curve=exp[hi];[lo][hi]amix=inputs=2:normalize=0[out]" -map "[out]" -ar $R -c:a pcm_s16le "$TMP/whoosh_raw.wav"
normalize "$TMP/whoosh_raw.wav" "$OUT/whoosh.wav" -3
