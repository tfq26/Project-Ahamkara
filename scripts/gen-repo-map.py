#!/usr/bin/env python3
import re
from pathlib import Path

root = Path(__file__).resolve().parent.parent / "godot"
out_lines = ["# Auto-generated GDScript API map (run ./scripts/gen-repo-map.py)", ""]
pat = re.compile(r"^(class_name\s+\S+|extends\s+\S+|signal\s+\w+.*|@export[^\n]*|func\s+[A-Za-z0-9_]+\([^)]*\))")

for gd in sorted(root.rglob("*.gd")):
    rel = gd.relative_to(root.parent)
    s = str(rel)
    if "/addons/" in s or "/tests/" in s:
        continue
    syms = []
    for line in gd.read_text(errors="ignore").splitlines():
        m = pat.match(line.strip())
        if m:
            syms.append(m.group(1))
    if syms:
        out_lines.append(f"## {rel}")
        out_lines.extend(f"  {sym}" for sym in syms)

(root.parent / "docs" / "REPO_MAP.txt").write_text("\n".join(out_lines) + "\n")
print(f"Wrote docs/REPO_MAP.txt ({len(out_lines)} lines)")
