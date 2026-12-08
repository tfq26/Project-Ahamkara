# QA & Forgejo CI/CD Pipeline

Status: Active (Pass 1)

## 5-Stage Forgejo Pipeline
1. **Stage 1 — Static Gate (every push/PR):** `gdlint`, `gdformat --check`, no `get_parent().get_parent()`, `godot --headless --import --quit`.
2. **Stage 2 — Headless QA (every PR):** GUT unit & invariant tests (JUnit XML artifact) + Pass 2 multiplayer soak test.
3. **Stage 3 — Visual QA (Pass 2):** `xvfb` screenshot capture of `combat_gym.tscn` & menus + multimodal PR review.
4. **Stage 4 — Cross-Export (`main`):** macOS Universal (Apple Silicon), Windows x64, Web HTML5, Linux Dedicated Server via `barichello/godot-ci:4.4.1`.
5. **Stage 5 — Delivery (`main`):** `butler` push to private itch.io channels (`main-mac`, `main-win`, `main-web`).

## Testing Rules
- **Test invariants, not constants:** Verify magazine exhaustion, reload gating, cooldown rejection, and single-death state transitions.
- **Regression-first bug fixes:** Every bug PR adds a failing GUT test reproducing the bug before the fix commit.
- **Human Game-Feel Gate:** Automated QA verifies correctness; weekly 15-minute macOS playtests verify gunplay feel.
