#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
echo "qa.sh: testing ${ROOT_DIR}"
IMAGE="${AHAMKARA_CI_IMAGE:-ahamkara-ci:4.4.1}"

docker run --rm -i -v "${ROOT_DIR}:/workspace:ro" "${IMAGE}" bash -s <<'EOF'
set -euo pipefail
cp -r /workspace/godot /tmp/godot-qa
mkdir -p /tmp/godot-qa/addons
if [ ! -f /tmp/godot-qa/addons/gut/gut_cmdln.gd ] && [ -d /opt/gut/addons/gut ]; then
  cp -r /opt/gut/addons/gut /tmp/godot-qa/addons/gut
fi

TARGETS=""
for d in /tmp/godot-qa/core /tmp/godot-qa/gameplay /tmp/godot-qa/ui /tmp/godot-qa/tests; do
  [ -d "$d" ] && TARGETS="$TARGETS $d"
done

echo "=== Stage 1: gdlint ==="
gdlint $TARGETS
echo "=== Stage 1: gdformat --check ==="
gdformat --check $TARGETS
echo "=== Stage 1: Call Down / Signal Up guard ==="
if grep -rn "get_parent().get_parent()" /tmp/godot-qa/gameplay /tmp/godot-qa/ui /tmp/godot-qa/core 2>/dev/null; then
  echo "ERROR: Forbidden get_parent().get_parent() chain detected."
  exit 1
fi
echo "=== Stage 1: Anti-Bandaid guard ==="
if grep -rnE "gdlint:\s*disable|HACK:|WORKAROUND:|BANDAID|assert_true\(true\)" /tmp/godot-qa/gameplay /tmp/godot-qa/ui /tmp/godot-qa/core /tmp/godot-qa/tests 2>/dev/null; then
  echo "ERROR: Bandaid suppression, workaround comment, or dummy assert_true(true) detected."
  exit 1
fi
echo "=== Stage 1: godot --import ==="
godot --headless --path /tmp/godot-qa --import --quit 2>&1 | grep -Ev '^[[:space:]]*[a-z_]+: step [0-9]+:' || true
echo "=== Stage 2: GUT headless suite ==="
godot --headless --path /tmp/godot-qa -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
EOF

# Headless 300-frame boot soak
GODOT_CMD="$(command -v godot || command -v godot4 || true)"
if [ -n "$GODOT_CMD" ]; then
  echo "=== Headless 300-frame boot soak ==="
  timeout 25s "$GODOT_CMD" --headless --path godot --quit-after 300
fi
