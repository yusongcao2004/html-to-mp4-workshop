# HTML to MP4 workshop

English · [简体中文](README.zh-CN.md) · [Deutsch](README.de.md)

I draw a dot moving along a figure eight. A square flashes every half second. When I export the scene, I add a short tone on each flash. I check the finished movie because a complete set of frames can still produce a silent MP4.

## Preview and export

For a silent preview, I open `scene.html` in a browser and move the time slider.

For export, I use Node.js 20 or later and FFmpeg with the libx264 and AAC encoders on my PATH. I install the packages listed in `package.json` with npm in the repository directory. I can also point `NODE_PATH` at an existing directory containing those packages.

The renderer tries Playwright's Chromium first. To use it, I need the Chromium build for the installed Playwright version. If that executable is missing or the macOS sandbox blocks its launch, the renderer can use the optional `@napi-rs/canvas` package to draw the same scene.

I run this from the repository directory in a POSIX-compatible shell. It creates a new temporary directory and prints the movie's location when encoding succeeds.

```sh
work=$(mktemp -d) &&
work=$(CDPATH= cd -P "$work" && pwd -P) &&
node render.mjs "$work/frames" &&
sh encode.sh "$work/frames" 20 "$work/orbit.mp4" &&
printf '%s\n' "$work/orbit.mp4"
```

The movie is 640 by 360 pixels with H.264 video and mono AAC audio. At 20 fps, the 200 frames cover ten seconds. The last frame starts at 9.95 seconds. I use a new frame directory and a new movie filename for each export.

## Test it

```sh
./tests/run.sh
```

I use Python 3.9 or later and ffprobe for the media checks. I can set `PYTHON` to choose the interpreter. For each available renderer, the tests make a one-second clip at 8 fps, check the tracks and measure the flashes and tones after decoding. The tests then remove the audio from a copy and require the verifier to report the missing track. A saved video-only report exercises the same failure with Python alone.

I read the skip messages to see which checks were unavailable. The verification notes include the saved failure case and commands for checking the ten-second movie. [Verification and playback notes](verify.md)
