extends SceneTree
## Headless balance harness: simulates fixed build scenarios across all five waves.
## Run: godot --headless --path . --script res://tests/balance.gd

const DT := 1.0 / 60.0
const SEED := 12345

var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: " + label)
	else:
		print("FAIL: " + label)
		failures += 1

func _make() -> Variant:
	var m: Variant = load("res://scripts/main.gd").new()
	root.add_child(m)
	m._reset_game()
	m.rng.seed = SEED
	for n in m.nodes:
		while n.amount > 0:
			m._click_cell(n.cell)
	return m

func _run_scenario(name: String, wall_kind: int, tower_kind: int, tower_rows: Array,
		damage_level: int, wall_tier: int) -> Dictionary:
	var m: Variant = _make()
	m.upgrades.wall_tier = wall_tier
	for i in damage_level:
		m._buy_upgrade("tower_damage")
	if wall_kind > 0:
		m.selected_build = wall_kind
		for y in range(12, 19):
			m._try_place(Vector2i(10, y))
	if tower_kind > 0:
		m.selected_build = tower_kind
		for y in tower_rows:
			m._try_place(Vector2i(12, y))

	var waves := []
	for w in range(1, 6):
		m._advance_wave()
		var frames := 0
		while m.wave_time > 0.0 and m.phase == "BATTLE":
			m._simulate(DT)
			m.wave_time -= DT
			frames += 1
		var extra := 0
		while m.phase == "BATTLE" and not m.enemies.is_empty() and extra < 6000:
			m._simulate(DT)
			extra += 1
		m._check_victory()
		waves.append({
			"wave": m.wave,
			"left": m.enemies.size(),
			"hq": m.buildings[m.hq_cell].hp,
			"outpost": m.buildings[m.outpost_cell].hp,
			"resources": m.resources.duplicate(),
			"frames": frames + extra,
			"phase": m.phase,
		})
		if m.phase != "BATTLE":
			break
	print("--- %s | resources=%s buildings=%d upgrades=%s" % [name, m.resources, m.buildings.size(), m.upgrades])
	for row in waves:
		print("WAVE %d: left=%d hq=%.1f outpost=%.1f resources=%s frames=%d phase=%s"
			% [row.wave, row.left, row.hq, row.outpost, row.resources, row.frames, row.phase])
	return {"waves": waves, "phase": m.phase, "hq": m.buildings[m.hq_cell].hp}

func _run() -> void:
	var none := _run_scenario("no defense", 0, 0, [], 0, 1)
	_check(none.phase == "DEFEAT" and none.waves.size() == 1, "no defense loses the first wave")

	var basic := _run_scenario("wood wall + 4 arrow", 1, 3, [13, 14, 16, 17], 0, 1)
	_check(basic.waves.size() == 5 and basic.phase == "DEFEAT", "basic build survives to wave 5 and loses")
	_check(basic.waves[0].hq > 0.0 and basic.waves[1].hq > 0.0 and basic.waves[2].hq > 0.0, "basic build keeps HQ alive through wave 3")

	var strong := _run_scenario("stone wall tier 3 + 4 arrow, damage 5", 2, 3, [13, 14, 16, 17], 5, 3)
	_check(strong.phase == "VICTORY", "strong build clears all five waves")
	_check(strong.hq > 0.0, "strong build keeps HQ alive")

	print("BALANCE RESULT: %d failure(s)" % failures)
	quit(0 if failures == 0 else 1)
