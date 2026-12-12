# Frontier Bastion

A lightweight 2D tower-defense / base-building / resource-gathering game for macOS (Apple Silicon), built with Godot 4.7.

## MVP scope

- One handcrafted map, one HQ, one outpost.
- Player avatar moves and clicks resource nodes to gather wood / stone / metal.
- Two wall tiers and three tower types.
- Three enemy types (walker, fast, wall-breaker).
- Discrete day/night phases with countdown and pause.
- Six tech upgrades.
- Save/load with versioned JSON (v2; v1 saves migrate the outpost cell). Persists player position, wave, pause state, and node amounts.
- Immediate feedback: floating text, particles, sound, screen shake.

## Controls

- `WASD` / arrow keys: move the avatar.
- Left click: gather a resource node, place a selected building, repair a damaged building, or move the avatar.
- Drag with left click while a building is selected: paint walls / towers across cells.
- Right click: cancel placement.
- `1`–`6`: select MOVE / wood wall / stone wall / arrow / cannon / slow tower.
- Click the upgrade panel (or `U` to hide it) to buy the six upgrades.
- Towers within 3 cells of the outpost share its limited slots: `2 + outpost_capacity` levels.
- `R`: repair the nearest damaged building.
- `Space`: pause. `Esc`: save and quit. `F5`: save. `F9`: load.

## Run

```bash
godot --path .
```

Textures are loaded from `assets/generated/*.png` at runtime, so the project does
not depend on imported resources.

## Test

```bash
godot --headless --path . --script res://tests/smoke.gd
```

## Status

Playable MVP: camera follows the player, day/night waves, flow-field combat, six upgrades, outpost tower slots, generated audio cues, particles, screen shake, and runtime PNG art.
