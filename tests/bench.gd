extends SceneTree
## Headless simulation benchmark: 300 enemies, 600 frames.
## Run: godot --headless --path . --script res://tests/bench.gd

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var m: Variant = load("res://scripts/main.gd").new()
	root.add_child(m)
	m.enemies.clear()
	m.spawn_queue.clear()
	m.buildings[m.hq_cell] = {"kind": "HQ", "hp": 1.0e9, "max": 1.0e9}
	for i in 300:
		m.enemies.append({
			"pos": Vector2(0.5 + float(i % 40), 14.5 + float(i % 2)),
			"hp": 100.0, "max": 100.0, "damage": 1.0, "speed": 0.35,
			"kind": "walker", "slow": 0.0,
		})
	var frames := 600
	var start := Time.get_ticks_usec()
	for i in frames:
		m._simulate(1.0 / 60.0)
	var elapsed := (Time.get_ticks_usec() - start) / 1000000.0
	print("BENCH: %d enemies, %d frames, %.3f s, %.2f ms/frame" % [m.enemies.size(), frames, elapsed, elapsed * 1000.0 / frames])
	quit(0)
