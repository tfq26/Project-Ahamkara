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

if [ -z "${AHAMKARA_FORGEJO_TOKEN:-}" ]; then
  echo "Error: AHAMKARA_FORGEJO_TOKEN is not set." >&2
  exit 1
fi

package_name="ahamkara-dev-$platform"
api_url="https://git.2helix.org/api/v1/packages/taufeeq26?type=generic&q=$package_name"
package_url="https://git.2helix.org/api/packages/taufeeq26/generic/$package_name"
platform_dir="$HOME/ahamkara-dev/$platform"
state_file="$HOME/ahamkara-dev/state/$platform.version"
current_link="$platform_dir/CURRENT"
mkdir -p "$(dirname "$state_file")" "$platform_dir"

read_current_version() {
  curl -fsS -H "Authorization: token $AHAMKARA_FORGEJO_TOKEN" "$api_url" \
    | jq -r 'sort_by(.created_at) | last | .version // empty'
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
    printf '%s: no build available for %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$package_name"
  else
    if [ ! -f "$state_file" ] || [ "$(cat "$state_file")" != "$current_version" ]; then
      version_dir="$platform_dir/$current_version"
      archive_name="$package_name-$current_version.zip"
      mkdir -p "$version_dir"
      curl -fsS -H "Authorization: token $AHAMKARA_FORGEJO_TOKEN" \
        -o "$version_dir/$archive_name" \
        "$package_url/$current_version/$archive_name"
      unzip -q "$version_dir/$archive_name" -d "$version_dir"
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
