# Lessons & Escalation Ledger

Record any 3-retry escalation or repeated mistake here (max 3 lines per entry), then convert it into a CI check, GUT test, or 2-line `SKILL.md` rule.

## Template
- **Date / Issue:** `#<id> <short title>`
- **Root Cause:** What failed and why the worker hit it.
- **System Upgrade:** `[CI check | GUT invariant | SKILL.md update]` added to prevent recurrence.

## 2026-12-08 — Forgejo Actions Artifact Upload
- **Date / Issue:** `Pass 1 CI` Forgejo artifact step (`actions/upload-artifact@v4`)
- **Root Cause:** `actions/upload-artifact@v4` rejects Forgejo with `GHESNotSupportedError`.
- **System Upgrade:** `[SKILL.md update]` Switched workflow to `forgejo/upload-artifact@v4` / `forgejo/download-artifact@v4` and recorded rule in `.agents/skills/forgejo-ci-godot-exports/SKILL.md`.

## 2026-12-09 — Issue #1 Forensic Run Audit (`ses_da65f7c60ffe3jIWFtkzkXVWdN`)
- **Date / Issue:** `Issue #1` (`combat-gym-hand-cannon`, `df7bc52`)
- **Root Cause:** Worker spent 17 of 30 turns (~60% of \$0.23 cost) probing `/opt/gut` in Docker, reverse-engineering `gdlint` `class-definitions-order`, hand-running `gdformat`, and writing `/tmp` probes *after* `./scripts/qa.sh` already passed at Turn 23.
- **System Upgrade:** `[SKILL.md + AGENTS.md + scripts/]` Added `scripts/fmt.sh`, `scripts/inspect-run.py`, Stop-on-Green rule in `AGENTS.md`/`ship.sh`, GUT `9.3.1` & InputMap cheat sheets in skills, and `gdlint 4.3.3` `class-definitions-order` in `godot4-gdscript-standards`.

## 2026-12-09 — ship.sh shipped a step-limit-truncated Wave 2 run (Issue #19)
- `builder` (30 steps) ran out mid-integration on the large Wave 2 spec; its handoff note clearly listed ~80% of requirements as "Remaining", yet `ship.sh` proceeded to QA → green (no tests existed for unwritten features) → squash-merge → closed issue.
- Fixes: (1) `ship.sh` now detects "Maximum steps" in agent output, resumes once with `--continue`, and hard-stops without shipping if truncated twice; (2) `builder` step budget raised to 60; (3) huge integration specs should state explicitly what is already on `main` so resumed/re-dispatched builders don't redo or skip work.
- Rule of thumb: a green QA suite only proves the code that exists — it says nothing about spec completeness. Completion must be verified by the agent's own declaration plus the truncation guard, not by exit codes.

## 2026-12-09 — Issue #24 barrier module failed QA 3x on test-authored assumptions
- **Root Cause:** (a) Tests hardcoded `step_barrier(1.0)` against a 1.6s-deploy Doppler barrier — mid-deploy correctly blocks bullets, so damage was legitimately 0; step times must derive from the resource. (b) Ricochet used Godot `reflect()`, which preserves an incoming direction head-on — `bounce()` is the correct semantic.
- **System Upgrade:** `[GUT invariant]` Fixed tests derive step time from `deploy_seconds` and pin the bounce direction; `[SKILL.md update]` reflect-vs-bounce rule added to `godot4-gdscript-standards`.

## 2026-12-09 — Issue #23 decomposition truncated twice at 60 steps (refactor done, tests unwritten)
- **Root Cause:** A 995→596-line controller refactor consumed the whole step budget; the builder finished the split but ran out before writing the spec-mandated test suite. The truncation guard correctly hard-stopped and preserved the worktree; lead completed the 6-test suite from the WIP (255/255 green).
- **System Upgrade:** `[Process rule]` Split large refactors into per-component sequential issues and write each component's tests alongside it, never batched at the end.

## 2026-12-09 — Issue #25 run died with a phantom "syntax error" + dead Codex escalation
- **Root Cause:** (a) `ship.sh` was committed-to (`--archived` edit, `cb5a1f4`) while a run was in flight — bash reads scripts incrementally by byte offset, so the mid-run edit misaligned the parser and produced a bogus line-239 syntax error. (b) `codex exec --full-auto` is not a flag of the installed Codex CLI, so both escalation attempts died instantly.
- **System Upgrade:** `[scripts fix]` Codex calls now use `--dangerously-bypass-approvals-and-sandbox` (parity with the unsandboxed opencode builders); `[process rule]` never commit edits to `scripts/ship.sh` while a ship run is in flight — check `pgrep -f ship.sh` first.

## 2026-12-09 — CI Stage 4/5 "failure" on 6c56809 was runner contention, not code
- **Root Cause:** Pushed a second commit (1d1ad0b) to `main` while 6c56809's Stage 4/5 was mid-flight on the single self-hosted runner (`ahamkara-ci`). The newer workflow run took the runner; the older run's in-flight jobs died as "failure." Same hazard class as editing `ship.sh` mid-run.
- **System Upgrade:** `[process rule]` Before pushing to `main`, check the newest CI run's status on the tip — if stages are in flight, wait. When a superseded SHA shows export/delivery failures, reproduce in `ahamkara-ci:4.4.1` locally before touching code (all three exports + rcodesign passed locally in minutes).

## 2026-12-09 — ship.sh SNAP_FILE trap bug turned clean exits into wave "failures"
- **Root Cause:** The snapshot-exec refactor ran `set -u`, but the EXIT trap referenced `${SNAP_FILE}` unbound in the post-exec re-entry path — a clean #28 merge exited nonzero, so `ship-wave.sh` reported FAILED/ESCALATED on a fully-shipped issue, and the merged wave log hid the per-issue truth.
- **System Upgrade:** `[scripts fix]` Bind `SNAP_FILE` in the snapshot environment and default the trap to `${SNAP_FILE:-}`; dry-run harness exit-code plumbing before trusting it with a real wave.

## 2026-12-09 — Issue #26 builder burned its whole run exploring, zero edits
- **Root Cause:** The Senior builder spent its entire step budget reading (even hitting a no-image-input wall on the reference PNG) without writing a line; the crash-guard correctly aborted before QA, but the run cost was wasted.
- **System Upgrade:** `[process rule]` For fully-locked specs, the dispatch prompt must state "the spec is complete — budget steps for implementation, minimal exploration." A zero-diff run is a re-dispatch (or lead-finish), never a silent pass.

## 2026-12-09 — Issue #27 mid-tier agent drifted off-spec into UI refactoring
- **Root Cause:** `builder-v4pro` abandoned its scoped gameplay fix mid-run, refactored unrelated ability-widget files, and broke gdlint (line >100) — the actual shield fix never landed in its run. Salvage pattern: keep the failing-first regression test, `git checkout --` the off-spec files, lead-finish the root cause.
- **System Upgrade:** `[process rule]` Mid-tier dispatch prompts must carry an explicit file scope ("do not touch anything outside X"); `retro.sh` gates promotion on 1st-attempt green runs, not on near-misses.

## 2026-12-09 — Parallel wave streams interleave; triage per-issue logs only
- **Root Cause:** Three concurrent `opencode run` streams merged in the wave output, making it impossible to attribute failures (one issue's QA lines appeared under another's tail). Per-issue `logs/ship-<id>-*.log` files were unambiguous.
- **System Upgrade:** `[process rule]` On wave failure, read the per-issue log files; treat the merged wave stream as noise.

## 2026-12-09 — Godot glTF import strips the "_Loop" suffix from animation names
- **Root Cause:** The glTF convention marks looping via name suffix; Godot's importer strips `_Loop` from clip names and bakes it into `Animation.loop_mode`. The Quaternius UAL clips imported as `Idle`/`Walk` (default library, LOOP_LINEAR), so every `has_animation("Idle_Loop")` check failed even though the library-path resolver was correct.
- **System Upgrade:** `[godot gotcha]` Assert against imported names, not source-file names - dump `get_animation_library_list()` through the containerized Godot before wiring imported GLB animations.

## 2026-12-09 — qa.sh run from the wrong tree reports main as a false green
- **Root Cause:** qa.sh tests the repo its own path resolves to; running it from the main checkout while intending to test a worktree silently QA'd the wrong tree (three false greens in one session). qa.sh now prints a `Testing: <root>` banner so mismatches are visible.
- **System Upgrade:** `[process rule]` Invoke worktree QA by absolute path (`<worktree>/scripts/qa.sh`) and read the banner.

## 2026-12-09 — First git-LFS asset Godot loads broke CI (checkout LFS auth gap)
- **Root Cause:** The GLB is the first LFS object Godot loads, exposing an auth trap: actions/checkout leaves its `http.<url>.extraheader` (x-access-token basic auth) in the repo config, git-lfs forwards that header to its own LFS API calls where Forgejo's LFS endpoint rejects it, and the extraheader TAKES PRECEDENCE over token-in-URL credentials - so token-in-URL alone fails whenever checkout ran first (proven with git-lfs 3.0.2 and 3.7.1, reproduced state-by-state in the CI image). Unsetting the extraheader makes token-in-URL work immediately; the server, token scope, and network path were all fine.
- **System Upgrade:** `[ci fix]` Checkout `lfs: true` retracted (checkout's own credential config breaks LFS auth). Stages 2/3/4 run an explicit LFS step: unset the checkout's `http.<url>.extraheader`, rewrite the remote with token-in-URL from the `LFS_TOKEN` Forgejo Actions secret, then `git lfs pull`. Any new binary asset (*.glb/png/wav) must be LFS-tracked and will ride this same step. First fix attempt also broke the workflow by inserting a second `with:` key into visual-qa's checkout (blind text-replace over shared config) - parse-validate workflow YAML with duplicate-key rejection before pushing.

## 2026-12-09 — ship.sh lint stage crashed silently on large parallel-wave diffs (#31)
- **Root Cause:** `set -o pipefail` + `git diff main | head -n 350`: in a parallel wave `main` had already absorbed sibling merges (#32/#33), so the diff exceeded 350 lines; `head` exited early, git took SIGPIPE (exit 141), and pipefail killed ship.sh after QA + Visual QA had already passed — no ledger entry, no merge, work stranded uncommitted. The stale-base diff also fed the lint reviewer phantom deletions of sibling work.
- **System Upgrade:** `[scripts/ship.sh]` Lint diff now scopes to the worktree fork point (`git diff "$(git merge-base HEAD main)"`) so the reviewer sees only this issue's changes, and pipes through `sed -n '1,350p'`, which reads all input — no SIGPIPE under pipefail.

## #40 Caligo target move: three failed runs (Dec 2026)
- **Symptom:** builder-cheap (two runs) and builder-v4pro (one run) exited with no file edits.
- **Root cause:** the agents explored the whole repo (Glob and Grep returning 100+ matches) and hit the output token limit ("Response still truncated after two output token limit continuations") before editing. The junior run also exited 0 with no edits.
- **Rule:** when a spec gives exact coordinates, the agent must edit directly and skip repo-wide searches. Route to `codex`.
