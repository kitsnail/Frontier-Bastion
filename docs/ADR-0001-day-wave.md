# ADR-0001: Treat "day" as the wave ordinal

- Status: Accepted
- Date: 2026-12-13
- Deciders: project owner

## Context

Frontier Bastion is a continuous battle: a 15-second preparation window, then one wave every 10 seconds. The code still carries a `day` variable, saves it, and the MVP spec says nodes respawn each day, the HUD shows a day count, and the game saves on day start. In practice:

- `day` is initialized to 1 and never incremented (`scripts/main.gd:70`, `scripts/main.gd:614`).
- `_advance_wave` resets every resource node to 100 each wave (`scripts/main.gd:453-454`).
- The HUD does not display `day` (`scripts/main.gd:928-1027`).
- The game saves on wave advance and on quit, not on day start (`scripts/main.gd:465`, `scripts/main.gd:520`).

So the docs and code disagree about what a "day" is.

## Decision

Define `day` as the ordinal of the current wave:

- Increment `day` together with `wave` in `_advance_wave`.
- Display `day` in the HUD.
- Keep `day` in the v2 save format for compatibility, but validate/derive it on load.
- Treat each wave boundary as the "day" boundary for node respawn.
- Keep saving on wave advance and on quit; update the docs accordingly.

Definition detail: use `day = wave + 1` so the preparation phase is day 1 and wave 1 starts day 2. If strict `day = wave` is preferred, the preparation phase is day 0 and the HUD can show "准备阶段" instead of a day number.

## Alternatives

1. **Remove `day` entirely.** Use `wave` only. Simpler, but breaks the v2 save field and the documented day count.
2. **Implement a day/night cycle.** Larger design change; not part of the current MVP.
3. **Keep `day` but increment on a separate timer.** Semantics unclear; not recommended.

## Consequences

- Docs must say "each wave is a day" and remove the ambiguous "respawn each day" wording.
- The HUD gains a day count.
- Tests must assert that `day` increments with `wave`.
- v2 save/load keeps `day`; v1 migration remains unchanged.
- No gameplay change beyond display and node-respawn timing.

## Status

Accepted. The owner confirmed `day = wave + 1`; the preparation phase is day 1 and wave 1 starts day 2.
