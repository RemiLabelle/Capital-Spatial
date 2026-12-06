#!/usr/bin/env bash
# Makes the opening cutscene's sound kit with ffmpeg's own sources (no downloads), on the model of
# make_eve_entry_sounds.sh: loops cross-faded onto themselves (or built from whole-hertz tones whose periods divide
# the loop) so they loop without a seam, one-shots with short fades in and out, every one normalised to a peak.
# Every noise source is seeded and aevalsrc's random() is deterministic, so the same ffmpeg build writes the same
# fourteen files, byte for byte. Re-runnable: it overwrites its outputs, and writes only under
# assets/cutscenes/opening/sfx/ (next to this script's folder).
# Usage: sh tools/make_opening_sounds.sh [ffmpeg]
# The ffmpeg is the argument, else $FFMPEG, else the one installed beside the other tools of this project.
# Writes 44.1 kHz, 16-bit stereo: loops city_air, taxi_hover, roof_wind, cockpit_hum, turbine_spool; one-shots
# taxi_settle, taxi_away, step_a, step_b, bill, hatch, lift_off, warp, arrival (.wav).
set -euo pipefail
FF="${1:-${FFMPEG:-/c/Users/Remi/Downloads/ffmpeg-7.1.1-essentials_build/bin/ffmpeg.exe}}"
OUT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/assets/cutscenes/opening/sfx"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT"
R=44100

ff() { "$FF" -hide_banner -loglevel error -y "$@"; }

# normalize IN OUT PEAK_DB
normalize() {
  local peak gain
  # The raw sounds are floats and may be over full scale; volumedetect reads 16 bits, so it measures 30 dB down.
  peak=$("$FF" -hide_banner -i "$1" -af "volume=-30dB,volumedetect" -f null - 2>&1 | sed -n 's/.*max_volume: \(-\?[0-9.]*\) dB.*/\1/p' | awk '{print $1 + 30}')
  gain=$(awk "BEGIN{print $3 - ($peak)}")
  ff -i "$1" -af "volume=${gain}dB" -ar $R -c:a pcm_s16le "$2"
  echo "$(basename "$2"): peak $peak dB -> $3 dB"
}

# loop NAME SECONDS CROSSFADE FILTERGRAPH(that makes [out] of SECONDS+CROSSFADE seconds) PEAK_DB
# The last CROSSFADE seconds fade out under the first CROSSFADE seconds fading in, so the sample after the last is
# the one that followed it in the raw sound.
loop() {
  local name=$1 len=$2 xf=$3 graph=$4
  ff -filter_complex "$graph" -map "[out]" -ar $R -c:a pcm_f32le "$TMP/${name}_raw.wav"
  ff -i "$TMP/${name}_raw.wav" -filter_complex \
    "[0]atrim=0:${len},asetpts=PTS-STARTPTS,afade=t=in:d=${xf}:curve=qsin[a];[0]atrim=${len}:$(awk "BEGIN{print $len + $xf}"),asetpts=PTS-STARTPTS,afade=t=out:d=${xf}:curve=qsin,apad=whole_dur=${len}[b];[a][b]amix=inputs=2:normalize=0:duration=first[m]" \
    -map "[m]" -ar $R -c:a pcm_f32le "$TMP/${name}_loop.wav"
  normalize "$TMP/${name}_loop.wav" "$OUT/${name}.wav" "$5"
}

# oneshot NAME PEAK_DB FILTERGRAPH(that makes [out], faded in and out by itself)
oneshot() {
  ff -filter_complex "$3" -map "[out]" -ar $R -c:a pcm_f32le "$TMP/$1_raw.wav"
  normalize "$TMP/$1_raw.wav" "$OUT/$1.wav" "$2"
}

stereo_noise() { # colour seconds seedL seedR label
  echo "anoisesrc=d=$2:c=$1:r=$R:a=0.8:s=$3[$5l];anoisesrc=d=$2:c=$1:r=$R:a=0.8:s=$4[$5r];[$5l][$5r]join=inputs=2:channel_layout=stereo[$5]"
}

# Distant city hum: pink air, a faint wash of traffic breathing once per loop, a 55 Hz mains-like drone (8 s is
# whole periods of 55 Hz and of the 0.125 Hz breath, so those two are seamless by themselves).
loop city_air 8 1.5 "$(stereo_noise pink 9.5 101 102 w);$(stereo_noise brown 9.5 103 104 t);aevalsrc=exprs='0.5*sin(2*PI*55*t)|0.5*sin(2*PI*55*t+0.3)':s=$R:d=9.5[h];[w]highpass=f=90,lowpass=f=1100,volume=0.9[wa];[t]bandpass=f=260:width_type=o:w=2,tremolo=f=0.125:d=0.45,volume=2.2[ta];[h]lowpass=f=120,volume=0.35[ha];[wa][ta][ha]amix=inputs=3:normalize=0[out]" -8

# Soft electric hover whine: a 420 Hz tone with a slow wobble in its pitch (0.5 Hz) and in its level (0.25 Hz), a
# quiet octave above and a breath of air. 4 s is whole periods of every one of them.
loop taxi_hover 4 0.5 "$(stereo_noise pink 4.5 111 112 n);aevalsrc=exprs='(sin(2*PI*420*t+5*sin(2*PI*0.5*t))+0.35*sin(2*PI*840*t+8*sin(2*PI*0.5*t))+0.08*sin(2*PI*1260*t))*(0.8+0.2*sin(2*PI*0.25*t))|(sin(2*PI*420*t+5*sin(2*PI*0.5*t)+0.5)+0.35*sin(2*PI*840*t+8*sin(2*PI*0.5*t)+0.9)+0.08*sin(2*PI*1260*t))*(0.8+0.2*sin(2*PI*0.25*t+0.4))':s=$R:d=4.5[w];[n]bandpass=f=1400:width_type=o:w=2,volume=0.7[na];[w]lowpass=f=3200,volume=0.5[wa];[wa][na]amix=inputs=2:normalize=0[out]" -8

# High-altitude wind: pink noise in a mid band, two slow gusts per loop (0.25 Hz, 8 s holds two periods) and a deeper
# swell once per loop, plus a thin whistle that comes and goes.
loop roof_wind 8 1.5 "$(stereo_noise pink 9.5 121 122 w);$(stereo_noise pink 9.5 123 124 v);$(stereo_noise brown 9.5 125 126 b);[w]highpass=f=300,lowpass=f=3800,bandpass=f=1000:width_type=o:w=2.5,tremolo=f=0.25:d=0.6[wa];[v]bandpass=f=1900:width_type=o:w=0.35,tremolo=f=0.125:d=0.9,volume=3[va];[b]lowpass=f=420,tremolo=f=0.125:d=0.4,volume=1.6[ba];[wa][va][ba]amix=inputs=3:normalize=0[out]" -8

# Low steady cabin drone: 55 Hz and its harmonics (6 s is whole periods of each), a slightly detuned second voice
# beating at 1 Hz and a quiet lowpassed air.
loop cockpit_hum 6 1 "$(stereo_noise brown 7 131 132 n);aevalsrc=exprs='(0.5*sin(2*PI*55*t)+0.28*sin(2*PI*110*t)+0.1*sin(2*PI*165*t)+0.06*sin(2*PI*220*t)+0.3*sin(2*PI*56*t))*(0.9+0.1*sin(2*PI*0.5*t))|(0.5*sin(2*PI*55*t+0.5)+0.28*sin(2*PI*110*t+0.8)+0.1*sin(2*PI*165*t)+0.06*sin(2*PI*220*t+1.1)+0.3*sin(2*PI*56*t+0.3))*(0.9+0.1*sin(2*PI*0.5*t+0.6))':s=$R:d=7[h];[n]lowpass=f=300,volume=0.8[na];[h]lowpass=f=900,volume=0.55[ha];[na][ha]amix=inputs=2:normalize=0[out]" -8

# Spooled-up turbines: a body of low noise, a band of air around 900 Hz beating at 12 Hz and two whines at whole
# hertz (4 s is whole periods of all of them). The cutscene pitches it up and down as the turbines spool.
loop turbine_spool 4 0.5 "$(stereo_noise brown 4.5 141 142 b);$(stereo_noise pink 4.5 143 144 p);aevalsrc=exprs='0.5*sin(2*PI*620*t+0.8*sin(2*PI*3*t))+0.25*sin(2*PI*1240*t)|0.5*sin(2*PI*622*t+0.8*sin(2*PI*3*t))+0.25*sin(2*PI*1242*t)':s=$R:d=4.5[w];[b]lowpass=f=240,lowpass=f=240,volume=3[ba];[p]bandpass=f=900:width_type=o:w=2,tremolo=f=12:d=0.3,volume=1.4[pa];[w]lowpass=f=2400,volume=0.18[wa];[ba][pa][wa]amix=inputs=3:normalize=0[out]" -8

# The car lowering and settling (1.2 s): a whine gliding down from 520 to 180 Hz, a short hiss of air, a soft thump
# as it touches at 0.85 s.
oneshot taxi_settle -5 "aevalsrc=exprs='sin(2*PI*(520*t-141.67*t*t))*0.5*(1-0.5*t/1.2)+gte(t,0.85)*(sin(2*PI*58*(t-0.85))*exp(-10*(t-0.85))*1.1+sin(2*PI*110*(t-0.85))*exp(-22*(t-0.85))*0.3)':s=$R:d=1.2,aformat=channel_layouts=stereo,lowpass=f=2600[tone];$(stereo_noise pink 1.2 151 152 n);[n]bandpass=f=2200:width_type=o:w=1.5,afade=t=in:d=0.2:curve=qsin,afade=t=out:st=0.5:d=0.6:curve=exp,volume=0.5[hiss];[tone][hiss]amix=inputs=2:normalize=0,afade=t=in:d=0.04,afade=t=out:st=1.0:d=0.2[out]"

# The car pulling off (4 s): the whine from 600 to 400 Hz while it recedes, the wash of air thinning away, all
# fading out over the whole length.
oneshot taxi_away -5 "aevalsrc=exprs='sin(2*PI*(600*t-25*t*t))*0.5*min(1,t/0.15)|sin(2*PI*(600*t-25*t*t)+0.4)*0.5*min(1,t/0.15)':s=$R:d=4,lowpass=f=2400[tone];$(stereo_noise pink 4 161 162 n);[n]bandpass=f=1100:width_type=o:w=2,volume=0.7[hiss];[tone][hiss]amix=inputs=2:normalize=0,afade=t=in:d=0.1,afade=t=out:st=0:d=4:curve=exp[out]"

# Two soft steps on concrete (0.2 s): a muffled low thud, a short burst of grit, a scuff of the heel on the second.
oneshot step_a -9 "aevalsrc=exprs='min(1,t/0.003)*(sin(2*PI*95*t)*exp(-38*t)*0.9+(random(0)*2-1)*exp(-80*t)*0.45)':s=$R:d=0.2,highpass=f=70,lowpass=f=3200,aformat=channel_layouts=stereo,afade=t=out:st=0.14:d=0.06[out]"
oneshot step_b -9 "aevalsrc=exprs='min(1,t/0.003)*(sin(2*PI*118*t)*exp(-46*t)*0.8+(random(1)*2-1)*exp(-60*t)*0.5+gte(t,0.085)*(random(2)*2-1)*exp(-110*(t-0.085))*0.22)':s=$R:d=0.2,highpass=f=70,lowpass=f=3600,aformat=channel_layouts=stereo,afade=t=out:st=0.14:d=0.06[out]"

# A paper bill rustling (0.4 s): three crumples of grit and a few sparse crackles.
oneshot bill -10 "aevalsrc=exprs='(random(0)*2-1)*(exp(-pow((t-0.08)/0.04,2))+0.7*exp(-pow((t-0.18)/0.05,2))+0.5*exp(-pow((t-0.29)/0.04,2)))+if(lt(random(1),0.003),(random(2)*2-1)*1.5,0)*exp(-pow((t-0.18)/0.12,2))':s=$R:d=0.4,highpass=f=1500,lowpass=f=9000,aformat=channel_layouts=stereo,afade=t=in:d=0.02,afade=t=out:st=0.3:d=0.1[out]"

# A pneumatic hatch closing (1.5 s): a hiss of air and a servo gliding down for 0.95 s, then the seal's thump at 1.0 s
# and a short sigh.
oneshot hatch -4 "$(stereo_noise pink 1.5 171 172 n);[n]bandpass=f=3000:width_type=o:w=2,afade=t=in:d=0.1:curve=qsin,afade=t=out:st=0.8:d=0.2,volume=0.7[hiss];$(stereo_noise pink 1.5 173 174 m);[m]bandpass=f=1800:width_type=o:w=2,afade=t=in:st=1.0:d=0.01,afade=t=out:st=1.02:d=0.4:curve=exp,volume=0.35[sigh];aevalsrc=exprs='sin(2*PI*(170*t-25*t*t))*0.12*between(t,0,0.95)*min(1,t/0.05)*min(1,(0.95-t)/0.05)+gte(t,1)*(sin(2*PI*62*(t-1))*exp(-12*(t-1))*0.95+sin(2*PI*115*(t-1))*exp(-25*(t-1))*0.3)':s=$R:d=1.5,aformat=channel_layouts=stereo,lowpass=f=5000[body];[hiss][sigh][body]amix=inputs=3:normalize=0,afade=t=in:d=0.02,afade=t=out:st=1.3:d=0.2[out]"

# The lift-off swell (5 s): a low roar growing under a mid roar that comes in later, and a turbine whine climbing from
# 300 to 900 Hz, all rising to the end and eased out over its last 0.6 s.
oneshot lift_off -4 "$(stereo_noise brown 5 181 182 a);$(stereo_noise pink 5 183 184 b);[a]lowpass=f=220,lowpass=f=300,afade=t=in:d=4.4:curve=qsin,volume=3[low];[b]bandpass=f=700:width_type=o:w=2.2,afade=t=in:st=0.8:d=4:curve=exp,volume=1.2[mid];aevalsrc=exprs='sin(2*PI*(300*t+60*t*t))*0.22*pow(t/5,1.5)|sin(2*PI*(300*t+60*t*t)+0.5)*0.22*pow(t/5,1.5)':s=$R:d=5,lowpass=f=2400[whine];[low][mid][whine]amix=inputs=3:normalize=0,afade=t=in:d=0.1,afade=t=out:st=4.4:d=0.6:curve=qsin[out]"

# The warp (9.2 s, exactly the length of the warp view): a sweep rising from 140 to 1800 Hz over 4.8 s under a thickening
# air, a held shimmer of detuned bright tones from 4.4 s, and the release from 7.6 s, a long fall from 1200 to 200 Hz
# while the shimmer dies away.
oneshot warp -4 "aevalsrc=exprs='(sin(2*PI*263.4*(exp(0.5316*t)-1))+0.25*sin(2*PI*526.8*(exp(0.5316*t)-1)))*0.5*pow(t/4.8,1.4)|(sin(2*PI*263.4*(exp(0.5316*t)-1)+0.4)+0.25*sin(2*PI*526.8*(exp(0.5316*t)-1)+0.4))*0.5*pow(t/4.8,1.4)':s=$R:d=4.8,afade=t=out:st=4.2:d=0.6,adelay=0|0,apad=whole_dur=9.2[sweep];$(stereo_noise pink 4.8 191 192 n);[n]highpass=f=1200,afade=t=in:d=4.4:curve=exp,afade=t=out:st=4.2:d=0.6,volume=0.35,apad=whole_dur=9.2[air];aevalsrc=exprs='(0.25*sin(2*PI*1320*t)+0.2*sin(2*PI*1324.5*t)+0.15*sin(2*PI*1760*t)+0.12*sin(2*PI*1767*t)+0.08*sin(2*PI*2640*t)+0.2*sin(2*PI*220*t))*(0.7+0.3*sin(2*PI*5*t))|(0.25*sin(2*PI*1322*t+0.7)+0.2*sin(2*PI*1326.5*t)+0.15*sin(2*PI*1762*t+0.4)+0.12*sin(2*PI*1769*t)+0.08*sin(2*PI*2642*t)+0.2*sin(2*PI*220*t+0.5))*(0.7+0.3*sin(2*PI*5*t+1.3))':s=$R:d=4.8,afade=t=in:d=0.6:curve=qsin,afade=t=out:st=2.8:d=2.0:curve=qsin,adelay=4400|4400,apad=whole_dur=9.2[shimmer];aevalsrc=exprs='sin(2*PI*(1200*t-(400*t*t)+(40*t*t*t)))*0.3*exp(-1.3*t)*min(1,t/0.2)|sin(2*PI*(1200*t-(400*t*t)+(40*t*t*t))+0.5)*0.3*exp(-1.3*t)*min(1,t/0.2)':s=$R:d=1.6,afade=t=out:st=1.0:d=0.6,adelay=7600|7600,apad=whole_dur=9.2[fall];[sweep][air][shimmer][fall]amix=inputs=4:normalize=0,atrim=0:9.2,afade=t=in:d=0.05,afade=t=out:st=8.7:d=0.5[out]"

# The arrival (2.5 s): a soft low boom falling from 58 Hz with a breath of low noise, then a bright tail of glassy
# partials that echo and die away.
oneshot arrival -5 "aevalsrc=exprs='sin(2*PI*(58*t-6*t*t))*exp(-2.2*t)*min(1,t/0.01)*0.9+sin(2*PI*1760*t)*exp(-1.6*(t-0.06))*min(1,t/0.05)*0.1+sin(2*PI*2637*t)*exp(-2.0*(t-0.06))*min(1,t/0.05)*0.07+sin(2*PI*3520*t)*exp(-2.4*(t-0.06))*min(1,t/0.05)*0.04':s=$R:d=2.5,aformat=channel_layouts=stereo,aecho=0.8:0.5:90|137:0.3|0.22[tone];$(stereo_noise brown 2.5 201 202 n);[n]lowpass=f=180,afade=t=in:d=0.02,afade=t=out:st=0.05:d=1.4:curve=exp,volume=1.5[rumble];[tone][rumble]amix=inputs=2:normalize=0,atrim=0:2.5,afade=t=in:d=0.01,afade=t=out:st=1.9:d=0.6[out]"
