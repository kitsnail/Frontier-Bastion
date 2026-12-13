# Next-phase issues (draft)

This is a local draft, not yet published to GitHub. Each item is one issue and one PR.

## P0 — close the MVP and add evidence

### Issue 1: Merge MVP PR #1 and verify the main baseline

- Problem: PR #1 is open and mergeable, but `origin/main` is at `4aed6dc` and HEAD `ae399ec` is not an ancestor of it.
- Completion: PR merged; `git merge-base --is-ancestor ae399ec origin/main` returns 0; main CI is green.
- Dependency: owner confirms the merge.
- Status:已完成

### Issue 2: Add a 5-minute headless soak to CI

- Problem: CI runs only 300 frames; the MVP acceptance criterion asks for a 5-minute headless run.
- Completion: CI runs `--quit-after 18000` (or equivalent 5 minutes) and exits 0.
- Dependency: none.
- Status:已实现，待 CI 验证

### Issue 3: Add macOS export verification to CI

- Problem: the local `build/FrontierBastion.app` is older than HEAD; CI only runs Linux headless.
- Completion: CI exports from HEAD, runs the exported app headless for 300 frames, and records commit/tag/digest.
- Dependency: export templates.
- Status:已实现，待 CI 验证

### Issue 4: Benchmark 60 FPS with a few hundred enemies

- Problem: the acceptance criterion says "target 60 FPS on Apple Silicon with a few hundred enemies", but no benchmark exists.
- Completion: define the scenario (300 enemies, towers, particles), measure frame time/FPS on Apple Silicon, report and tune.
- Dependency: interactive run.
- Status:已完成
- Evidence: `tests/bench.gd` (headless, 300 enemies × 600 frames) reports 0.90 ms/frame; the rendered run on Apple M1 Max reports 91–98 FPS (10.2–11.0 ms/frame) over 1200 frames. Terrain is drawn as one tiled texture instead of per-tile blits, and the particle pool is capped at 300.

### Issue 5: Interactive playtest checklist

- Problem: the game is not verified interactively in this session; PR screenshots are not in the repo.
- Completion: launch the game and verify WASD, gather, build, upgrade, pause, save/load, and the settlement menu; keep screenshots or a recording.
- Dependency: desktop run.
- Status:待验证

## P1 — semantics and documentation

### Issue 6: Adopt ADR-0001 (`day = wave`)

- Problem: `day` is never incremented; docs and code disagree about day, node respawn, HUD, and save timing.
- Completion: ADR accepted; code, docs, and tests agree on the chosen definition.
- Dependency: owner confirms `day = wave + 1` or strict `day = wave`.
- Status:已完成

### Issue 7: Fix documentation drift

- Problem: docs say wave lines at `y=14/16` but actual enemy centers are `14.5/16.5`; boss says `y=15` but actual is `15.5`; README says "no import resources" while the MVP says textures are loaded from imported resources; save fields and save timing are inconsistent.
- Completion: docs match code; tests assert the coordinates.
- Dependency: Issue 6 for the day wording.
- Status:已完成

### Issue 8: Add tests for timer, placement preview, and settlement actions

- Problem: smoke tests call `_advance_wave` manually and do not test the 10-second wave timer in `_process`; they do not test outpost-capacity preview or settlement load/exit clicks.
- Completion: new tests cover timer cadence, capacity preview, and settlement load/exit.
- Dependency: none.
- Status:已完成

### Issue 9: Align placement preview with placement rules

- Problem: `_draw_placement` checks only occupancy and affordability, not outpost tower capacity; `_try_place` rejects when capacity is full.
- Completion: preview shows rejection when capacity is full, or both paths share one predicate.
- Dependency: none.
- Status:已完成

## P2 — gameplay and balance

### Issue 10: Decide resource-respawn semantics

- Problem: `_advance_wave` resets every node to 100 each wave; docs say nodes respawn each day.
- Completion: decide per-wave or per-day, implement, and test.
- Dependency: Issue 6.
- Status:已决定

### Issue 11: Balance playtest

- Problem: first wave is weak and later waves escalate, but there is no playtest data for HP, damage, tower damage, or resource costs.
- Completion: record survival rate, HQ health, and resource curve per wave; tune from evidence.
- Dependency: Issue 5.
- Status:已完成
- Evidence: `tests/balance.gd` runs three fixed scenarios with a seeded RNG and records HQ HP, remaining enemies, and resources per wave.
  - No defense: HQ reaches 0 during wave 1.
  - Wood wall + 4 arrow towers, no upgrades: HQ stays at 1000 through waves 1–3, drops to 841.5 in wave 4, and reaches 0 in wave 5.
  - Stone wall tier 3 + 4 arrow towers with tower damage level 5: all five waves are cleared with HQ at 1000.
  - Metal rises by 5 per wave from the outpost bonus; wood/stone stay flat after the initial build.
  - No parameter change is needed; the current curve matches the intended escalation.

## P3 — maintainability

### Issue 12: Split `main.gd`

- Problem: `scripts/main.gd` is 1262 lines and holds state, simulation, UI, and save/load.
- Completion: split into focused modules; smoke still returns 0 failures.
- Dependency: after P0/P1 stabilize.
- Status:规划项
