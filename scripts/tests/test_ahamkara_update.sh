#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

export HOME="$test_root/home"
mkdir -p "$HOME" "$test_root/bin" "$test_root/elsewhere"
export CURL_LOG="$test_root/curl.log"

cat > "$test_root/bin/curl" <<'CURL'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$CURL_LOG"
url="${@: -1}"
version="${STUB_VERSION:-abc1234}"
case "$url" in
  */api/v1/packages/taufeeq26\?type=generic\&q=ahamkara-dev-mac)
    printf '[{"version":"older","created_at":"2026-12-10T09:00:00Z"},{"version":"%s","created_at":"2026-12-11T09:00:00Z"}]\n' "$version"
    ;;
  */api/packages/taufeeq26/generic/ahamkara-dev-mac/*/ahamkara-dev-mac-*.zip)
    output=""
    while [ "$#" -gt 0 ]; do
      if [ "$1" = "-o" ]; then
        output="$2"
        shift 2
      else
        shift
      fi
    done
    mkdir -p "$(dirname "$output")"
    fixture="${output}.fixture"
    mkdir -p "$fixture/inner/Ahamkara.app/Contents"
    printf 'mac build\n' > "$fixture/inner/Ahamkara.app/Contents/Info.plist"
    python3 - "$fixture/inner" "$fixture/Ahamkara-mac.zip" "$output" <<'PY'
import sys
import zipfile
from pathlib import Path

inner, inner_zip, outer_zip = map(Path, sys.argv[1:4])
with zipfile.ZipFile(inner_zip, "w") as archive:
    for path in inner.rglob("*"):
        if path.is_file():
            archive.write(path, path.relative_to(inner))
with zipfile.ZipFile(outer_zip, "w") as archive:
    archive.write(inner_zip, inner_zip.name)
PY
    rm -rf "$fixture"
    ;;
  *)
    echo "Unexpected curl URL: $url" >&2
    exit 2
    ;;
esac
CURL
chmod +x "$test_root/bin/curl"
export PATH="$test_root/bin:$PATH"

cd "$test_root/elsewhere"

if AHAMKARA_FORGEJO_TOKEN= bash "$repo_root/scripts/ahamkara-update.sh" --once >"$test_root/missing-token.out" 2>&1; then
  echo "Expected missing Forgejo token to fail." >&2
  exit 1
fi
grep -Fq "$HOME/.config/ahamkara/token" "$test_root/missing-token.out"

export AHAMKARA_FORGEJO_TOKEN="test-token"
bash "$repo_root/scripts/ahamkara-update.sh" --once >"$test_root/fresh.out"

version_dir="$HOME/ahamkara-dev/mac/abc1234"
test -f "$version_dir/Ahamkara.app/Contents/Info.plist"
test ! -e "$version_dir/Ahamkara-mac.zip"
test "$(readlink "$HOME/ahamkara-dev/mac/CURRENT")" = "$version_dir"
test "$(wc -l < "$CURL_LOG")" -eq 2
grep -Fq 'api/v1/packages/taufeeq26?type=generic&q=ahamkara-dev-mac' "$CURL_LOG"
grep -Fq 'api/packages/taufeeq26/generic/ahamkara-dev-mac/abc1234/ahamkara-dev-mac-abc1234.zip' "$CURL_LOG"
grep -Fq "Build abc1234 ready: $HOME/ahamkara-dev/mac/CURRENT/Ahamkara.app" "$test_root/fresh.out"
grep -Fq 'open' "$test_root/fresh.out"

bash "$repo_root/scripts/ahamkara-update.sh" --once >"$test_root/again.out"
test "$(wc -l < "$CURL_LOG")" -eq 3
test "$(readlink "$HOME/ahamkara-dev/mac/CURRENT")" = "$version_dir"

export HOME="$test_root/home-prune"
mkdir -p "$HOME"
prune_root="$HOME/ahamkara-dev/mac"
mkdir -p "$prune_root/v-old" "$prune_root/v-mid" "$prune_root/v-new"
touch -t 202601010000 "$prune_root/v-old"
touch -t 202601020000 "$prune_root/v-mid"
touch -t 202601030000 "$prune_root/v-new"
export STUB_VERSION="v-new"

bash "$repo_root/scripts/ahamkara-update.sh" mac --once >"$test_root/prune.out"
test "$(readlink "$prune_root/CURRENT")" = "$prune_root/v-new"
test ! -e "$prune_root/v-old"
test -d "$prune_root/v-mid"
test -d "$prune_root/v-new"
test "$(find "$prune_root" -mindepth 1 -maxdepth 1 -type d | wc -l)" -eq 2

printf 'ahamkara-update tests passed\n'
