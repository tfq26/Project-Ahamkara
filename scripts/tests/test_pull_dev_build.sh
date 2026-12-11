#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

export HOME="$test_root/home"
mkdir -p "$HOME" "$test_root/bin" "$test_root/elsewhere"
export BUTLER_LOG="$test_root/butler.log"

cat > "$test_root/bin/butler" <<'BUTLER'
#!/usr/bin/env bash
set -euo pipefail
case "$1" in
  status)
    cat <<'STATUS'
CHANNEL | VERSION | UPLOADED
dev-win | abc1234 | today
dev-web | unrelated | yesterday
STATUS
    ;;
  fetch)
    printf 'fetch %s %s\n' "$2" "$3" >> "$BUTLER_LOG"
    mkdir -p "$3"
    ;;
  *)
    exit 2
    ;;
esac
BUTLER
chmod +x "$test_root/bin/butler"
export PATH="$test_root/bin:$PATH"

cd "$test_root/elsewhere"
bash "$repo_root/scripts/pull-dev-build.sh" win 1 --once

version_dir="$HOME/ahamkara-dev/win/abc1234"
test -d "$version_dir"
test "$(readlink "$HOME/ahamkara-dev/win/CURRENT")" = "$version_dir"
test "$(cat "$HOME/ahamkara-dev/state/win.version")" = "abc1234"
test "$(wc -l < "$BUTLER_LOG")" -eq 1
grep -Fqx "fetch taufeeq26/ahamkara:dev-win $version_dir" "$BUTLER_LOG"

bash "$repo_root/scripts/pull-dev-build.sh" win 1 --once
test "$(wc -l < "$BUTLER_LOG")" -eq 1

printf 'pull-dev-build tests passed\n'
