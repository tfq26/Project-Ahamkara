#!/usr/bin/env python3
"""Render a top-down SVG of Caligo from its scene files for layout review."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "godot"
MAP = ROOT / "scenes/maps/caligo_surface.tscn"
ZONES = ROOT / "scenes/maps/zones"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT.parent / "docs/caligo-overview.svg"
SCALE = 4.0
X0, Z0, X1, Z1 = -185.0, -65.0, 185.0, 65.0
TF = re.compile(r"transform = Transform3D\(([^)]*)\)")
SZ = re.compile(r"size = Vector3\(([^)]*)\)")
NAME = re.compile(r'\[node name="([^"]+)"[^\]]*?(?:parent="([^"]*)")?[^\]]*\]')
ZONE_FILE = re.compile(r'ExtResource\("[^"]+"\)')


def nums(text: str) -> list[float]:
    return [float(v) for v in text.split(",")]


def blocks(text: str):
    for chunk in text.split("\n[node ")[1:]:
        head, _, body = chunk.partition("\n")
        name_m = re.match(r'name="([^"]+)"', head)
        tf_m = TF.search(body)
        sz_m = SZ.search(body)
        yield (
            name_m.group(1) if name_m else "?",
            nums(tf_m.group(1)) if tf_m else None,
            nums(sz_m.group(1)) if sz_m else None,
            "CSGBox3D" in head,
        )


def origin_and_rot(tf: list[float] | None) -> tuple[float, float, float, float]:
    if tf is None:
        return 0.0, 0.0, 1.0, 0.0
    # tf[0..8] basis, tf[9..11] origin. Only Y-axis rotations (0 or 180) are used here.
    return tf[9], tf[11], tf[0], tf[8]


def world_xz(inst: tuple[float, float, float, float], lx: float, lz: float) -> tuple[float, float]:
    ox, oz, bx, bz = inst
    sx = bx if bx != 0 else 1.0
    sz = bz if bz != 0 else 1.0
    return ox + sx * lx, oz + sz * lz


def sx(x: float) -> float:
    return (x - X0) * SCALE


def sz_(z: float) -> float:
    return (z - Z0) * SCALE


def main() -> None:
    map_text = MAP.read_text(encoding="utf-8")
    instances: list[tuple[str, tuple[float, float, float, float]]] = []
    targets: list[tuple[str, float, float]] = []
    spawns: list[tuple[str, float, float]] = []
    boxes: list[tuple[str, float, float, float, float, float]] = []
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
    }
    for name, tf, _sz, _is_box in blocks(map_text):
        if name in zone_file_for:
            inst = origin_and_rot(tf)
            instances.append((name, inst))
        elif name.startswith("Tg_") and tf is not None:
            targets.append((name, tf[9], tf[11]))
        elif name == "Player" and tf is not None:
            spawns.append(("Player spawn", tf[9], tf[11]))

    for name, inst in instances:
        zone_text = (ZONES / zone_file_for[name]).read_text(encoding="utf-8")
        for bname, tf, sz, is_box in blocks(zone_text):
            if is_box and tf is not None and sz is not None:
                cx, cz = world_xz(inst, tf[9], tf[11])
                top = tf[10] + sz[1] / 2
                boxes.append((f"{name}/{bname}", cx, cz, sz[0] / 2, sz[2] / 2, top))
            elif bname == "SpawnMarker" and tf is not None:
                wx, wz = world_xz(inst, tf[9], tf[11])
                spawns.append((f"{name} spawn", wx, wz))

    def inside(px: float, pz: float) -> str | None:
        for bname, cx, cz, hx, hz, top in boxes:
            if top > 0.5 and abs(px - cx) <= hx and abs(pz - cz) <= hz:
                return bname
        return None

    parts = []
    w, h = (X1 - X0) * SCALE, (Z1 - Z0) * SCALE
    parts.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w:.0f}" height="{h + 70:.0f}" font-family="sans-serif">')
    parts.append(f'<rect width="100%" height="100%" fill="#1b1f24"/>')
    parts.append(f'<text x="12" y="22" fill="#e8e8e8" font-size="16">Caligo top-down (generated from scenes; X right, Z down; 1 unit = {SCALE/SCALE:.0f} m)</text>')
    parts.append(f'<g transform="translate(0,40)">')
    for bname, cx, cz, hx, hz, top in boxes:
        color = "#5a6470" if top <= 0.5 else ("#8b7d62" if top <= 2.2 else "#3e3a33")
        parts.append(
            f'<rect x="{sx(cx - hx):.1f}" y="{sz_(cz - hz):.1f}" width="{2*hx*SCALE:.1f}" height="{2*hz*SCALE:.1f}" fill="{color}" stroke="#222" stroke-width="0.5"><title>{bname} top={top:.1f}</title></rect>'
        )
    for name, px, pz in targets:
        hit = inside(px, pz)
        fill = "#ff4040" if hit is None else "#ffa000"
        label = name.replace("Tg_", "")
        parts.append(f'<circle cx="{sx(px):.1f}" cy="{sz_(pz):.1f}" r="5" fill="{fill}" stroke="#fff" stroke-width="0.6"><title>{name} ({px:.1f},{pz:.1f}){" INSIDE " + hit if hit else ""}</title></circle>')
        parts.append(f'<text x="{sx(px) + 7:.1f}" y="{sz_(pz) + 4:.1f}" fill="#f0f0f0" font-size="9">{label}</text>')
    for name, px, pz in spawns:
        parts.append(f'<rect x="{sx(px) - 4:.1f}" y="{sz_(pz) - 4:.1f}" width="8" height="8" fill="#4da3ff"><title>{name}</title></rect>')
    parts.append("</g></svg>")
    OUT.write_text("\n".join(parts), encoding="utf-8")
    bad = [t for t in targets if inside(t[1], t[2])]
    print(f"wrote {OUT} | boxes={len(boxes)} targets={len(targets)} targets_inside_geometry={len(bad)}")
    for name, px, pz in bad:
        print(f"  {name} at ({px:.1f}, {pz:.1f}) inside {inside(px, pz)}")


if __name__ == "__main__":
    main()
