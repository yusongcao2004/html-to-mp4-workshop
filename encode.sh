#!/bin/sh
set -eu
export LC_ALL=C

fail() { printf '%s\n' "$*" >&2; exit 1; }
[ "$#" -eq 3 ] || fail 'Usage: sh encode.sh FRAME_DIR FPS OUTPUT.mp4'
fps=$2
case $fps in
    [1-9]|[1-5][0-9]|60) ;;
    *) fail 'FPS must be an integer from 1 to 60.' ;;
esac
[ -n "$1" ] || fail 'Frame directory must not be empty.'
case $3 in *.mp4) ;; *) fail 'Output must end in .mp4.' ;; esac
case $3 in /*) output=$3 ;; *) output=$PWD/$3 ;; esac
[ ! -e "$output" ] && [ ! -L "$output" ] || fail 'Output already exists.'

ffmpeg=$(command -v ffmpeg) || fail 'ffmpeg is required.'
case $ffmpeg in /*) ;; *) ffmpeg=$PWD/$ffmpeg ;; esac

case $1 in /*) frames=$1 ;; *) frames=./$1 ;; esac
[ -d "$frames" ] || fail 'Frame directory does not exist.'
count=0
for path in "$frames"/frame-*.png; do
    frame=${path##*/}
    [ -f "$path" ] && [ -r "$path" ] || fail 'Frame directory has no readable frame sequence.'
    [ -s "$path" ] || fail "Empty frame: $frame."
    expected=$(printf 'frame-%06d.png' "$count")
    [ "$frame" = "$expected" ] || fail "Expected $expected, found $frame."
    count=$((count + 1))
    [ "$count" -le "$((fps * 10))" ] || fail 'Frame sequence exceeds ten seconds.'
done

# Round the exact duration to the nearest audio sample (48 kHz).
samples=$(((count * 48000 + fps / 2) / fps))
# One 80 ms, sine-squared window around a 660 Hz tone every half second.
click='if(lt(mod(t,0.5),0.08),0.38*sin(2*PI*660*t)*pow(sin(PI*mod(t,0.5)/0.08),2),0)'
audio="aevalsrc='$click':s=48000:c=mono,atrim=end_sample=$samples"

output_dir=${output%/*}/
tmp=$(mktemp -d "${output_dir}.encode.XXXXXXXX")
movie=$tmp/${output##*/}
trap 'rm -f "$movie"; rmdir "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
(cd -P "$frames" && "$ffmpeg" -nostdin -hide_banner -loglevel error -xerror \
    -framerate "$fps" -start_number 0 -start_number_range 1 -i 'frame-%06d.png' \
    -f lavfi -i "$audio" -map 0:v:0 -map 1:a:0 \
    -c:v libx264 -pix_fmt yuv420p -crf 18 -c:a aac -b:a 96k \
    -movie_timescale 48000 -movflags +faststart "$movie")
# Link by basename in the parent directory, even if the target has just appeared.
ln "$movie" "$output_dir" || fail 'Could not publish output; the destination may already exist.'
