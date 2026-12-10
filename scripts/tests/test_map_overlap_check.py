#!/usr/bin/env python3
"""Tests for map-overlap-check.py overlap and SVG logic."""

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import map_overlap_check as m


def test_two_boxes_same_height_overlap():
    """A two-box fixture at the same height with overlap is reported."""
    fixture = """
[node name="BoxA" type="CSGBox3D"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0)
size = Vector3(4, 1, 4)
[node name="BoxB" type="CSGBox3D"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2, 0, 2)
size = Vector3(4, 1, 4)
"""
    pairs = m.run_with_fixture(fixture)
    assert len(pairs) == 1, f"Expected 1 overlap pair, got {len(pairs)}"
    p = pairs[0]
    assert "BoxA" in (p["a"], p["b"])
    assert "BoxB" in (p["a"], p["b"])
    assert p["height"] == 0.5
    assert p["overlap_area"] == 4.0


def test_same_pair_different_height_not_reported():
    """The same pair at different heights is not reported."""
    fixture = """
[node name="BoxA" type="CSGBox3D"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0)
size = Vector3(4, 1, 4)
[node name="BoxB" type="CSGBox3D"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2, 1, 2)
size = Vector3(4, 1, 4)
"""
    pairs = m.run_with_fixture(fixure)
    assert len(pairs) == 0, f"Expected 0 overlap pairs, got {len(pairs)}"


def test_overlay_has_one_marker_per_tg_target():
    """The overlay contains one marker per `Tg_` target."""
    boxes: list[dict] = []
    targets = [
        {"name": "Tg_A", "x": 0, "z": 0},
        {"name": "Tg_B", "x": 10, "z": 10},
        {"name": "Tg_C", "x": -10, "z": -5},
    ]
    svg = m.build_svg(boxes, [], targets)
    # Count circle elements with Tg_ in the title
    count = 0
    for ine in svg.split("\n"):
        if "circle" in ine and "Tg_" in ine:
            count += 1
    assert count == 3, f"Expected 3 target circles, got {count}"


if __name__ == "__main__":
    import traceback
    tests = [
        test_two_boxes_same_height_overlap,
        test_same_pair_different_height_not_reported,
        test_overlay_has_one_marker_per_tg_target,
    ]
    failures = 0
    for test in tests:
        try:
            test()
            print(f"PASS {test.__name__}")
        except AssertionError as e:
            print(f"FAIL {test.__name__}: {e}")
            traceback.print_exc()
            failures += 1
    print(f"\n{len(tests) - failures}/{len(tests)} passed")
    sys.exit(1 if failures else 0)