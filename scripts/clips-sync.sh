#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLIPS_DIR="${ROOT_DIR}/logs/clips"
ENV_FILE="${ROOT_DIR}/scripts/clips.env"

if [[ $# -ne 1 || -z "$1" ]]; then
  echo "usage: clips-sync.sh <clip id>" >&2
  exit 2
fi

clip_id="$1"
if [[ "$clip_id" == */* || "$clip_id" == "." || "$clip_id" == ".." ]]; then
  echo "clips-sync: invalid clip id: ${clip_id}" >&2
  exit 2
fi

if [[ -f "$ENV_FILE" ]]; then
  source "$ENV_FILE"
fi

target="${CLIP_SYNC_TARGET:-}"
if [[ -z "$target" ]]; then
  echo "clips-sync: CLIP_SYNC_TARGET is not set; add it to scripts/clips.env (see scripts/clips.env.example)." >&2
  exit 1
fi

clip_dir="${CLIPS_DIR}/${clip_id}"
index_file="${CLIPS_DIR}/index.json"

if [[ ! -d "$clip_dir" ]]; then
  echo "clips-sync: clip directory not found: ${clip_dir}" >&2
  exit 1
fi
if [[ ! -f "$index_file" ]]; then
  echo "clips-sync: clip index not found: ${index_file}" >&2
  exit 1
fi

target_root="${target%/}"
if ! rsync -az "${clip_dir}/" "${target_root}/${clip_id}/"; then
  echo "clips-sync: could not sync ${clip_id} to ${target}; target is unreachable or not writable." >&2
  exit 1
fi
if ! rsync -az "$index_file" "${target_root}/index.json"; then
  echo "clips-sync: could not sync index.json to ${target}; target is unreachable or not writable." >&2
  exit 1
fi

echo "clips-sync: synced ${clip_id} and index.json to ${target}"
