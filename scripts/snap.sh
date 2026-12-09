#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${AHAMKARA_CI_IMAGE:-ahamkara-ci:4.4.1}"
OUT_PATH="${1:-${ROOT_DIR}/logs/snap-latest.png}"
mkdir -p "$(dirname "${OUT_PATH}")"
OUT_DIR="$(cd "$(dirname "${OUT_PATH}")" && pwd)"
OUT_NAME="$(basename "${OUT_PATH}")"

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
  godot --rendering-driver opengl3 --path /tmp/godot-snap -s res://tools/qa_capture.gd -- --out \"/out/${OUT_NAME}\"

python3 - \"/out/${OUT_NAME}\" << 'PY'
import sys
from PIL import Image, ImageStat

img = Image.open(sys.argv[1]).convert('RGB')
w, h = img.size
stat = ImageStat.Stat(img)
mean_luma = sum(stat.mean) / 3.0
std_luma = sum(stat.stddev) / 3.0
print(f'STAGE3_PIXEL_CHECK: {w}x{h} mean_luma={mean_luma:.2f} std_luma={std_luma:.2f}')
if w < 640 or h < 360:
    raise SystemExit('ERROR: Captured screenshot too small')
if mean_luma < 5.0:
    raise SystemExit('ERROR: Captured screenshot appears pitch black')
if std_luma < 3.0:
    raise SystemExit('ERROR: Captured screenshot appears flat/blank')
PY
"
echo "=== [snap.sh] Verified screenshot: ${OUT_PATH} ==="
