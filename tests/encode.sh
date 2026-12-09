# Sourced by run.sh. A stand-in for FFmpeg lets us change the destination
# at precisely the moment an encode finishes, even without any media tools.
mkdir -p "$temp/encoder/tools" "$temp/encoder/frames"
cat >"$temp/encoder/tools/ffmpeg" <<'SH'
#!/bin/sh
set -eu
for movie do :; done
printf 'encoded' >"$movie"
if [ -n "${CREATE_DIRECTORY:-}" ]; then mkdir "$CREATE_DIRECTORY"; fi
SH
chmod +x "$temp/encoder/tools/ffmpeg"
race_directory=
encode_trial() (
    cd "$temp/encoder"
    PATH=tools:/usr/bin:/bin
    export PATH CREATE_DIRECTORY="$race_directory"
    sh "$root/encode.sh" "$@"
)

reject 'Frame directory must not be empty.' encode_trial '' 8 bad.mp4
reject 'Frame directory does not exist.' encode_trial missing 8 bad.mp4
reject 'no readable frame sequence' encode_trial frames 8 bad.mp4
printf 'sample' >"$temp/encoder/frames/frame-000000.png"
: >"$temp/encoder/frames/frame-000001.png"
reject 'Empty frame: frame-000001.png.' encode_trial frames 8 bad.mp4
[ ! -e "$temp/encoder/bad.mp4" ]
rm "$temp/encoder/frames/frame-000001.png"

# Command substitution around dirname would discard this trailing newline.
odd_dir='output &
'
mkdir "$temp/encoder/$odd_dir"
encode_trial frames 8 "$odd_dir/-[1] %.mp4"
[ "$(cat "$temp/encoder/$odd_dir/-[1] %.mp4")" = encoded ]
pass 'encoded to a special-character path using a relative PATH entry.'

race_directory="$temp/encoder/race.mp4" reject 'Could not publish output' \
    encode_trial frames 8 race.mp4
[ -d "$temp/encoder/race.mp4" ]
[ -z "$(ls -A "$temp/encoder/race.mp4")" ]
