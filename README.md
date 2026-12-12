# Frontier Bastion

A lightweight 2D tower-defense / base-building / resource-gathering game for macOS (Apple Silicon), built with Godot 4.7.

## MVP scope

- One handcrafted map, one HQ, one outpost.
- Player avatar moves and clicks resource nodes to gather wood / stone / metal.
- Two wall tiers and three tower types.
- Three enemy types (walker, fast, wall-breaker).
- Discrete day/night phases with countdown and pause.
- 5–8 tech upgrades.
- Save/load with versioned JSON.
- Immediate feedback: floating text, particles, sound, screen shake.

## Controls

- Left click: move / gather / place.
- Drag: place wall segments or towers.
- Right click: cancel placement.
- `1`–`4`: switch build type.
- `Space`: pause.
- `Esc`: menu.

## Run

```bash
godot --path .
```

## Status

Initial scaffold. Gameplay, visuals and polish are implemented by the agent team.
