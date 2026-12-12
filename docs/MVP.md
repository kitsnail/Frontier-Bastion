# Frontier Bastion — MVP specification

## Goal

A playable, good-looking 2D desktop MVP built with Godot 4.7.2. The agent team owns the implementation; no human intervention is required.

## Core loop

- **Day phase**: move, gather wood/stone/metal, build/upgrade, repair walls.
- **Night phase**: enemies spawn in escalating waves, towers shoot, walls block, HQ must survive.
- **Expansion**: one outpost contributes resources and limited defense.
- **Failure**: HQ destroyed ends the run; upgrades and meta progress persist.

## Controls

- `WASD` / arrow keys: move the player avatar.
- Left click resource node: gather.
- Left click ground: move avatar to that point.
- Drag from build palette / click grid: place wall or tower.
- Right click: cancel placement.
- `1`–`4`: select build type.
- `Space`: pause.
- `Esc`: menu / quit.

## Map and pathfinding

- Handcrafted 40×30 grid, 32 px tiles.
- HQ near center; one outpost in a resource-rich area; enemy spawn points at map edges.
- Grid-based flow field (BFS/Dijkstra) from HQ. Walls block cells; recompute only when walls change.
- Enemies follow the flow field; if blocked, attack the nearest wall.

## Resources

- Wood, stone, metal.
- Resource nodes have finite amounts and respawn each day.
- Gather rate upgrades.
- Floating text and particles on gather.

## Buildings

- HQ: core; destroyed = run ends.
- Outpost: resource contribution + limited tower slots.
- Walls: wood and stone tiers; repairable.
- Towers: arrow, cannon, slow; upgrade damage/range/effect.
- Build placement on grid cells; walls block, towers occupy cells.

## Enemies

- Walker, fast runner, wall-breaker.
- Waves spawn at night; count and HP escalate by day.
- Custom enemy manager; MultiMeshInstance2D rendering; no per-enemy CharacterBody2D.
- Projectiles pooled; tower targeting via distance/spatial checks.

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
- Persist resources, buildings, upgrades, day count, phase.

## Visual and feedback requirements

- Warm, stylized, readable palette; clear silhouettes; soft shadows; outlines.
- HUD: resource bar, phase timer, day count, build palette, upgrade panel, pause.
- Feedback: floating text, particles, sound, screen shake, wave warning.
- Audio: short generated WAV cues for chop, mine, build, shoot, hit, upgrade, wave.

## Acceptance criteria

- `godot --headless --path . --quit-after 300` exits without script errors.
- Game launches and is playable with the controls above.
- Save/load works.
- No obvious runtime errors in a 5-minute headless run.
- Target 60 FPS on Apple Silicon with a few hundred enemies; benchmark and tune.
