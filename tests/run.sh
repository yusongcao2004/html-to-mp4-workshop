#!/bin/sh
set -eu
root=$(CDPATH= cd -P "$(dirname "$0")/.." && pwd -P)
temp=$(mktemp -d)
temp=$(CDPATH= cd -P "$temp" && pwd -P)
export TMPDIR="$temp" PYTHONDONTWRITEBYTECODE=1
passed=0
skipped=0
finish() {
    status=$?
    trap - EXIT
    find "$temp" -depth -delete || status=1
    if [ "$status" -eq 0 ]; then outcome=PASS; else outcome=FAIL; fi
    printf 'SUMMARY: %s (%d passed, %d skipped)\n' "$outcome" "$passed" "$skipped"
    exit "$status"
}
trap finish EXIT
trap 'exit 1' HUP INT TERM

pass() { passed=$((passed + 1)); printf 'PASS: %s\n' "$1"; }
skip() { skipped=$((skipped + 1)); printf 'SKIP: %s\n' "$1"; }
reject() {
    expected=$1
    shift
    status=0
    "$@" >"$temp/rejection" 2>&1 || status=$?
    if [ "$status" -ne 1 ] || ! grep -Fq "$expected" "$temp/rejection"; then
        cat "$temp/rejection" >&2
        printf 'FAIL: expected exit 1 and "%s", got exit %s\n' "$expected" "$status" >&2
        exit 1
    fi
    pass "caught: $expected"
}

# This test exercises the encoder even on a machine without media tools.
reject 'FPS must be an integer from 1 to 60.' sh "$root/encode.sh" "$temp" 0 "$temp/bad.mp4"
. "$root/tests/encode.sh"
py=${PYTHON:-python3}
if command -v "$py" >/dev/null 2>&1; then
    reject 'expected one audio stream, found 0' "$py" "$root/verify.py" "$root/tests/fixtures/video-only.json" 8 8
else
    skip 'Python is unavailable for the report fixture.'
    py=
fi

if ! command -v node >/dev/null 2>&1; then
    skip 'Node is unavailable for rendering and clip checks.'
    exit 0
fi
. "$root/tests/render.sh"
ffmpeg=$(command -v ffmpeg || :)
ffprobe=$(command -v ffprobe || :)
for engine in browser canvas; do
    frames="$temp/$engine frames"
    if node "$root/render.mjs" "$frames" 8 8 "$engine" >"$temp/render.log" 2>&1; then
        pass "$(cat "$temp/render.log")"
    else
        status=$?
        if [ "$status" -eq 77 ]; then
            skip "$engine: $(cat "$temp/render.log")"
            continue
        fi
        cat "$temp/render.log" >&2
        exit "$status"
    fi
    if [ -z "$ffmpeg" ]; then
        skip "$engine: ffmpeg unavailable for encoding."
        continue
    fi
    clip="$temp/$engine.mp4"
    sh "$root/encode.sh" "$frames" 8 "$clip"
    pass "$engine: encoded the one-second clip."
    reject 'Output already exists.' sh "$root/encode.sh" "$frames" 8 "$clip"
    if [ -z "$py" ]; then
        skip "$engine: Python unavailable for the clip checks."
        continue
    fi
    "$py" "$root/tests/check-sync.py" "$ffmpeg" "$clip" 8 8
    passed=$((passed + 1))
    if [ -z "$ffprobe" ]; then
        skip "$engine: ffprobe unavailable for the stream checks."
        continue
    fi
    "$ffprobe" -v error -show_streams -show_format -of json "$clip" >"$temp/report.json"
    "$py" "$root/verify.py" "$temp/report.json" 8 8
    passed=$((passed + 1))
    . "$root/tests/check-reports.sh"
    # Repeat the fixture failure with a real MP4 whose audio has been stripped.
    "$ffmpeg" -nostdin -v error -i "$clip" -map 0:v:0 -c copy "$temp/$engine-muted.mp4"
    "$ffprobe" -v error -show_streams -show_format -of json "$temp/$engine-muted.mp4" >"$temp/report.json"
    reject 'expected one audio stream, found 0' "$py" "$root/verify.py" "$temp/report.json" 8 8
done
