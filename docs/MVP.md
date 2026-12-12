# Frontier Bastion — MVP specification

## Goal

A playable, good-looking 2D desktop MVP built with Godot 4.7.2. The agent team owns the implementation; no human intervention is required.

## Core loop

- **Day phase**: move, gather wood/stone/metal, build/upgrade, repair walls.
- **Night phase**: enemies spawn in escalating waves, towers shoot, walls block, HQ must survive.
- **Expansion**: one outpost contributes resources and limited defense.
- **Victory**: survive 5 waves; a settlement screen shows day, wave, HQ health and resources, with continue/restart/load/exit actions. Continuing after victory keeps the run going without re-triggering victory.
- **Failure**: HQ destroyed ends the run; the same settlement menu offers restart/load/exit.

## Controls

- `WASD` / arrow keys: move the player avatar.
- Left click resource node: gather.
- Left click ground: move avatar to that point.
- Drag from build palette / click grid: place wall or tower.
- Right click: cancel placement.
- `1`–`6`: select MOVE / wood wall / stone wall / arrow / cannon / slow tower.
- `Space`: pause.
- `Esc`: save and quit.
- After victory/defeat: a Red Alert-style settlement menu with `继续防守`, `重新开始`, `读取存档`, `退出游戏`. Keyboard: `C` continue, `R`/`N` restart, `F9` load, `Esc` quit.
- `B`: hide/show the build palette; `U`: hide/show the upgrade panel. Both live in a right sidebar outside the map, with tabs to switch between them.

## Map and pathfinding

- Handcrafted 40×30 grid, 32 px tiles.
- HQ near center; one outpost in a resource-rich area; enemies spawn from the left edge only.
- Grid-based flow field (BFS/Dijkstra) from HQ. Walls block cells; recompute only when walls change.
- Enemies follow the flow field; if blocked, attack the nearest wall.

## Resources

- Wood, stone, metal.
- Resource nodes have finite amounts and respawn each day.
- Gather rate upgrades.
- Floating text and particles on gather.

## Buildings

- HQ: core; destroyed = run ends.
- Outpost: resource contribution + limited tower slots. Towers within 3 cells of the outpost are capped at `2 + outpost_capacity`; placement is rejected when full.
- Walls: wood and stone tiers; repairable.
- Towers: arrow, cannon, slow; upgrade damage/range/effect.
- Build placement on grid cells; walls block, towers occupy cells.

## Enemies

- Walker, fast runner, wall-breaker.
- Waves spawn at night; count and HP escalate by day.
- Custom enemy manager; enemies are drawn as textured sprites in a single `_draw` pass; no per-enemy CharacterBody2D.
- Projectiles are stored in an array and rendered as arrow sprites; tower targeting uses distance checks.

## Day/night

- Discrete phases with countdown.
- Day: gather/build/upgrade. Night: defend.
- Pause available at any time.
- Visual tint and lighting shift between phases.

## Upgrades

- 6 upgrades: wall tier, tower damage, tower range, gather speed, outpost capacity, repair speed.
- Cost in resources; UI panel.

## Save/load

- Versioned JSON.
- Save on day start and on quit; load on start.
- Persist resources, buildings, upgrades, day count, phase, player position, wave, pause state, and node amounts. Resources and upgrades are cast to int on load; version 2 is written, and v1 saves are accepted with the outpost cell migrated.

## Visual and feedback requirements

- Warm, stylized, readable palette; clear silhouettes; soft shadows; outlines.
- HUD: resource bar, phase timer, day count, build palette, upgrade panel, pause.
- Feedback: floating text, particles, sound, screen shake, wave warning.
- Audio: short generated WAV cues for chop, mine, build, shoot, hit, upgrade, wave.

## Acceptance criteria

- `godot --headless --path . --quit-after 300` exits without script errors.
- `godot --headless --path . --script res://tests/smoke.gd` passes.
- Game launches and is playable with the controls above.
- Save/load round-trips player position, wave, pause state, resources, upgrades, nodes, buildings, day, phase, and timer.
- Surviving the final wave triggers victory; a destroyed HQ triggers defeat; victory state round-trips through save/load.
- Victory/defeat settlement menu supports continue, restart, load and exit; restart resets the run; continuing after victory does not re-trigger victory.
- No obvious runtime errors in a 5-minute headless run.
- macOS export builds and runs headless with textures loaded from imported resources.
- GitHub Actions smoke workflow runs on push / PR.
- Target 60 FPS on Apple Silicon with a few hundred enemies; benchmark and tune.
