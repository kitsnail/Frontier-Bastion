extends SceneTree
## Headless smoke test: run with
##   godot --headless --path . --script res://tests/smoke.gd
## It drives the gameplay systems directly and exits non-zero on failure.

var fails := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		fails += 1
		print("FAIL: ", msg)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var m: Variant = load("res://scripts/main.gd").new()
	root.add_child(m)

	# floors and flow field
	check(m.flow[m.hq_cell.y][m.hq_cell.x] == 0, "flow field seeds HQ with distance 0")
	check(m.flow[0][0] > 0, "flow field reaches the map corner")

	# placement + wall blocking the flow field
	m.resources["stone"] = 999
	m.resources["wood"] = 999
	m.resources["metal"] = 999
	var wall := Vector2i(m.hq_cell.x + 2, m.hq_cell.y)
	m.selected_build = 2
	m._try_place(wall)
	check(m.buildings.has(wall), "stone wall placement succeeds")
	check(m.flow[wall.y][wall.x] == -1, "wall cell is excluded from the flow field")

	# an enemy whose path is blocked attacks the wall instead of walking through
	m.phase = "NIGHT"
	var hp_before: float = m.buildings[wall].hp
	m.enemies.append({"pos": Vector2(wall.x + 1.5, wall.y + 0.5), "hp": 4000.0, "max": 4000.0,
		"damage": 60.0, "speed": 0.0, "kind": "walker", "slow": 0.0})
	for i in 60:
		m._simulate(1.0 / 60.0)
	check(m.buildings[wall].hp < hp_before, "blocked enemy attacks the wall")

	# towers acquire and damage targets
	m.selected_build = 3
	var tower := Vector2i(m.hq_cell.x - 2, m.hq_cell.y)
	m._try_place(tower)
	check(m.buildings.has(tower), "arrow tower placement succeeds")
	m.enemies.clear()
	m.enemies.append({"pos": Vector2(tower.x + 1.2, tower.y + 0.5), "hp": 500.0, "max": 500.0,
		"damage": 1.0, "speed": 0.0, "kind": "walker", "slow": 0.0})
	for i in 180:
		m._simulate(1.0 / 60.0)
	check(m.enemies.size() > 0 and m.enemies[0].hp < 500.0, "tower damages enemies")

	# spawned waves advance toward the HQ and deal damage
	m.enemies.clear()
	for i in 40:
		m._spawn_enemy()
	check(m.enemies.size() == 40, "enemy spawning works")
	var hq_before: float = m.buildings[m.hq_cell].hp
	for i in 1500:
		m._simulate(1.0 / 60.0)
	check(m.buildings[m.hq_cell].hp < hq_before, "enemies reach and damage the HQ")
	check(m.enemies.size() < 400, "enemy count stays bounded")

	# particles decay and the pool is capped
	m._burst(Vector2(5, 5), Color.RED, 1000, 3.0)
	check(m.particles.size() <= 900, "particle pool is capped")
	var before: int = m.particles.size()
	for i in 120:
		m._update_particles(1.0 / 60.0)
	check(m.particles.is_empty() or m.particles.size() < before, "particles decay over time")

	# screen shake decays
	m.shake = 12.0
	m._process(1.0 / 60.0)
	check(m.shake < 12.0, "screen shake decays")

	# save/load round trip
	m._save_game()
	var day_before: int = m.day
	m.day = 99
	m._load_game()
	check(m.day == day_before, "save/load restores the day counter")

	DirAccess.remove_absolute("user://frontier_save.json")
	print("SMOKE RESULT: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
