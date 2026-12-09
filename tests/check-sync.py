"""Measure the beat lamp and tone in the decoded workshop clip."""

import argparse
import array
import math
import os
import subprocess
import sys


RATE = 48000


def decode(ffmpeg, clip, options):
    command = [ffmpeg, "-nostdin", "-v", "error", "-xerror", "-copyts", "-i", clip, *options, "pipe:1"]
    return subprocess.run(command, stdout=subprocess.PIPE, check=True).stdout


def check_lamp(ffmpeg, clip, fps, frames):
    # Print the presentation time and mean brightness of each lamp patch.
    metrics = decode(ffmpeg, clip, [
        "-map", "0:v:0", "-vf",
        r"crop=8:8:52:48,signalstats,metadata=print:key=lavfi.signalstats.YAVG:file='pipe\:1'",
        "-fps_mode", "passthrough", "-f", "null",
    ]).splitlines()
    if len(metrics) != frames * 2:
        raise ValueError(f"expected {frames} decoded lamp samples")
    for frame in range(frames):
        time = float(metrics[2 * frame].split(b"pts_time:")[-1])
        if abs(time - frame / fps) > 0.001:
            raise ValueError(f"frame {frame}: presentation time {time:g} s, expected {frame / fps:g} s")
        level = float(metrics[2 * frame + 1].split(b"=")[-1])
        on = (frame * 1000) % (fps * 500) < fps * 120
        if (on and level < 190) or (not on and level > 75):
            expected = "bright" if on else "dark"
            raise ValueError(f"frame {frame}: lamp should be {expected}, measured {level:.0f}/255")


def rms(samples):
    return math.sqrt(sum(x * x for x in samples) / len(samples)) / 32768


def check_tone(ffmpeg, clip, fps, frames):
    raw = decode(ffmpeg, clip, [
        "-map", "0:a:0", "-af", "aresample=48000:async=1:first_pts=0",
        "-ac", "1", "-f", "s16le",
    ])
    samples = array.array("h")
    samples.frombytes(raw)
    if sys.byteorder == "big":
        samples.byteswap()
    length = round(frames * RATE / fps)
    if len(samples) < length:
        raise ValueError("audio ends before the last video frame interval is complete")

    block = RATE // 200  # Measure five milliseconds at a time.
    peak_slack = min(0.012, 0.45 / fps)
    beats = 0
    for start in range(0, length, RATE // 2):
        end = min(start + RATE // 2, length)
        levels = [rms(samples[i:i + block]) for i in range(start, end - block + 1, block)]
        if not levels:
            break  # The remaining audio is shorter than one measurement window.
        peak = max(levels)
        beat = start / RATE
        # A clip can end during the rising part of the 80 ms sine-squared pulse.
        expected_peak = min(0.040, (len(levels) - 0.5) * block / RATE)
        if peak < 0.05 * math.sin(math.pi * expected_peak / 0.080) ** 2:
            raise ValueError(f"no audible pulse at {beat:.3f} s")
        peak_time = (levels.index(peak) + 0.5) * block / RATE
        if abs(peak_time - expected_peak) > peak_slack:
            raise ValueError(f"beat at {beat:.3f} s: tone peaks {peak_time * 1000:.1f} ms into beat")
        if any(level > 0.01 for level in levels[20:]):
            raise ValueError(f"beat at {beat:.3f} s: sound in the quiet interval")
        beats += 1
    if beats == 0:
        raise ValueError("clip needs at least one 5 ms audio measurement window")
    return beats


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ffmpeg")
    parser.add_argument("clip")
    parser.add_argument("fps", type=int)
    parser.add_argument("frames", type=int)
    args = parser.parse_args()
    try:
        if args.fps < 1 or args.frames < 1:
            raise ValueError("fps and frame count must be positive")
        clip = os.path.abspath(args.clip)
        check_lamp(args.ffmpeg, clip, args.fps, args.frames)
        beats = check_tone(args.ffmpeg, clip, args.fps, args.frames)
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1
    print(f"PASS: {args.frames} lamp frames and {beats} audio beats match the timeline")
    return 0


if __name__ == "__main__":
    sys.exit(main())
