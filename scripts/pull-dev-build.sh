#!/usr/bin/env bash
set -euo pipefail

platform="win"
interval="300"
once=false
positionals=0

for argument in "$@"; do
  if [ "$argument" = "--once" ]; then
    once=true
    continue
  fi

  positionals=$((positionals + 1))
  case "$positionals" in
    1) platform="$argument" ;;
    2) interval="$argument" ;;
    *)
      echo "Usage: $0 [win|web|mac] [interval-seconds] [--once]" >&2
      exit 2
      ;;
  esac
done

case "$platform" in
  win|web|mac) ;;
  *)
    echo "Usage: $0 [win|web|mac] [interval-seconds] [--once]" >&2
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
platform_dir="$HOME/ahamkara-dev/$platform"
state_file="$HOME/ahamkara-dev/state/$platform.version"
current_link="$platform_dir/CURRENT"
mkdir -p "$(dirname "$state_file")" "$platform_dir"

read_current_version() {
  butler status "$target" | awk -F'|' -v wanted_channel="dev-$platform" '
    function trim(value) {
      sub(/^[[:space:]]+/, "", value)
      sub(/[[:space:]]+$/, "", value)
      return value
    }
    {
      if (!header_found) {
        for (column = 1; column <= NF; column++) {
          heading = toupper(trim($column))
          if (heading == "CHANNEL") channel_column = column
          if (heading == "VERSION") version_column = column
        }
        if (channel_column && version_column) header_found = 1
        next
      }
      if (trim($channel_column) == wanted_channel) {
        print trim($version_column)
        exit
      }
    }
  '
}

app_path_for_current() {
  case "$platform" in
    win) printf '%s/Ahamkara.exe' "$current_link" ;;
    web) printf '%s/index.html' "$current_link" ;;
    mac) printf '%s/Ahamkara.app' "$current_link" ;;
  esac
}

prune_old_versions() {
  local kept=0
  ls -td "$platform_dir"/* 2>/dev/null | while IFS= read -r version_dir; do
    if [ -L "$version_dir" ]; then
      continue
    fi
    [ -d "$version_dir" ] || continue
    kept=$((kept + 1))
    if [ "$kept" -gt 3 ]; then
      rm -rf "$version_dir"
    fi
  done
}

while true; do
  current_version="$(read_current_version)"

  if [ -z "$current_version" ]; then
    printf '%s: no build available on %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$target"
  else
    if [ ! -f "$state_file" ] || [ "$(cat "$state_file")" != "$current_version" ]; then
      version_dir="$platform_dir/$current_version"
      mkdir -p "$version_dir"
      butler fetch "$target" "$version_dir"
      if [ "$platform" = "mac" ]; then
        unzip -q "$version_dir/Ahamkara-mac.zip" -d "$version_dir"
        rm "$version_dir/Ahamkara-mac.zip"
      fi
      ln -sfn "$version_dir" "$current_link"
      printf '%s\n' "$current_version" > "$state_file"
      prune_old_versions
    fi
    printf 'Build %s ready: open %s\n' "$current_version" "$(app_path_for_current)"
  fi

  if [ "$once" = true ]; then
    break
  fi
  sleep "$interval"
done
