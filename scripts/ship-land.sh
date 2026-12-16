#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source "$ROOT_DIR/scripts/worktree.sh"
feature="feat/${1:?Usage: ship-land.sh <feat-name>}"
validate_target "$feature"
if ! git show-ref --verify --quiet "refs/heads/$feature"; then
  echo "ERROR: $feature does not exist locally." >&2
  exit 1
fi

prepare_feature() {
  pull_target "$feature"
  git merge --no-edit main
  ./scripts/qa.sh
}

exec 200>"$(merge_lock main)" 201>"$(merge_lock "$feature")"
flock -x 200
flock -x 201
require_clean_main
pull_target main
with_feature_checkout "$feature" prepare_feature
git merge --squash "$feature"
git commit -m "Land $feature"
git push origin main
git push origin --delete "$feature"
git branch -D "$feature"
