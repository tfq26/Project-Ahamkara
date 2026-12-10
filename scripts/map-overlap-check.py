#!/usr/bin/env python3
"""Report CSGBox3D pairs whose top faces overlap in XZ at near-equal height.

Reads caligo_surface.tscn and its instanced zone scenes, computing the world-
space AABB top face for every CSGBox3D. Outputs overlap pairs, a summary, and
an SVG overlay marking each overlapping region and every Tg_ target."""

from __future__ import annotations

import json
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = ROOT / "godot"
MAP = GODOT / "scenes/maps/caligo_surface.tscn"
ZONES = GODOT / "scenes/maps/zones"
LOG_MAPS = ROOT / "logs/maps"
LOG_MAPS.mkdir(parents=True, exist_ok=True)

OVERLAPS_PATH = LOG_MAPS / "overlaps.json"
SVG_PATH = LOG_MAPS / "caligo_overlay.svg"
TOP_PNG = LOG_MAPS / "caligo_top.png"
TOP_JSON = LOG_MAPS / "caligo_top.json"

HEIGHT_EPSILON = 0.01
OVERLAP_MIN = 0.1
SCALE = 4.0

TF_RE = re.compile(r"transform = Transform3D\(([^)]*)\)")
SZ_RE = re.compile(r"size = Vector3\(([^)]*)\)")


def nums(text: str) -> list[float]:
    return [float(v) for v in text.split(",")]


def blocks(text: str):
    """Yield (name, transform_12_list, size_3_list, is_csg_box) per [node]."""
    for chunk in text.split("\n[node ")[1:]:
        head, _, body = chunk.partition("\n")
        name_m = re.match(r'name="([^"]+)"', head)
        tf_m = TF_RE.search(body)
        sz_m = SZ_RE.search(body)
        is_box = "CSGBox3D" in head
        yield (
            name_m.group(1) if name_m else "?",
            nums(tf_m.group(1)) if tf_m else None,
            nums(sz_m.group(1)) if sz_m else None,
            is_box,
        )


def box_corners_xz(
    origin_x: float, origin_z: float,
    basis_xx: float, basis_xz: float, basis_zx: float, basis_zz: float,
    half_x: float, half_z: float,
) -> tuple[float, float, float, float]:
    """World-space min/max XZ of an oriented box top face."""
    x_vals: list[float] = []
    z_vals: list[float] = []
    for sx in (-half_x, half_x):
        for sz in (-half_z, half_z):
            x_vals.append(origin_x + basis_xx * sx + basis_xz * sz)
            z_vals.append(origin_z + basis_zx * sx + basis_zz * sz)
    return min(x_vals), min(z_vals), max(x_vals), max(z_vals)


def top_face_height(origin_y: float, size_y: float) -> float:
    return origin_y + size_y / 2.0


def overlap_area(
    ax0: float, az0: float, ax1: float, az1: float,
    bx0: float, bz0: float, bx1: float, bz1: float,
) -> float:
    ox = max(0.0, min(ax1, bx1) - max(ax0, bx0))
    oz = max(0.0, min(az1, bz1) - max(az0, bz0))
    if ox <= OVERLAP_MIN or oz <= OVERLAP_MIN:
        return 0.0
    return ox * oz


def collect_boxes(map_text: str) -> tuple[list[dict], list[dict]]:
    zone_file_for = {
        "Concourse": "caligo_concourse.tscn",
        "ResearchWing": "caligo_research_wing.tscn",
        "TransformerRoute": "caligo_transformer_route.tscn",
        "CrossLinkWest": "caligo_cross_link.tscn",
        "CrossLinkEast": "caligo_cross_link.tscn",
        "HomeBaseA": "caligo_home_base.tscn",
        "HomeBaseB": "caligo_home_base.tscn",
        "CentralObjective": "caligo_central_objective.tscn",
        "OutpostA": "caligo_outpost.tscn",
        "OutpostB": "caligo_outpost.tscn",
        "CaligoPit": "caligo_pit.tscn",
        "ProngWest": "caligo_prong.tscn",
        "ProngEast": "caligo_prong.tscn",
        "ProngNorth": "caligo_prong.tscn",
        "ProngSouth": "caligo_prong.tscn",
    }

    instances: list[tuple[str, tuple]] = []
    targets: list[dict] = []

    for name, tf, _sz, _is_box in blocks(map_text):
        if name in zone_file_for and tf is not None:
            instances.append((name, tuple(tf)))
        elif name.startswith("Tg_") and tf is not None:
            targets.append({"name": name, "x": tf[9], "z": tf[11]})

    boxes: list[dict] = []
    for inst_name, inst_tf in instances:
        zf = zone_file_for[inst_name]
        zone_text = (ZONES / zf).read_text(encoding="utf-8")
        for bname, btf, bsz, is_box in blocks(zone_text):
            if not is_box or btf is None or bsz is None:
                continue
            lx, ly, lz = btf[9], btf[10], btf[11]
            # world_origin = inst_tf * local_origin
            wx = (inst_tf[0] * lx + inst_tf[1] * ly + inst_tf[2] * lz + inst_tf[9])
            wy = (inst_tf[3] * lx + inst_tf[4] * ly + inst_tf[5] * lz + inst_tf[10])
            wz = (inst_tf[6] * lx + inst_tf[7] * ly + inst_tf[8] * lz + inst_tf[11])
            # Compose basis: world = inst * local (only need XZ components)
            m00 = inst_tf[0] * btf[0] + inst_tf[1] * btf[3] + inst_tf[2] * btf[6]
            m02 = inst_tf[0] * btf[2] + inst_tf[1] * btf[5] + inst_tf[2] * btf[8]
            m20 = inst_tf[6] * btf[0] + inst_tf[7] * btf[3] + inst_tf[8] * btf[6]
            m22 = inst_tf[6] * btf[2] + inst_tf[7] * btf[5] + inst_tf[8] * btf[8]
            hx, hz = bsz[0] / 2.0, bsz[2] / 2.0
            x0, z0, x1, z1 = box_corners_xz(wx, wz, m00, m02, m20, m22, hx, hz)
            boxes.append({
                "name": f"{inst_name}/{bname}",
                "x0": x0, "z0": z0, "x1": x1, "z1": z1,
                "top_height": round(top_face_height(wy, bsz[1]), 4),
            })

    return boxes, targets


def find_overlaps(boxes: list[dict]) -> list[dict]:
    pairs: list[dict] = []
    for i in range(len(boxes)):
        a = boxes[i]
        for j in range(i + 1, len(boxes)):
            b = boxes[j]
            if abs(a["top_height"] - b["top_height"]) > HEIGHT_EPSILON:
                continue
            area = overlap_area(
                a["x0"], a["z0"], a["x1"], a["z1"],
                b["x0"], b["z0"], b["x1"], b["z1"],
            )
            if area > 0.0:
                pairs.append({
                    "a": a["name"],
                    "b": b["name"],
                    "height": round(a["top_height"], 4),
                    "overlap_area": round(area, 4),
                })
    return pairs


def bounds_from_json(json_path: Path):
    """Return (x0, z0, x1, z1) from caligo_top.json, or None."""
    if not json_path.exists():
        return None
    try:
        data = json.loads(json_path.read_text(encoding="utf-8"))
        wm = data.get("world_min", [])
        wmx = data.get("world_max", [])
        if len(wm) == 2 and len(wmx) == 2:
            return float(wm[0]), float(wm[1]), float(wmx[0]), float(wmx[1])
    except (json.JSONDecodeError, KeyError, ValueError):
        pass
    return None


def fallback_bounds(boxes: list[dict], targets: list[dict]):
    xs: list[float] = []
    zs: list[float] = []
    for b in boxes:
        xs.extend([b["x0"], b["x1"]])
        zs.extend([b["z0"], b["z1"]])
    for t in targets:
        xs.append(t["x"])
        zs.append(t["z"])
    margin = 10.0
    x0, x1 = min(xs) - margin, max(xs) + margin
    z0, z1 = min(zs) - margin, max(zs) + margin
    span = max(x1 - x0, z1 - z0)
    cx = (x0 + x1) / 2.0
    cz = (z0 + z1) / 2.0
    return cx - span / 2.0, cz - span / 2.0, cx + span / 2.0, cz + span / 2.0


def build_svg(boxes: list[dict], pairs: list[dict], targets: list[dict]) -> str:
    b = bounds_from_json(TOP_JSON)
    if b is None:
        b = fallback_bounds(boxes, targets)
    b_x0, b_z0, b_x1, b_z1 = b

    img_w = (b_x1 - b_x0) * SCALE
    img_h = (b_z1 - b_z0) * SCALE

    def sx(wx: float) -> float:
        return (wx - b_x0) * SCALE

    def sz_(wz: float) -> float:
        return (wz - b_z0) * SCALE

    box_by_name: dict[str, dict] = {b["name"]: b for b in boxes}

    svg_w, svg_h = img_w, img_h + 60
    parts: list[str] = []
    parts.append(
        f'<svg xmlns="http://www.w3.org/2000/svg" '
        f'width="{svg_w:.0f}" height="{svg_h:.0f}" font-family="sans-serif">'
    )
    parts.append('<rect width="100%" height="100%" fill="#1b1f24"/>')
    parts.append(
        f'<text x="12" y="22" fill="#e8e8e8" font-size="16">'
        f'Caligo z-fighting overlay — {len(pairs)} overlap pairs</text>'
    )
    parts.append('<g transform="translate(0,40)">')

    # Background render
    if TOP_PNG.exists():
        parts.append(
            f'<image href="caligo_top.png" x="0" y="0" '
            f'width="{img_w:.0f}" height="{img_h:.0f}" opacity="0.4"/>'
        )

    # Overlap regions
    for p in pairs:
        ba = box_by_name.get(p["a"])
        bb = box_by_name.get(p["b"])
        if ba is None or bb is None:
            continue
        ix0 = max(ba["x0"], bb["x0"])
        iz0 = max(ba["z0"], bb["z0"])
        ix1 = min(ba["x1"], bb["x1"])
        iz1 = min(ba["z1"], bb["z1"])
        ox, oz = ix1 - ix0, iz1 - iz0
        cx = (ix0 + ix1) / 2.0
        cz = (iz0 + iz1) / 2.0
        label_a = p["a"].rpartition("/")[2]
        label_b = p["b"].rpartition("/")[2]
        pair_label = f"{label_a}↔{label_b}"
        parts.append(
            f'<rect x="{sx(ix0):.1f}" y="{sz_(iz0):.1f}" '
            f'width="{ox * SCALE:.1f}" height="{oz * SCALE:.1f}" '
            f'fill="none" stroke="#ff4040" stroke-width="1.5">'
            f'<title>{p["a"]} ↔ {p["b"]}</title></rect>'
        )
        parts.append(
            f'<text x="{sx(cx):.1f}" y="{sz_(cz):.1f}" '
            f'fill="#ff4040" font-size="7" text-anchor="middle" '
            f'dominant-baseline="middle">{pair_label}</text>'
        )

    # Target markers
    for t in targets:
        tx, tz = t["x"], t["z"]
        label = t["name"].replace("Tg_", "")
        parts.append(
            f'<circle cx="{sx(tx):.1f}" cy="{sz_(tz):.1f}" r="5" '
            f'fill="#ffa000" stroke="#fff" stroke-width="0.6">'
            f'<title>{t["name"]} ({tx:.1f},{tz:.1f})</title></circle>'
        )
        parts.append(
            f'<text x="{sx(tx) + 7:.1f}" y="{sz_(tz) + 4:.1f}" '
            f'fill="#f0f0f0" font-size="9">{label}</text>'
        )

    parts.append("</g></svg>")
    return "\n".join(parts)


def run_with_fixture(fixture_text: str) -> list[dict]:
    """Run overlap detection on a fixture scene string (for tests)."""
    boxes: list[dict] = []
    for name, tf, sz, is_box in blocks(fixture_text):
        if is_box and tf is not None and sz is not None:
            x0, z0, x1, z1 = box_corners_xz(
                tf[9], tf[11], tf[0], tf[2], tf[6], tf[8],
                sz[0] / 2.0, sz[2] / 2.0,
            )
            top_h = top_face_height(tf[10], sz[1])
            boxes.append({
                "name": name,
                "x0": x0, "z0": z0, "x1": x1, "z1": z1,
                "top_height": round(top_h, 4),
            })
    return find_overlaps(boxes)


def main() -> None:
    map_text = MAP.read_text(encoding="utf-8")
    boxes, targets = collect_boxes(map_text)
    pairs = find_overlaps(boxes)
    pairs.sort(key=lambda p: p["overlap_area"], reverse=True)

    OVERLAPS_PATH.write_text(json.dumps(pairs, indent=2), encoding="utf-8")

    svg = build_svg(boxes, pairs, targets)
    SVG_PATH.write_text(svg, encoding="utf-8")

    print(f"overlap pairs: {len(pairs)}")
    if pairs:
        print("worst five by overlap area:")
        for p in pairs[:5]:
            print(f"  {p['a']} ↔ {p['b']}: height={p['height']:.3f} area={p['overlap_area']:.2f} m\u00b2")
    else:
        print("  (none found)")
    print(f"wrote {OVERLAPS_PATH}")
    print(f"wrote {SVG_PATH}")


if __name__ == "__main__":
    main()