#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${AHAMKARA_CI_IMAGE:-ahamkara-ci:4.4.1}"
OUT_DIR="${1:-${ROOT_DIR}/logs/snap-latest}"
mkdir -p "${OUT_DIR}"
OUT_DIR="$(cd "${OUT_DIR}" && pwd)"

docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e LIBGL_ALWAYS_SOFTWARE=1 \
  -v "${ROOT_DIR}:/workspace:ro" \
  -v "${OUT_DIR}:/out" \
  "${IMAGE}" bash -c "
set -euo pipefail
cp -r /workspace/godot /tmp/godot-snap
mkdir -p /tmp/godot-snap/addons
if [ ! -f /tmp/godot-snap/addons/gut/gut_cmdln.gd ] && [ -d /opt/gut/addons/gut ]; then
  cp -r /opt/gut/addons/gut /tmp/godot-snap/addons/gut
fi
godot --headless --path /tmp/godot-snap --import --quit >/dev/null
xvfb-run -a -s '-screen 0 1280x720x24' \
  godot --rendering-driver opengl3 --path /tmp/godot-snap -s res://tools/qa_capture.gd -- --out-dir /out

python3 - /out << 'PY'
import sys
from pathlib import Path
from PIL import Image, ImageStat

out_dir = Path(sys.argv[1])
pngs = sorted(out_dir.glob('*.png'))
assert len(pngs) >= 3, f'Expected 3 screenshots in {out_dir}, found {len(pngs)}'
for p in pngs:
    img = Image.open(p).convert('RGB')
    w, h = img.size
    stat = ImageStat.Stat(img)
    mean_luma = sum(stat.mean) / 3.0
    std_luma = sum(stat.stddev) / 3.0
    print(f'STAGE3_PIXEL_CHECK {p.name}: {w}x{h} mean={mean_luma:.2f} std={std_luma:.2f}')
    if w < 640 or h < 360 or mean_luma < 5.0 or std_luma < 3.0:
        raise SystemExit(f'ERROR: {p.name} failed pixel sanity check')
PY
"
echo "=== [snap.sh] Verified 3-shot Visual QA in: ${OUT_DIR} ==="
