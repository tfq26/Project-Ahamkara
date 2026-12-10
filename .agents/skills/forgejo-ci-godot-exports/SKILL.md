---
name: forgejo-ci-godot-exports
description: Rules for the Forgejo Godot 4 export pipeline covering CI image pinning, stage gating, web compatibility settings, and artifact actions.
---

# Skill: Forgejo CI & Godot 4 Exports

## Rules
- Keep `.forgejo/workflows/godot-ci.yml` pinned to `barichello/godot-ci:4.4.1`.
- Never allow Stage 4 exports to run if Stage 1 (`gdlint`, `gdformat --check`, `--import --quit`) or Stage 2 (`GUT`) fails.
- Web exports must use the **Compatibility** renderer and single-threaded mode (`threads_support=false`) unless explicitly tested with COOP/COEP headers.
- Desktop delivery pushes `main-mac` and `main-win` via `butler` only from `main` when `ITCH_API_KEY` is configured.
- Always use `forgejo/upload-artifact@v4` and `forgejo/download-artifact@v4` in Forgejo workflows (never `actions/upload-artifact@v4`, which fails with `GHESNotSupportedError`).
- Always ad-hoc sign Linux-exported `macOS` `.app` bundles with `rcodesign sign` before re-zipping (`zip -q -r -y`) so Apple Silicon accepts the Mach-O signature.
