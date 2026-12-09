# Called by run.sh with a verified eight-frame clip and its ffprobe report.
"$py" - "$temp/report.json" >"$temp/wrong-size.json" <<'PY'
import json
import sys
with open(sys.argv[1], encoding="utf-8") as source:
    report = json.load(source)
next(s for s in report["streams"] if s["codec_type"] == "video")["width"] = 320
json.dump(report, sys.stdout)
PY
reject 'expected a 640 by 360 video frame' "$py" "$root/verify.py" "$temp/wrong-size.json" 8 8

short_frames="$temp/$engine-short-frames"
mkdir "$short_frames"
cp "$frames/frame-000000.png" "$short_frames/"
sh "$root/encode.sh" "$short_frames" 60 "$temp/$engine-short.mp4"
"$py" "$root/tests/check-sync.py" "$ffmpeg" "$temp/$engine-short.mp4" 60 1
pass "$engine: measured a one-frame clip ending during the first tone."

# The last nine requested samples cross an AAC block boundary at this rate.
node "$root/render.mjs" "$temp/$engine-odd-rate" 41 21 "$engine"
sh "$root/encode.sh" "$temp/$engine-odd-rate" 41 "$temp/$engine-odd-rate.mp4"
"$py" "$root/tests/check-sync.py" "$ffmpeg" "$temp/$engine-odd-rate.mp4" 41 21
pass "$engine: retained the final audio samples at 41 fps."

"$ffmpeg" -nostdin -v error -i "$clip" -vf fps=16 -t 0.5625 \
    -af "volume=0:enable='gte(t,0.48)'" -c:v libx264 -c:a aac -b:a 96k "$temp/$engine-quiet-tail.mp4"
reject 'no audible pulse at 0.500 s' "$py" "$root/tests/check-sync.py" "$ffmpeg" "$temp/$engine-quiet-tail.mp4" 16 9

# Delay the second flash without changing the frame count, average rate or duration.
"$ffmpeg" -nostdin -v error -i "$clip" -vf "settb=1/16,setpts='PTS+eq(N,4)'" \
    -enc_time_base 1/16 -fps_mode passthrough -c:v libx264 -c:a copy "$temp/$engine-late-frame.mp4"
reject 'frame 4: presentation time' "$py" "$root/tests/check-sync.py" "$ffmpeg" "$temp/$engine-late-frame.mp4" 8 8
