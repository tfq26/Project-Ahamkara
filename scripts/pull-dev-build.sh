#!/usr/bin/env bash
set -euo pipefail

platform="${1:-win}"
interval="${2:-300}"

case "$platform" in
  win|web|mac) ;;
  *)
    echo "Usage: $0 [win|web|mac] [interval-seconds]" >&2
    exit 2
    ;;
esac

if ! [[ "$interval" =~ ^[0-9]+$ ]] || [ "$interval" -lt 1 ]; then
  echo "Interval must be a positive number of seconds." >&2
  exit 2
fi

if ! command -v butler >/dev/null 2>&1; then
  echo "Error: butler is not installed or not available on PATH." >&2
  exit 1
fi

target="taufeeq26/ahamkara:dev-$platform"
version_file=".dev-build-version/$platform"
install_dir="$HOME/ahamkara-dev/$platform"
mkdir -p "$(dirname "$version_file")"

while true; do
  status="$(butler status --json "$target")"
  current_version="$(python3 -c '
import json
import sys

data = json.load(sys.stdin)
channels = data.get("channels", [])
for channel in channels:
    head = channel.get("head") or {}
    version = head.get("userVersion") or head.get("version") or head.get("id")
    if version is not None:
        print(version)
        break
' <<< "$status")"

  if [ -z "$current_version" ]; then
    printf '%s: no build available on %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$target"
  elif [ ! -f "$version_file" ] || [ "$(cat "$version_file")" != "$current_version" ]; then
    butler fetch "$target" "$install_dir"
    printf '%s\n' "$current_version" > "$version_file"
    printf '%s: fetched version %s for %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$current_version" "$platform"
  else
    printf '%s: version %s is current for %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$current_version" "$platform"
  fi

  sleep "$interval"
done
