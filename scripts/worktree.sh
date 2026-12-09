#!/usr/bin/env bash
set -euo pipefail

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
    git -C "${ROOT_DIR}" worktree add "${WT_DIR}" -b "${BRANCH}" main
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
    echo "  $0 new <issue-id> <slug>   Create isolated worktree from main"
    echo "  $0 list                    List active worktrees"
    echo "  $0 clean <issue-id>        Remove worktree for issue"
    exit 1
    ;;
esac
