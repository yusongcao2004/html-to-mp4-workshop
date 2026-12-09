# Check an export

Run these commands in the same shell after the README example. The report checker reads the picture dimensions, frame count, frame rate, audio format and the start time and duration of each track. For AAC it allows one 1,024-sample block plus a millisecond of timestamp rounding.

```sh
ffprobe -v error -show_streams -show_format -of json "$work/orbit.mp4" > "$work/report.json"
"${PYTHON:-python3}" verify.py "$work/report.json" 20 200
"${PYTHON:-python3}" tests/check-sync.py ffmpeg "$work/orbit.mp4" 20 200
```

The second check reads each frame's presentation time and the brightness of an 8 by 8 pixel patch at the center of the square. It expects a bright square for the first 120 ms of every half second. It measures the decoded audio in 5 ms windows. Each full tone lasts 80 ms and peaks near 40 ms. If the clip ends during a tone, the check uses the complete windows available before the cut.

## Reproduce the missing-track failure

`tests/fixtures/video-only.json` describes an eight-frame picture track with its audio omitted. From the repository directory, run:

```sh
"${PYTHON:-python3}" verify.py tests/fixtures/video-only.json 8 8
```

The expected exit code is 1. The diagnostic is `FAIL: expected one audio stream, found 0`. The test suite also removes the audio from a real movie and feeds its ffprobe report to the same checker.

## Check playback

Open the ten-second MP4 in a player with sound. Watch the square at the upper left and listen for one short tone on each flash. Check the first flash, several in the middle, and the last one at 9.5 seconds. Speaker or display delay can affect what you hear and see together.

To exercise Chromium explicitly, run the following from the repository directory with a working Playwright browser. This selects only the browser renderer and prints a diagnostic if it is unavailable.

```sh
trial=$(mktemp -d) &&
node render.mjs "$trial/frames" 8 8 browser &&
sh encode.sh "$trial/frames" 8 "$trial/short.mp4"
```
