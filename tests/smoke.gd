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
	DirAccess.remove_absolute("user://frontier_save.json")
	var m: Variant = load("res://scripts/main.gd").new()
	root.add_child(m)

	# floors and flow field
	check(m.flow[m.hq_cell.y][m.hq_cell.x] == 0, "flow field seeds HQ with distance 0")
	check(m.flow[0][0] > 0, "flow field reaches the map corner")

	# the first 15 seconds are preparation time, then the first wave streams in
	check(m.phase == "BATTLE", "game starts in continuous battle phase")
	check(m.wave == 0 and m.enemies.is_empty(), "first 15 seconds are preparation time")
	check(absf(m.wave_time - 15.0) < 0.01, "preparation timer is 15 seconds")
	m.wave_time = 0.0
	m._advance_wave()
	check(m.wave == 1 and m.spawn_queue.size() == 30, "first wave queues 30 monsters")
	check(m.wave == 1 and m.day == 2, "first wave advances day to 2")

	# the 10-second wave timer advances the wave through _process
	m.phase = "BATTLE"
	m.wave = 0
	m.day = 1
	m.wave_time = 10.0
	m.paused = false
	m.victory_reached = false
	m.enemies.clear()
	m.spawn_queue.clear()
	for i in 601:
		m._process(1.0 / 60.0)
	check(m.wave == 1, "10-second timer advances the first wave")
	check(m.wave == 1 and m.day == 2, "first wave advances day to 2")
	for i in 30:
		m._update_spawns(1.0)
	check(m.enemies.size() == 30, "first wave spawns 30 monsters gradually")
	var team0 := 0
	var team1 := 0
	var centered := true
	var horizontal := true
	for e in m.enemies:
		if e.pos.y < 15.0:
			team0 += 1
		else:
			team1 += 1
		if e.pos.y < 14.0 or e.pos.y > 17.0:
			centered = false
		if absf(e.pos.y - 14.5) > 0.001 and absf(e.pos.y - 16.5) > 0.001:
			horizontal = false
	check(team0 == 15 and team1 == 15, "wave spawns two teams of 15")
	check(centered, "wave is centered on the left middle")
	check(horizontal, "two teams form horizontal lines")
	check(m.enemies[0].pos.x <= 1.5, "enemies enter from the left edge")
	check(m.enemies[0].kind == "walker", "first wave is all walkers")
	check(m.enemies[0].hp == 80.0 and m.enemies[0].damage == 1.5,
		"first wave has low HP and attack power")
	check(absf(m.enemies[0].speed - 0.35) < 0.001, "first wave speed is slow")

	# outpost is on screen and above the bottom build palette
	m.shake = 0.0
	var off0: Vector2 = m._world_offset()
	var vs: Vector2 = m._view_size()
	var op_screen: Vector2 = off0 + (Vector2(m.outpost_cell) + Vector2(0.5, 0.5)) * m.TILE
	check(op_screen.x >= 0.0 and op_screen.x <= vs.x, "outpost is horizontally on screen")
	check(op_screen.y > m.HUD_H and op_screen.y < vs.y - 70.0, "outpost is visible above the build palette")

	# camera follows the player in pixel space
	var off_before: Vector2 = m._world_offset()
	m.player = Vector2(19.5, 6.0)
	m._update_camera(1.0)
	var off_after: Vector2 = m._world_offset()
	check(off_before != off_after, "camera offset changes when the player moves")
	check(m.cam == m.player * m.TILE, "camera tracks the player in pixel units")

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
	m.enemies.clear()
	m.phase = "BATTLE"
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
	m.spawn_queue.clear()
	m._spawn_wave(1)
	check(m.spawn_queue.size() == 30, "wave spawning queues 30 monsters")
	for i in 30:
		m._update_spawns(1.0)
	check(m.enemies.size() == 30, "wave spawning produces 30 monsters")
	var hq_before: float = m.buildings[m.hq_cell].hp
	for i in 4000:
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

	# gather, build, upgrade
	m.resources["wood"] = 999
	m.resources["stone"] = 999
	m.resources["metal"] = 999
	var node: Dictionary = m.nodes[0]
	var node_before: int = node.amount
	var wood_before: int = m.resources["wood"]
	m._click_cell(node.cell)
	check(node.amount < node_before and m.resources["wood"] > wood_before, "gathering transfers resources")

	m.buildings[m.outpost_cell] = {"kind": "OUTPOST", "hp": 350.0, "max": 350.0}
	m.upgrades["outpost_capacity"] = 0
	m.selected_build = 3
	m._try_place(Vector2i(8, 19))
	m._try_place(Vector2i(9, 19))
	check(m.buildings.has(Vector2i(8, 19)) and m.buildings.has(Vector2i(9, 19)),
		"two towers fit in the outpost radius")
	m._try_place(Vector2i(10, 19))
	check(not m.buildings.has(Vector2i(10, 19)), "third outpost tower is rejected when slots are full")
	m._try_place(Vector2i(20, 10))
	check(m.buildings.has(Vector2i(20, 10)), "tower far from the outpost is allowed when outpost slots are full")
	check(m._outpost_slot_full(Vector2i(10, 19)), "outpost slot full predicate")
	check(not m._outpost_slot_full(Vector2i(20, 10)), "far cell is not subject to outpost cap")

	var cap_before: int = m.upgrades["outpost_capacity"]
	m._buy_upgrade("outpost_capacity")
	check(m.upgrades["outpost_capacity"] == cap_before + 1, "upgrade purchase increments the level")

	# full save/load round trip
	m.player = Vector2(12.25, 8.5)
	m.wave = 3
	m.paused = true
	m.resources["wood"] = 123
	m.resources["stone"] = 45
	m.resources["metal"] = 7
	m.upgrades["tower_damage"] = 2
	m.upgrades["outpost_capacity"] = 1
	m.nodes[0].amount = 42
	m.day = 4
	m.phase = "BATTLE"
	m.wave_time = 12.5
	m._save_game()

	m.player = Vector2(0.0, 0.0)
	m.wave = 0
	m.paused = false
	m.resources["wood"] = 0
	m.resources["stone"] = 0
	m.resources["metal"] = 0
	m.upgrades["tower_damage"] = 0
	m.upgrades["outpost_capacity"] = 0
	m.nodes[0].amount = 100
	m.day = 99
	m.phase = "BATTLE"
	m.wave_time = 30.0
	m._load_game()

	check(m.player.distance_to(Vector2(12.25, 8.5)) < 0.001, "save/load restores player position")
	check(m.wave == 3, "save/load restores wave")
	check(m.paused == true, "save/load restores paused")
	check(m.resources["wood"] == 123 and m.resources["stone"] == 45 and m.resources["metal"] == 7,
		"save/load restores resource amounts")
	check(m.upgrades["tower_damage"] == 2 and m.upgrades["outpost_capacity"] == 1,
		"save/load restores upgrades")
	check(m.nodes[0].amount == 42, "save/load restores node amounts")
	check(m.day == 4 and m.phase == "BATTLE" and absf(m.wave_time - 12.5) < 0.01,
		"save/load restores day, phase and timer")
	check(typeof(m.resources["wood"]) == TYPE_INT and typeof(m.upgrades["tower_damage"]) == TYPE_INT,
		"resources and upgrades are ints after load")

	# missing day derives from wave
	var f8 := FileAccess.open("user://frontier_save.json", FileAccess.WRITE)
	if f8:
		f8.store_string(JSON.stringify({"version": 2, "wave": 3, "phase": "BATTLE"}))
		f8.close()
	m.day = 99
	m._load_game()
	check(m.day == 4, "missing day derives from wave")
	check(m.buildings.has(m.hq_cell) and m.buildings.has(m.outpost_cell),
		"save/load restores HQ and outpost")

	# load clears transient enemies/projectiles
	m.enemies.append({"pos": Vector2(1, 1), "hp": 10.0, "max": 10.0, "damage": 1.0,
		"speed": 1.0, "kind": "walker", "slow": 0.0})
	m.projectiles.append({"pos": Vector2(1, 1), "vel": Vector2(1, 0), "damage": 1.0,
		"life": 1.0, "slow": 0.0})
	m._save_game()
	m._load_game()
	check(m.enemies.is_empty() and m.projectiles.is_empty(),
		"load clears transient enemies and projectiles")

	# destroyed outpost loses tower slots and dawn metal bonus
	m.buildings[m.outpost_cell] = {"kind": "OUTPOST", "hp": 0.0, "max": 350.0}
	check(m._outpost_tower_count() == 0, "destroyed outpost has no tower slots")
	m.resources["wood"] = 999
	m.resources["stone"] = 999
	m.resources["metal"] = 999
	m.selected_build = 3
	m._try_place(Vector2i(10, 19))
	check(m.buildings.has(Vector2i(10, 19)), "tower is allowed after the outpost is destroyed")
	var metal_before: int = m.resources["metal"]
	m.phase = "BATTLE"
	m.wave = 1
	m.wave_time = 0.0
	m.victory_reached = false
	m._advance_wave()
	check(m.resources["metal"] == metal_before, "destroyed outpost gives no wave metal bonus")

	# malformed save does not crash the loader
	var f := FileAccess.open("user://frontier_save.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"version": 1,
			"resources": [1, 2, 3],
			"upgrades": [1],
			"player": [1, 2],
			"nodes": "bad",
			"buildings": "bad",
		}))
		f.close()
	m._load_game()
	check(m.resources.has("wood") and m.upgrades.has("wall_tier"),
		"malformed save leaves default resources and upgrades")
	check(m.buildings.has(m.hq_cell), "malformed save keeps the HQ")

	# malformed dicts with missing keys do not crash
	var f2 := FileAccess.open("user://frontier_save.json", FileAccess.WRITE)
	if f2:
		f2.store_string(JSON.stringify({
			"version": 1,
			"resources": {"wood": 1, "stone": 2, "metal": 3},
			"upgrades": {"wall_tier": 1},
			"player": {"x": 1, "y": 2},
			"nodes": [{"kind": "wood"}],
			"buildings": [{"x": 1, "y": 2, "data": {"kind": "WALL_WOOD"}}],
		}))
		f2.close()
	m._load_game()
	check(m.nodes.size() == 1 and m.nodes[0].amount == 0,
		"malformed node defaults to amount 0")
	check(m.buildings.has(Vector2i(1, 2)),
		"malformed building loads with default hp/max")

	# v1 save migrates the old outpost cell
	var f3 := FileAccess.open("user://frontier_save.json", FileAccess.WRITE)
	if f3:
		f3.store_string(JSON.stringify({
			"version": 1,
			"resources": {"wood": 10, "stone": 10, "metal": 10},
			"upgrades": {"wall_tier": 1, "tower_damage": 0, "tower_range": 0,
				"gather_speed": 0, "outpost_capacity": 0, "repair_speed": 0},
			"day": 2,
			"phase": "DAY",
			"phase_time": 20.0,
			"buildings": [
				{"x": 20, "y": 15, "data": {"kind": "HQ", "hp": 1000.0, "max": 1000.0}},
				{"x": 7, "y": 23, "data": {"kind": "OUTPOST", "hp": 350.0, "max": 350.0}},
			],
		}))
		f3.close()
	m._load_game()
	check(m.buildings.has(m.outpost_cell), "v1 save migrates outpost to the new cell")
	check(not m.buildings.has(Vector2i(7, 23)), "v1 save removes the old outpost cell")

	# v1 migration keeps the outpost when the new cell is occupied
	var f4 := FileAccess.open("user://frontier_save.json", FileAccess.WRITE)
	if f4:
		f4.store_string(JSON.stringify({
			"version": 1,
			"resources": {"wood": 10, "stone": 10, "metal": 10},
			"upgrades": {"wall_tier": 1, "tower_damage": 0, "tower_range": 0,
				"gather_speed": 0, "outpost_capacity": 0, "repair_speed": 0},
			"day": 2,
			"phase": "DAY",
			"phase_time": 20.0,
			"buildings": [
				{"x": 20, "y": 15, "data": {"kind": "HQ", "hp": 1000.0, "max": 1000.0}},
				{"x": 7, "y": 23, "data": {"kind": "OUTPOST", "hp": 350.0, "max": 350.0}},
				{"x": 7, "y": 19, "data": {"kind": "WALL_WOOD", "hp": 150.0, "max": 150.0}},
			],
		}))
		f4.close()
	m._load_game()
	var outposts := 0
	for cell in m.buildings:
		if m.buildings[cell].kind == "OUTPOST":
			outposts += 1
	check(outposts == 1, "v1 migration keeps the outpost when the new cell is occupied")
	check(m.outpost_cell != Vector2i(7, 23), "v1 migration updates the outpost cell")

	# v2 save/load restores the migrated outpost cell
	m._save_game()
	m.outpost_cell = Vector2i(7, 19)
	m._load_game()
	check(m.outpost_cell == Vector2i(6, 19), "v2 save/load restores the migrated outpost cell")

	# malformed phase and node kind
	var f5 := FileAccess.open("user://frontier_save.json", FileAccess.WRITE)
	if f5:
		f5.store_string(JSON.stringify({
			"version": 1,
			"resources": {"wood": 1, "stone": 2, "metal": 3},
			"upgrades": {"wall_tier": 1},
			"phase": ["DAY"],
			"nodes": [{"x": 1, "y": 2, "kind": "bogus", "amount": 5}],
			"buildings": [],
		}))
		f5.close()
	m._load_game()
	check(m.phase == "BATTLE", "malformed phase keeps a valid phase")
	check(m.nodes.size() == 1 and m.nodes[0].kind == "wood",
		"malformed node kind defaults to wood")

	# v1 save missing nodes/buildings resets to defaults
	var f6 := FileAccess.open("user://frontier_save.json", FileAccess.WRITE)
	if f6:
		f6.store_string(JSON.stringify({
			"version": 1,
			"resources": {"wood": 1, "stone": 2, "metal": 3},
			"upgrades": {"wall_tier": 1},
		}))
		f6.close()
	m._load_game()
	check(m.nodes.size() == 7, "v1 save without nodes resets to default nodes")
	check(m.buildings.has(m.outpost_cell), "v1 save without buildings resets to default outpost")

	# v1 migration prefers a healthy outpost over a destroyed one
	var f7 := FileAccess.open("user://frontier_save.json", FileAccess.WRITE)
	if f7:
		f7.store_string(JSON.stringify({
			"version": 1,
			"resources": {"wood": 10, "stone": 10, "metal": 10},
			"upgrades": {"wall_tier": 1, "tower_damage": 0, "tower_range": 0,
				"gather_speed": 0, "outpost_capacity": 0, "repair_speed": 0},
			"day": 2,
			"phase": "DAY",
			"phase_time": 20.0,
			"buildings": [
				{"x": 20, "y": 15, "data": {"kind": "HQ", "hp": 1000.0, "max": 1000.0}},
				{"x": 7, "y": 23, "data": {"kind": "OUTPOST", "hp": 350.0, "max": 350.0}},
				{"x": 7, "y": 19, "data": {"kind": "OUTPOST", "hp": 0.0, "max": 350.0}},
			],
		}))
		f7.close()
	m._load_game()
	check(m.buildings.has(m.outpost_cell) and m.buildings[m.outpost_cell].hp > 0.0,
		"v1 migration keeps a healthy outpost over a destroyed one")

	# later waves are stronger than earlier waves
	m.enemies.clear()
	m._spawn_enemy_at(Vector2(0, 0), "walker", 1)
	var hp1: float = m.enemies[0].hp
	var dmg1: float = m.enemies[0].damage
	var spd1: float = m.enemies[0].speed
	m.enemies.clear()
	m._spawn_enemy_at(Vector2(0, 0), "walker", 2)
	check(m.enemies[0].hp > hp1 and m.enemies[0].damage > dmg1 and m.enemies[0].speed > spd1,
		"wave 2 is stronger than wave 1")

	# fifth wave adds one boss, and clearing it triggers victory
	m.buildings[m.hq_cell] = {"kind": "HQ", "hp": 1000.0, "max": 1000.0}
	m.enemies.clear()
	m.spawn_queue.clear()
	m.wave = 4
	m.phase = "BATTLE"
	m.paused = false
	m.victory_reached = false
	m._advance_wave()
	check(m.wave == m.WIN_WAVES and m.spawn_queue.size() == 31,
		"fifth wave queues 30 monsters plus one boss")
	for i in 31:
		m._update_spawns(1.0)
	check(m.enemies.size() == 31, "fifth wave spawns 30 monsters plus one boss")
	var bosses := 0
	for e in m.enemies:
		if e.kind == "boss":
			bosses += 1
	check(bosses == 1, "fifth wave has exactly one boss")
	for e in m.enemies:
		if e.kind == "boss":
			check(e.hp > 600.0 and e.damage > 8.0, "boss is stronger than normal monsters")
			check(absf(e.pos.y - 15.5) < 0.001, "boss is on the central axis")
	m.enemies.clear()
	m._check_victory()
	check(m.phase == "VICTORY", "clearing the final wave triggers victory")
	check(m.paused == true, "victory pauses the game")

	# victory phase round-trips through save/load
	m._save_game()
	m.phase = "BATTLE"
	m.paused = false
	m._load_game()
	check(m.phase == "VICTORY" and m.paused == true, "save/load restores victory state")

	# continuing after victory resumes play without re-triggering victory
	m.phase = "VICTORY"
	m.paused = true
	m.victory_reached = true
	m.wave = m.WIN_WAVES
	m._continue_after_victory()
	check(m.phase == "BATTLE" and m.paused == false, "continue after victory resumes play")
	m.wave_time = 0.0
	m._advance_wave()
	check(m.phase == "BATTLE", "continued game does not re-trigger victory")
	check(m.wave == m.WIN_WAVES + 1, "continued game advances the wave")

	# save/load preserves the continued-victory flag
	m.phase = "BATTLE"
	m.wave = m.WIN_WAVES
	m.victory_reached = true
	m.paused = false
	m.wave_time = 30.0
	m._save_game()
	m.victory_reached = false
	m._load_game()
	check(m.phase == "BATTLE" and m.victory_reached == true,
		"save/load preserves continued victory state")

	# restart resets the whole run and spawns the first wave
	m._reset_game()
	check(m.phase == "BATTLE" and m.paused == false and m.wave == 0 and m.day == 1,
		"restart resets phase, wave and day")
	check(m.enemies.is_empty() and m.spawn_queue.is_empty() and absf(m.wave_time - 15.0) < 0.01,
		"restart starts with a 15-second preparation time")
	m.wave_time = 0.0
	m._advance_wave()
	for i in 30:
		m._update_spawns(1.0)
	check(m.enemies.size() == 30, "restart spawns the first wave")
	check(m.resources.wood == 90 and m.resources.stone == 70 and m.resources.metal == 35,
		"restart resets resources")
	check(m.buildings.has(m.hq_cell) and m.buildings[m.hq_cell].hp == 1000.0,
		"restart restores the HQ")
	check(m.buildings.has(m.outpost_cell) and m.buildings[m.outpost_cell].hp == 350.0,
		"restart restores the outpost")
	check(m.victory_reached == false, "restart clears the victory flag")

	# clicking the settlement restart button restarts the run
	m.phase = "VICTORY"
	m.paused = true
	m.wave = m.WIN_WAVES
	m.end_buttons = [{"rect": Rect2(0, 0, 100, 30), "action": "restart"}]
	m._on_left_click(Vector2(50, 15))
	check(m.phase == "BATTLE" and m.wave == 0, "clicking restart in the settlement menu restarts")

	# settlement load action loads the saved state
	m.player = Vector2(5.0, 5.0)
	m.wave = 2
	m.day = 3
	m.phase = "BATTLE"
	m.paused = false
	m._save_game()
	m.phase = "VICTORY"
	m.paused = true
	m._end_action("load")
	check(m.phase == "BATTLE" and m.wave == 2 and m.day == 3,
		"settlement load action loads the save")

	# destroyed HQ takes precedence over victory
	m.buildings[m.hq_cell] = {"kind": "HQ", "hp": 0.0, "max": 1000.0}
	m.wave = m.WIN_WAVES
	m.phase = "BATTLE"
	m.wave_time = 0.0
	m.paused = false
	m.victory_reached = false
	m.enemies.clear()
	m._simulate(0.0)
	check(m.phase == "DEFEAT", "destroyed HQ takes precedence over victory")

	DirAccess.remove_absolute("user://frontier_save.json")
	print("SMOKE RESULT: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
