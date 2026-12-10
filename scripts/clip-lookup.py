#!/usr/bin/env python3
"""Resolve recorded clips against logs/clips/index.json.

A reference is either a clip id (``clip003``) or a label attached to a clip
(``outpost-enemy-spawn``). Standard library only.

Index shape (the recorder owns writes, this tool preserves the file layout):

    {
      "clips": [
        {
          "id": "clip003",
          "dir": "clip003",
          "frames": 30,
          "fps": 30.0,
          "labels": ["outpost-enemy-spawn"]
        }
      ]
    }

A top-level list of clip objects, and a top-level object mapping ids to clip
objects, are also accepted.
"""

import argparse
import json
import math
import os
import shutil
import sys
from pathlib import Path

FRAME_SUFFIXES = {".png", ".jpg", ".jpeg", ".webp", ".bmp"}
DEFAULT_SAMPLE_FPS = 2.0
DEFAULT_CAPTURE_FPS = 30.0
DEFAULT_OUT_DIR = Path("/tmp/opencode/clips")


def fail(message: str) -> None:
    print(f"clip-lookup: {message}", file=sys.stderr)
    raise SystemExit(1)


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def load_index(path: Path) -> object:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        fail(f"clip index not found: {path}")
    except json.JSONDecodeError as exc:
        fail(f"clip index is not valid JSON: {path} ({exc})")
    raise AssertionError("unreachable")


def iter_entries(index: object) -> list[dict]:
    if isinstance(index, dict) and isinstance(index.get("clips"), list):
        raw_entries = index["clips"]
    elif isinstance(index, list):
        raw_entries = index
    elif isinstance(index, dict):
        raw_entries = []
        for clip_id, entry in index.items():
            if not isinstance(entry, dict):
                fail(f"unsupported clip entry for '{clip_id}': expected an object")
            entry.setdefault("id", clip_id)
            raw_entries.append(entry)
    else:
        fail("unsupported clip index: expected an object or a list")
        raise AssertionError("unreachable")
    entries = []
    for entry in raw_entries:
        if not isinstance(entry, dict):
            fail("unsupported clip entry: expected an object")
        entries.append(entry)
    return entries


def entry_id(entry: dict) -> str:
    clip_id = entry.get("id") or entry.get("clip_id")
    if not clip_id:
        fail("clip entry is missing an id")
    return str(clip_id)


def entry_labels(entry: dict) -> list[str]:
    labels = entry.get("labels", [])
    if isinstance(labels, str):
        labels = [labels]
    if not isinstance(labels, list):
        fail(f"clip '{entry_id(entry)}' has malformed labels")
    return [str(label) for label in labels]


def entry_dir(entry: dict, clips_dir: Path) -> Path:
    relative = entry.get("dir") or entry.get("folder") or entry.get("path")
    return clips_dir / str(relative) if relative else clips_dir / entry_id(entry)


def frame_files(entry: dict, clip_dir: Path) -> list[Path]:
    frames = entry.get("frames")
    if isinstance(frames, list):
        return [clip_dir / str(frame) for frame in frames]
    if not clip_dir.is_dir():
        return []
    return sorted(
        path
        for path in clip_dir.iterdir()
        if path.is_file() and path.suffix.lower() in FRAME_SUFFIXES
    )


def frame_count(entry: dict, frames: list[Path]) -> int:
    frames = entry.get("frames")
    if isinstance(frames, int):
        return frames
    if isinstance(frames, list):
        return len(frames)
    count = entry.get("frame_count")
    if isinstance(count, int):
        return count
    return len(frames)


def capture_fps(entry: dict) -> float:
    fps = entry.get("fps") or entry.get("capture_fps") or DEFAULT_CAPTURE_FPS
    try:
        fps = float(fps)
    except (TypeError, ValueError):
        fail(f"clip '{entry_id(entry)}' has a non-numeric fps")
    if fps <= 0:
        fail(f"clip '{entry_id(entry)}' has a non-positive fps")
    return fps


def clip_duration(entry: dict, count: int) -> float:
    duration = entry.get("duration")
    if duration is not None:
        try:
            duration = float(duration)
        except (TypeError, ValueError):
            fail(f"clip '{entry_id(entry)}' has a non-numeric duration")
        if duration <= 0:
            fail(f"clip '{entry_id(entry)}' has a non-positive duration")
        return duration
    return count / capture_fps(entry)


def resolve(index: object, ref: str) -> dict:
    entries = iter_entries(index)
    by_id = {entry_id(entry): entry for entry in entries}
    if ref in by_id:
        return by_id[ref]
    matches = [entry for entry in entries if ref in entry_labels(entry)]
    if not matches:
        fail(f"unknown clip reference: {ref}")
    if len(matches) > 1:
        ids = ", ".join(entry_id(entry) for entry in matches)
        fail(f"ambiguous clip label '{ref}' matches: {ids}")
    return matches[0]


def write_index(path: Path, index: object) -> None:
    temp_path = path.with_name(path.name + ".tmp")
    try:
        temp_path.write_text(json.dumps(index, indent=2) + "\n", encoding="utf-8")
        os.replace(temp_path, path)
    except OSError as exc:
        fail(f"could not update {path}: {exc}")


def attach_label(index_path: Path, index: object, entry: dict, label: str) -> None:
    labels = entry_labels(entry)
    if label not in labels:
        labels.append(label)
    entry["labels"] = labels
    write_index(index_path, index)


def sample_frames(
    entry: dict,
    clip_dir: Path,
    frames: list[Path],
    fps: float,
    out_dir: Path,
) -> list[Path]:
    if fps <= 0:
        fail("sample fps must be positive")
    if not frames:
        fail(f"clip '{entry_id(entry)}' has no frame files under {clip_dir}")
    missing = [str(path) for path in frames if not path.is_file()]
    if missing:
        fail(f"clip '{entry_id(entry)}' is missing frame files: {', '.join(missing)}")

    count = len(frames)
    duration = clip_duration(entry, count)
    wanted = min(count, max(1, int(round(duration * fps))))
    step = count / wanted
    indices = sorted({int(math.floor(position * step)) for position in range(wanted)})

    destination = out_dir / entry_id(entry)
    if destination.exists():
        shutil.rmtree(destination)
    destination.mkdir(parents=True)

    written = []
    for index in indices:
        target = destination / frames[index].name
        shutil.copy2(frames[index], target)
        written.append(target)
    return written


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Resolve, label, or sample frames from recorded clips.",
    )
    parser.add_argument("ref", help="clip id (clip003) or attached label")
    parser.add_argument(
        "--index",
        type=Path,
        default=repo_root() / "logs" / "clips" / "index.json",
        help="clip index path (default: logs/clips/index.json)",
    )
    parser.add_argument(
        "--clips-dir",
        type=Path,
        help="clip folder root (default: the index parent directory)",
    )
    parser.add_argument(
        "--sample",
        nargs="?",
        const=DEFAULT_SAMPLE_FPS,
        type=float,
        metavar="FPS",
        help=f"copy sampled frames at FPS (default: {DEFAULT_SAMPLE_FPS:g})",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=DEFAULT_OUT_DIR,
        help=f"sampled frame destination (default: {DEFAULT_OUT_DIR})",
    )
    parser.add_argument("--label", metavar="NAME", help="attach NAME to the clip")
    args = parser.parse_args(argv)
    if args.sample is not None and args.label is not None:
        parser.error("--sample and --label cannot be combined")
    return args


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    index_path = args.index
    index_path_holder["path"] = index_path
    index = load_index(index_path)
    entry = resolve(index, args.ref)
    clips_dir = args.clips_dir or index_path.parent
    clip_dir = entry_dir(entry, clips_dir)
    frames = frame_files(entry, clip_dir)
    count = frame_count(entry, frames)

    if args.label is not None:
        label = args.label.strip()
        if not label or any(character.isspace() for character in label):
            fail("labels must be non-empty and contain no whitespace")
        attach_label(index, entry, label)
        print(f"labeled {entry_id(entry)} with {label}")
        return 0

    if args.sample is not None:
        for path in sample_frames(entry, clip_dir, frames, args.sample, args.out_dir):
            print(path)
        return 0

    print(entry_id(entry))
    print(f"folder: {clip_dir}")
    print(f"frames: {count}")
    return 0


index_path_holder: dict[str, Path] = {}

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
