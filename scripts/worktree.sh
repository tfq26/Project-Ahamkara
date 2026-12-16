#!/usr/bin/env bash
set -euo pipefail

SHIP_TARGET="${SHIP_TARGET:-main}"

merge_lock() {
  echo "/tmp/ahamkara-merge-${1//\//-}.lock"
}

validate_target() {
  if [[ "$1" != main && "$1" != feat/?* ]] || ! git check-ref-format "refs/heads/$1"; then
    echo "Invalid shipping target: $1" >&2
    exit 1
  fi
}

require_clean_main() {
  if [[ "$(git branch --show-current)" != main || -n "$(git status --porcelain)" ]]; then
    echo "ERROR: Expected a clean main checkout at $PWD." >&2
    exit 1
  fi
}

pull_target() {
  local remote_ref
  if [[ "$1" != main ]]; then
    remote_ref="$(git ls-remote --heads origin "refs/heads/$1")"
    # The first ticket publishes the integration branch.
    [[ -n "$remote_ref" ]] || return 0
  fi
  git pull --rebase origin "$1"
}

# Run in a subshell so the checkout is released before unlocking the target.
with_feature_checkout() (
  local target="$1" checkout
  shift
  checkout="$(mktemp -d)"
  git worktree add "$checkout" "$target"
  trap 'git -C "$ROOT_DIR" worktree remove --force "$checkout"' EXIT
  cd "$checkout"
  "$@"
)

[[ "${BASH_SOURCE[0]}" == "$0" ]] || return 0

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WT_BASE="$(dirname "${ROOT_DIR}")/worktrees"
CMD="${1:-help}"

case "${CMD}" in
  new)
    ISSUE_ID="${2:?Usage: $0 new <issue-id> <slug>}"
    SLUG="${3:?Usage: $0 new <issue-id> <slug>}"
    WT_DIR="${WT_BASE}/issue-${ISSUE_ID}-${SLUG}"
    BRANCH="feat/issue-${ISSUE_ID}-${SLUG}"
    mkdir -p "${WT_BASE}"
    validate_target "$SHIP_TARGET"
    exec 200>"$(merge_lock "$SHIP_TARGET")"
    flock -x 200
    if ! git -C "$ROOT_DIR" show-ref --verify --quiet "refs/heads/$SHIP_TARGET"; then
      base=main
      if git -C "$ROOT_DIR" show-ref --verify --quiet "refs/remotes/origin/$SHIP_TARGET"; then
        base="origin/$SHIP_TARGET"
      fi
      git -C "$ROOT_DIR" branch "$SHIP_TARGET" "$base"
    fi
    git -C "$ROOT_DIR" worktree add "$WT_DIR" -b "$BRANCH" "$SHIP_TARGET"
    echo "Worktree ready: ${WT_DIR} (branch ${BRANCH})"
    ;;
  list)
    git -C "${ROOT_DIR}" worktree list
    ;;
  clean)
    ISSUE_ID="${2:?Usage: $0 clean <issue-id>}"
    MATCH="$(git -C "${ROOT_DIR}" worktree list --porcelain | awk '/^worktree /{print $2}' | grep "/issue-${ISSUE_ID}-" || true)"
    if [ -z "${MATCH}" ]; then
      echo "No worktree found for issue ${ISSUE_ID}"
      exit 1
    fi
    git -C "${ROOT_DIR}" worktree remove "${MATCH}"
    echo "Removed worktree: ${MATCH}"
    ;;
  *)
    echo "Usage:"
    echo "  $0 new <issue-id> <slug>   Create isolated worktree from $SHIP_TARGET"
    echo "  $0 list                    List active worktrees"
    echo "  $0 clean <issue-id>        Remove worktree for issue"
    exit 1
    ;;
esac
