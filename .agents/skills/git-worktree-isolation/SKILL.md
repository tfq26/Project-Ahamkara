---
name: git-worktree-isolation
description: Rules for isolating parallel workers in git worktrees and keeping build artifacts and un-LFS binary assets out of commits.
---

# Skill: Git Worktree Isolation

## Rules
- Each parallel worker executes inside its own worktree (`git worktree add ../wt-issue-<id> -b feat/issue-<id> main`) so workers never overwrite each other.
- Clean up merged/finished worktrees with `git worktree remove ../wt-issue-<id>`.
- Never commit `.godot/`, `exports/`, `.env`, or un-LFS'd binary assets (`.glb`, `.png`, `.wav`).
