"""Check the FFprobe JSON report for one workshop export."""

import argparse
import json
import sys
from fractions import Fraction


def number(stream, field):
    try:
        return Fraction(str(stream[field]))
    except (KeyError, ValueError, ZeroDivisionError) as exc:
        track = stream.get("codec_type", "unknown")
        raise ValueError(f"{track} stream has a missing or invalid {field}") from exc


def one_stream(streams, kind):
    matches = [stream for stream in streams if stream.get("codec_type") == kind]
    if len(matches) != 1:
        raise ValueError(f"expected one {kind} stream, found {len(matches)}")
    return matches[0]


def check_time(stream, field, target, tolerance):
    actual = number(stream, field)
    if field == "duration" and actual <= 0:
        raise ValueError(f"{stream['codec_type']} duration must be positive")
    if abs(actual - target) > tolerance:
        kind = stream["codec_type"]
        raise ValueError(f"{kind} {field} is {actual} s, expected {target} s")


def verify(report, fps, frames):
    if fps <= 0 or frames <= 0:
        raise ValueError("fps and frame count must be positive")
    if not isinstance(report, dict) or not isinstance(report.get("streams"), list):
        raise ValueError("report must contain a streams array")
    streams = report["streams"]
    if any(not isinstance(stream, dict) for stream in streams):
        raise ValueError("each stream must be an object")

    video = one_stream(streams, "video")
    audio = one_stream(streams, "audio")
    if len(streams) != 2:
        raise ValueError(f"expected two streams in total, found {len(streams)}")

    container = report.get("format")
    if not isinstance(container, dict):
        raise ValueError("report must contain a format object")
    tags = container.get("tags")
    names = str(container.get("format_name", "")).split(",")
    brand = tags.get("major_brand") if isinstance(tags, dict) else None
    # FFprobe shares the format name across MP4, QuickTime and other containers.
    if "mp4" not in names or brand not in ("isom", "iso2", "mp41", "mp42"):
        raise ValueError("expected an MP4 container with a workshop-compatible brand")
    if video.get("codec_name") != "h264" or video.get("pix_fmt") != "yuv420p":
        raise ValueError("expected H.264 video with yuv420p pixels")
    if number(video, "width") != 640 or number(video, "height") != 360:
        raise ValueError("expected a 640 by 360 video frame")
    if audio.get("codec_name") != "aac" or number(audio, "channels") != 1:
        raise ValueError("expected mono AAC audio")
    if number(audio, "sample_rate") != 48000:
        raise ValueError("expected a 48000 Hz audio track")
    if number(video, "avg_frame_rate") != fps:
        raise ValueError(f"expected {fps} video frames per second")
    if number(video, "nb_frames") != frames:
        raise ValueError(f"expected {frames} video frames")

    duration = Fraction(frames, fps)
    # Allow timestamp rounding, plus one 1024-sample AAC block for audio.
    video_tolerance = Fraction(1, 1000)
    audio_tolerance = video_tolerance + Fraction(1024, 48000)
    for stream, tolerance in ((video, video_tolerance), (audio, audio_tolerance)):
        check_time(stream, "start_time", 0, tolerance)
        check_time(stream, "duration", duration, tolerance)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", help="JSON file from ffprobe -show_streams -show_format")
    parser.add_argument("fps", type=int)
    parser.add_argument("frames", type=int)
    args = parser.parse_args()
    try:
        with open(args.report, encoding="utf-8") as source:
            verify(json.load(source), args.fps, args.frames)
    except (OSError, ValueError) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1
    print(f"PASS: one video and one audio stream, {args.frames} frames at {args.fps} fps")
    return 0


if __name__ == "__main__":
    sys.exit(main())
