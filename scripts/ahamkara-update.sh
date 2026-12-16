#!/usr/bin/env bash
# Usage: ahamkara-update [mac|win|web] [--once] [--install]
set -euo pipefail

platform="mac"
platform_set=false
install=false

usage() {
  echo "Usage: ahamkara-update [mac|win|web] [--once] [--install]" >&2
}

for argument in "$@"; do
  case "$argument" in
    --once) ;;
    --install) install=true ;;
    mac|win|web)
      if [ "$platform_set" = true ]; then
        usage
        exit 2
      fi
      platform="$argument"
      platform_set=true
      ;;
    *)
      usage
      exit 2
      ;;
  esac
done

if [ "$install" = true ]; then
  install_path="$HOME/.local/bin/ahamkara-update"
  mkdir -p "$(dirname "$install_path")"
  if [ ! "${BASH_SOURCE[0]}" -ef "$install_path" ]; then
    cp -f "${BASH_SOURCE[0]}" "$install_path"
  fi
  chmod 755 "$install_path"
  echo "Installed ahamkara-update to $install_path"
  echo "Make sure PATH includes $HOME/.local/bin"
  exit 0
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "Error: jq is required. Install it with: brew install jq" >&2
  exit 1
fi

token_file="$HOME/.config/ahamkara/token"
if [ -n "${AHAMKARA_FORGEJO_TOKEN:-}" ]; then
  token="$AHAMKARA_FORGEJO_TOKEN"
elif [ -f "$token_file" ]; then
  token="$(head -n 1 "$token_file" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
else
  token=""
fi

if [ -z "$token" ]; then
  echo "Error: missing Forgejo token; create $token_file with your token." >&2
  exit 1
fi

package_name="ahamkara-dev-$platform"
api_url="https://git.2helix.org/api/v1/packages/taufeeq26?type=generic&q=$package_name"
package_url="https://git.2helix.org/api/packages/taufeeq26/generic/$package_name"
install_root="$HOME/ahamkara-dev/$platform"
current_link="$install_root/CURRENT"

version="$(curl -fsS -H "Authorization: token $token" "$api_url" \
  | jq -r 'sort_by(.created_at) | last | .version // empty')"

if [ -z "$version" ]; then
  echo "no build available" >&2
  exit 1
fi

version_dir="$install_root/$version"

if [ ! -d "$version_dir" ]; then
  archive_name="$package_name-$version.zip"
  mkdir -p "$version_dir"
  curl -fsS -H "Authorization: token $token" \
    -o "$version_dir/$archive_name" \
    "$package_url/$version/$archive_name"
  unzip -q "$version_dir/$archive_name" -d "$version_dir"
  if [ "$platform" = "mac" ]; then
    inner_zip="$version_dir/Ahamkara-mac.zip"
    if command -v ditto >/dev/null 2>&1; then
      ditto -x -k "$inner_zip" "$version_dir"
    else
      unzip -q "$inner_zip" -d "$version_dir"
    fi
    rm -f "$inner_zip"
  fi
fi

tmp_link="$install_root/.CURRENT.tmp.$$"
ln -sfn "$version_dir" "$tmp_link"
mv -f "$tmp_link" "$current_link"

prune_old_versions() {
  local kept=1 version_dir_path
  while IFS= read -r version_dir_path; do
    [ -d "$version_dir_path" ] && [ ! -L "$version_dir_path" ] || continue
    if [ "$version_dir_path" = "$version_dir" ]; then
      continue
    fi
    if [ "$kept" -lt 2 ]; then
      kept=$((kept + 1))
    else
      rm -rf "$version_dir_path"
    fi
  done < <(ls -td "$install_root"/* 2>/dev/null || true)
}

prune_old_versions

echo "Build $version ready: $install_root/CURRENT/Ahamkara.app"
if [ "$platform" = "mac" ]; then
  echo "Start it with: open $install_root/CURRENT/Ahamkara.app"
fi
