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
case "$url" in
  */api/v1/packages/taufeeq26?type=generic\&q=ahamkara-dev-win)
    printf '[{"version":"older","created_at":"2026-12-10T09:00:00Z"},{"version":"abc1234","created_at":"2026-12-11T09:00:00Z"}]\n'
    ;;
  */api/packages/taufeeq26/generic/ahamkara-dev-win/abc1234/ahamkara-dev-win-abc1234.zip)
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
    mkdir -p "$fixture"
    printf 'windows build\n' > "$fixture/Ahamkara.exe"
    (cd "$fixture" && zip -qr "$output" .)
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
export AHAMKARA_FORGEJO_TOKEN="test-token"

cd "$test_root/elsewhere"
bash "$repo_root/scripts/pull-dev-build.sh" win 1 --once

version_dir="$HOME/ahamkara-dev/win/abc1234"
test -f "$version_dir/ahamkara-dev-win-abc1234.zip"
test -f "$version_dir/Ahamkara.exe"
test "$(readlink "$HOME/ahamkara-dev/win/CURRENT")" = "$version_dir"
test "$(cat "$HOME/ahamkara-dev/state/win.version")" = "abc1234"
test "$(wc -l < "$CURL_LOG")" -eq 2
grep -Fq 'api/v1/packages/taufeeq26?type=generic&q=ahamkara-dev-win' "$CURL_LOG"
grep -Fq 'api/packages/taufeeq26/generic/ahamkara-dev-win/abc1234/ahamkara-dev-win-abc1234.zip' "$CURL_LOG"

bash "$repo_root/scripts/pull-dev-build.sh" win 1 --once
test "$(wc -l < "$CURL_LOG")" -eq 3

if AHAMKARA_FORGEJO_TOKEN= bash "$repo_root/scripts/pull-dev-build.sh" win 1 --once >"$test_root/missing-token.out" 2>&1; then
  echo "Expected missing Forgejo token to fail." >&2
  exit 1
fi
grep -Fq "AHAMKARA_FORGEJO_TOKEN is not set" "$test_root/missing-token.out"

printf 'pull-dev-build tests passed\n'
