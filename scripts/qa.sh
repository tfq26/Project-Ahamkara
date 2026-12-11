#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
echo "qa.sh: testing ${ROOT_DIR}"
IMAGE="${AHAMKARA_CI_IMAGE:-ahamkara-ci:4.4.1}"

docker run --rm -i -v "${ROOT_DIR}:/workspace:ro" -w /tmp "${IMAGE}" bash -s <<'EOF'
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
run_godot_with_gut_check() {
  local expected_check_failure="$1"
  shift
  local gut_log godot_status check_status
  gut_log="$(mktemp)"
  if "$@" 2>&1 | tee "$gut_log"; then
    godot_status=0
  else
    godot_status=$?
  fi
  if [ "$expected_check_failure" = "true" ]; then
    if [ "$godot_status" -ne 0 ] && grep -Eq 'SCRIPT ERROR|Parse Error' "$gut_log"; then
      rm -f "$gut_log"
      return 1
    fi
    rm -f "$gut_log"
    return 0
  fi
  if /workspace/scripts/check-gut-output.sh "$gut_log"; then
    check_status=0
  else
    check_status=$?
  fi
  rm -f "$gut_log"

  [ "$check_status" -eq 0 ] || return "$check_status"
  [ "$godot_status" -eq 0 ] || return "$godot_status"
}

echo "=== Stage 2: GUT headless suite ==="
run_godot_with_gut_check false godot --headless --path /tmp/godot-qa -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit

echo "=== Stage 2: GUT parse-error regression ==="
if run_godot_with_gut_check true godot --headless --path /tmp/godot-qa --script /workspace/scripts/tests/fixtures/gut_parse_error.gd; then
  echo "ERROR: deliberate GUT parse-error fixture was not rejected."
  exit 1
fi
EOF

# Headless 300-frame boot soak
GODOT_CMD="$(command -v godot || command -v godot4 || true)"
if [ -n "$GODOT_CMD" ]; then
  echo "=== Headless 300-frame boot soak ==="
  timeout 25s "$GODOT_CMD" --headless --path godot --quit-after 300
fi
