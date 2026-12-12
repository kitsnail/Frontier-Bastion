extends Node2D
## Frontier Bastion - MVP gameplay, HUD, feedback and polish.

# ------------------------------------------------------------------ constants
const COLS := 40
const ROWS := 30
const TILE := 32
const MAP_SIZE := Vector2(COLS * TILE, ROWS * TILE)
const HUD_H := 104
const SIDEBAR_W := 260.0
const WIN_WAVES := 5
const SAVE_PATH := "user://frontier_save.json"
const TEX_DIR := "res://assets/generated/"

const BUILD_NAMES := ["移动", "木墙", "石墙", "箭塔", "炮塔", "减速塔"]
const BUILD_KINDS := ["", "WALL_WOOD", "WALL_STONE", "ARROW", "CANNON", "SLOW"]
const BUILD_ICONS := ["", "wall_wood", "wall_stone", "tower_arrow", "tower_cannon", "tower_slow"]
const BUILD_COSTS := [{}, {"wood": 12}, {"stone": 16}, {"wood": 25, "metal": 8}, {"stone": 30, "metal": 18}, {"stone": 20, "metal": 22}]

const UPGRADE_IDS := ["wall_tier", "tower_damage", "tower_range", "gather_speed", "outpost_capacity", "repair_speed"]
const UPGRADE_NAMES := ["墙体等级", "塔伤害", "塔射程", "采集速度", "哨站容量", "修复速度"]
const UPGRADE_BASE := {
	"wall_tier": {"stone": 25},
	"tower_damage": {"wood": 20, "metal": 10},
	"tower_range": {"wood": 20, "metal": 10},
	"gather_speed": {"wood": 18, "stone": 10},
	"outpost_capacity": {"stone": 25, "metal": 12},
	"repair_speed": {"wood": 16, "stone": 12},
}
const UPGRADE_MAX := {"wall_tier": 3, "tower_damage": 5, "tower_range": 5, "gather_speed": 5, "outpost_capacity": 5, "repair_speed": 5}

const RES_COLORS := {"wood": Color("#c98a5a"), "stone": Color("#a8a6ad"), "metal": Color("#8fd0e8")}
const RES_ICONS := {"wood": "tree", "stone": "rock", "metal": "metal_ore"}
const RES_NAMES := {"wood": "木材", "stone": "石头", "metal": "金属"}
const RES_SHORT := {"wood": "木", "stone": "石", "metal": "金"}
const KIND_ICONS := {
	"HQ": "hq", "OUTPOST": "outpost", "WALL_WOOD": "wall_wood", "WALL_STONE": "wall_stone",
	"ARROW": "tower_arrow", "CANNON": "tower_cannon", "SLOW": "tower_slow",
}
const ENEMY_ICONS := {"walker": "walker", "fast": "fast", "breaker": "breaker", "boss": "boss"}

# ---------------------------------------------------------------------- state
var rng := RandomNumberGenerator.new()
var font: Font
var tex: Dictionary = {}
var sfx: Dictionary = {}
var audio_pool: Array = []
var audio_idx := 0
var headless := false

var buildings: Dictionary = {}
var nodes: Array = []
var enemies: Array = []
var spawn_queue: Array = []
var projectiles: Array = []
var floaters: Array = []
var particles: Array = []
var flow: Array = []

var resources := {"wood": 90, "stone": 70, "metal": 35}
var upgrades := {"wall_tier": 1, "tower_damage": 0, "tower_range": 0, "gather_speed": 0, "outpost_capacity": 0, "repair_speed": 0}

var player := Vector2(19.5, 16.0)
var cam := player * TILE
var move_target := Vector2(-1, -1)
var hq_cell := Vector2i(20, 15)
var outpost_cell := Vector2i(7, 19)

var phase := "BATTLE"
var day := 1
var wave_time := 60.0
var paused := false
var selected_build := 0
var wave := 0
var victory_reached := false
var shake := 0.0

var hover_cell := Vector2i(-1, -1)
var build_buttons: Array = []
var upgrade_buttons: Array = []
var end_buttons: Array = []
var show_upgrades := true
var show_builds := true
var sidebar_tab := "build"
var sidebar_tabs: Array = []
var toast := ""
var toast_life := 0.0

# ------------------------------------------------------------------- lifecycle
func _ready() -> void:
	rng.randomize()
	var sf := SystemFont.new()
	sf.font_names = ["PingFang SC", "Heiti SC", "Hiragino Sans GB", "Microsoft YaHei", "Arial"]
	font = sf
	headless = DisplayServer.get_name() == "headless"
	_load_textures()
	_init_buildings()
	_init_resources()
	_init_audio()
	_load_game()
	_recompute_flow()
	if phase == "BATTLE" and wave == 0:
		_toast("准备时间 - 先建造防御，第一波随后到来")
	queue_redraw()

func _load_textures() -> void:
	for name in ["terrain", "hq", "outpost", "wall_wood", "wall_stone", "tower_arrow", "tower_cannon",
			"tower_slow", "tree", "rock", "metal_ore", "walker", "fast", "breaker", "boss", "arrow"]:
		var path: String = TEX_DIR + str(name) + ".png"
		var res: Resource = load(path)
		if res != null and res is Texture2D:
			tex[name] = res

func _init_buildings() -> void:
	buildings = {
		hq_cell: {"kind": "HQ", "hp": 1000.0, "max": 1000.0},
		outpost_cell: {"kind": "OUTPOST", "hp": 350.0, "max": 350.0},
	}

func _init_resources() -> void:
	nodes = []
	var kinds := ["wood", "stone", "metal"]
	for i in [Vector2i(5, 9), Vector2i(13, 8), Vector2i(27, 9), Vector2i(32, 12), Vector2i(5, 20), Vector2i(14, 20), Vector2i(28, 20)]:
		nodes.append({"cell": i, "kind": kinds[nodes.size() % 3], "amount": 100})

func _init_audio() -> void:
	if headless:
		return
	sfx["chop"] = _make_cue([[300.0, 0.05], [190.0, 0.05]], 0.5, "noise")
	sfx["mine"] = _make_cue([[520.0, 0.04], [380.0, 0.06]], 0.45, "square")
	sfx["build"] = _make_cue([[260.0, 0.06], [390.0, 0.09]], 0.5, "tone")
	sfx["shoot"] = _make_cue([[720.0, 0.05]], 0.35, "tone")
	sfx["hit"] = _make_cue([[140.0, 0.08], [90.0, 0.09]], 0.55, "noise")
	sfx["upgrade"] = _make_cue([[440.0, 0.06], [660.0, 0.06], [880.0, 0.12]], 0.4, "tone")
	sfx["wave"] = _make_cue([[140.0, 0.25], [110.0, 0.35]], 0.6, "tone")
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		audio_pool.append(p)

func _make_cue(segs: Array, vol: float, kind: String) -> AudioStreamWAV:
	var rate := 22050
	var total := 0.0
	for s in segs:
		total += s[1]
	var n := int(rate * total)
	var data := PackedByteArray()
	data.resize(n * 2)
	var i := 0
	for s in segs:
		var f: float = s[0]
		var count := int(rate * s[1])
		for k in count:
			if i >= n:
				break
			var t := float(k) / rate
			var env := exp(-t * 9.0) * (1.0 - exp(-t * 500.0))
			var v := sin(TAU * f * t)
			if kind == "noise":
				v = rng.randf_range(-1.0, 1.0) * 0.6 + v * 0.4
			elif kind == "square":
				v = signf(v)
			else:
				v += 0.35 * sin(TAU * f * 2.0 * t)
			data.encode_s16(i * 2, int(clampf(v * env * vol, -1.0, 1.0) * 32767.0))
			i += 1
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = rate
	st.stereo = false
	st.data = data
	return st

func _play(name: String, pitch := 1.0) -> void:
	if headless or audio_pool.is_empty() or not sfx.has(name):
		return
	var p: AudioStreamPlayer = audio_pool[audio_idx]
	audio_idx = (audio_idx + 1) % audio_pool.size()
	p.stream = sfx[name]
	p.pitch_scale = pitch
	p.play()

# ------------------------------------------------------------------ main loop
func _process(delta: float) -> void:
	if not paused and phase == "BATTLE":
		wave_time -= delta
		_move_player(delta)
		_simulate(delta)
		if phase == "BATTLE" and wave_time <= 0.0 and (wave < WIN_WAVES or victory_reached):
			_advance_wave()
		if phase == "BATTLE":
			_check_victory()
	_update_particles(delta)
	_update_camera(delta)
	shake = maxf(0.0, shake - delta * 26.0)
	toast_life = maxf(0.0, toast_life - delta)
	queue_redraw()

func _move_player(delta: float) -> void:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	if v != Vector2.ZERO:
		move_target = Vector2(-1, -1)
		player += v.normalized() * delta * 6.0
	elif move_target.x >= 0.0:
		var d := move_target - player
		if d.length() < 0.06:
			move_target = Vector2(-1, -1)
		else:
			player += d.normalized() * minf(d.length(), delta * 6.0)
	player.x = clampf(player.x, 0.5, COLS - 0.5)
	player.y = clampf(player.y, 0.5, ROWS - 0.5)

func _update_camera(delta: float) -> void:
	cam = cam.lerp(player * TILE, minf(1.0, delta * 6.0))

func _simulate(delta: float) -> void:
	if phase == "BATTLE":
		_update_spawns(delta)
		_update_enemies(delta)
		_tower_fire(delta)
	for p in projectiles:
		p.pos += p.vel * delta
		p.life -= delta
		for e in enemies:
			if p.pos.distance_to(e.pos) < 0.38:
				e.hp -= p.damage
				if p.get("slow", 0.0) > 0.0:
					e.slow = 2.0
				p.life = 0.0
				shake = maxf(shake, 2.5)
				_burst(p.pos, Color("#ffd08a"), 5, 3.0)
				break
	projectiles = projectiles.filter(func(p): return p.life > 0.0)
	for e in enemies:
		if e.hp <= 0.0:
			_burst(e.pos, Color("#d85f62"), 12, 5.0)
	enemies = enemies.filter(func(e): return e.hp > 0.0)
	for f in floaters:
		f.life -= delta
		f.pos.y -= delta * 0.45
	floaters = floaters.filter(func(f): return f.life > 0.0)
	if buildings[hq_cell].hp <= 0.0:
		buildings[hq_cell].hp = 0.0
		if phase != "DEFEAT":
			phase = "DEFEAT"
			paused = true
			shake = 12.0
			_toast("总部被摧毁")

func _update_enemies(delta: float) -> void:
	var hq_center := Vector2(hq_cell) + Vector2(0.5, 0.5)
	for e in enemies:
		var cell := Vector2i(floor(e.pos.x), floor(e.pos.y))
		if e.get("slow", 0.0) > 0.0:
			e.slow = e.slow - delta
		var spd: float = e.speed * (0.45 if e.get("slow", 0.0) > 0.0 else 1.0)
		var blocker := _blocking_building(cell)
		if blocker.x >= 0:
			var b: Dictionary = buildings[blocker]
			b.hp -= e.damage * delta
			if rng.randf() < delta * 8.0:
				_burst(Vector2(blocker) + Vector2(0.5, 0.5), Color("#ffb36a"), 3, 2.5)
			if b.hp <= 0.0:
				_destroy_building(blocker)
			continue
		if e.pos.distance_to(hq_center) < 1.1:
			buildings[hq_cell].hp -= e.damage * delta
			if rng.randf() < delta * 6.0:
				_burst(hq_center, Color("#ff8d86"), 4, 3.0)
			continue
		var step := _next_step(cell)
		var dest := hq_center
		if step.x >= 0:
			dest = Vector2(step) + Vector2(0.5, 0.5)
		e.pos += (dest - e.pos).normalized() * spd * delta

## Adjacent building that lies between the cell and the HQ (i.e. blocks the path).
func _blocking_building(cell: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := (cell - hq_cell).length_squared()
	for n in [Vector2i(cell.x + 1, cell.y), Vector2i(cell.x - 1, cell.y), Vector2i(cell.x, cell.y + 1), Vector2i(cell.x, cell.y - 1)]:
		if not buildings.has(n):
			continue
		var b: Dictionary = buildings[n]
		if b.kind == "HQ":
			continue
		var d: int = (n - hq_cell).length_squared()
		if d < best_d:
			best_d = d
			best = n
	return best

## Lowest flow-field neighbour; (-1,-1) when the enemy is fully blocked.
func _next_step(cell: Vector2i) -> Vector2i:
	if cell.x < 0 or cell.y < 0 or cell.x >= COLS or cell.y >= ROWS:
		return Vector2i(-1, -1)
	var here: int = flow[cell.y][cell.x]
	var best := Vector2i(-1, -1)
	var best_v: int = here if here >= 0 else 1 << 30
	for n in [Vector2i(cell.x + 1, cell.y), Vector2i(cell.x - 1, cell.y), Vector2i(cell.x, cell.y + 1), Vector2i(cell.x, cell.y - 1)]:
		if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
			continue
		var v: int = flow[n.y][n.x]
		if v >= 0 and v < best_v:
			best_v = v
			best = n
	return best

func _destroy_building(cell: Vector2i) -> void:
	if not buildings.has(cell):
		return
	var c := Vector2(cell) + Vector2(0.5, 0.5)
	buildings.erase(cell)
	_recompute_flow()
	_burst(c, Color("#ffb36a"), 14, 5.0)
	shake = maxf(shake, 5.0)
	_play("hit")
	_add_float("防线缺口", c, Color("#ff8d86"))

func _spawn_wave(w: int) -> void:
	# Queue the wave so monsters stream out of the left edge instead of all
	# appearing at once. The two teams stay on horizontal lines flanking the axis.
	spawn_queue.clear()
	var delay := 0.0
	for i in 15:
		for team in 2:
			var y := 14.0 if team == 0 else 16.0
			spawn_queue.append({
				"pos": Vector2(0.0, y),
				"kind": _wave_kind(w, i),
				"wave": w,
				"delay": delay,
			})
			delay += 1.0
	if w == WIN_WAVES:
		spawn_queue.append({"pos": Vector2(0.0, 15.0), "kind": "boss", "wave": w, "delay": delay})

func _update_spawns(delta: float) -> void:
	if spawn_queue.is_empty():
		return
	var remaining := []
	for item in spawn_queue:
		item.delay -= delta
		if item.delay <= 0.0:
			_spawn_enemy_at(item.pos, item.kind, item.wave)
		else:
			remaining.append(item)
	spawn_queue = remaining

func _wave_kind(w: int, i: int) -> String:
	var r := rng.randi_range(0, 99)
	if w == 1:
		return "walker"
	if w == 2:
		return "walker" if r < 80 else "fast"
	if w == 3:
		return "walker" if r < 60 else ("fast" if r < 85 else "breaker")
	if w == 4:
		return "walker" if r < 45 else ("fast" if r < 75 else "breaker")
	return "walker" if r < 30 else ("fast" if r < 65 else "breaker")

func _spawn_enemy_at(c: Vector2, kind: String, w: int) -> void:
	var hp := 60.0 + w * 20.0
	if kind == "breaker":
		hp *= 1.4
	elif kind == "fast":
		hp *= 0.8
	elif kind == "boss":
		hp = 600.0 + w * 40.0
	var damage := 1.0 + w * 0.5
	if kind == "boss":
		damage = 8.0 + w * 2.0
	var speed := 0.35 if kind == "walker" else (0.55 if kind == "fast" else 0.25)
	if kind == "boss":
		speed = 0.18
	speed *= 1.0 + (w - 1) * 0.06
	enemies.append({
		"pos": c + Vector2(0.5, 0.5),
		"hp": hp,
		"max": hp,
		"damage": damage,
		"speed": speed,
		"kind": kind,
		"slow": 0.0,
	})

func _tower_fire(delta: float) -> void:
	for cell in buildings:
		var b: Dictionary = buildings[cell]
		if not (b.kind in ["ARROW", "CANNON", "SLOW"]):
			continue
		b.cool = maxf(0.0, float(b.get("cool", 0.0)) - delta)
		if b.cool > 0.0:
			continue
		var origin := Vector2(cell) + Vector2(0.5, 0.5)
		var reach: float = 5.0 + float(upgrades.tower_range)
		var best = null
		var best_d := 1e9
		for e in enemies:
			var d: float = origin.distance_to(e.pos)
			if d < reach and d < best_d:
				best = e
				best_d = d
		if best == null:
			continue
		var dmg: float = 12.0 + float(upgrades.tower_damage) * 4.0
		var slow := 0.0
		if b.kind == "CANNON":
			dmg *= 2.2
			b.cool = 1.1
		elif b.kind == "SLOW":
			dmg *= 0.6
			slow = 2.0
			b.cool = 0.9
		else:
			b.cool = 0.55
		projectiles.append({"pos": origin, "vel": (best.pos - origin).normalized() * 9.0, "damage": dmg, "life": 2.0, "slow": slow})
		_play("shoot", 0.9 + rng.randf() * 0.3)

func _recompute_flow() -> void:
	flow = []
	for y in ROWS:
		var row := []
		for x in COLS:
			row.append(-1)
		flow.append(row)
	flow[hq_cell.y][hq_cell.x] = 0
	var queue: Array = [hq_cell]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for n in [Vector2i(c.x + 1, c.y), Vector2i(c.x - 1, c.y), Vector2i(c.x, c.y + 1), Vector2i(c.x, c.y - 1)]:
			if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
				continue
			if flow[n.y][n.x] >= 0 or buildings.has(n):
				continue
			flow[n.y][n.x] = flow[c.y][c.x] + 1
			queue.append(n)

func _advance_wave() -> void:
	if wave >= WIN_WAVES and not victory_reached:
		return
	wave += 1
	day = wave + 1
	for n in nodes:
		n.amount = 100
	if wave > 1 and buildings.has(outpost_cell) and buildings[outpost_cell].hp > 0.0:
		var bonus: int = 5 + int(upgrades.outpost_capacity) * 3
		resources.metal += bonus
		_add_float("+%d 金属" % bonus, Vector2(outpost_cell) + Vector2(0.5, 0.5), Color("#8fd0e8"))
	_spawn_wave(wave)
	wave_time = 60.0
	var count := 30 + (1 if wave == WIN_WAVES else 0)
	_toast("第 %02d 波 - %d 只怪物" % [wave, count])
	_play("wave")
	shake = 6.0
	_save_game()

func _check_victory() -> void:
	if phase == "BATTLE" and wave >= WIN_WAVES and not victory_reached and enemies.is_empty() and spawn_queue.is_empty():
		phase = "VICTORY"
		paused = true
		victory_reached = true
		_toast("胜利 - 守住 %d 波" % WIN_WAVES)
		_save_game()

# ------------------------------------------------------------------- effects
func _burst(pos: Vector2, color: Color, count: int, speed: float) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var s := speed * (0.4 + rng.randf())
		particles.append({
			"pos": pos, "vel": Vector2(cos(a), sin(a)) * s, "life": 0.4 + rng.randf() * 0.4,
			"max": 0.8, "color": color, "size": 2.0 + rng.randf() * 2.5,
		})
	if particles.size() > 900:
		particles = particles.slice(particles.size() - 900)

func _update_particles(delta: float) -> void:
	for p in particles:
		p.life -= delta
		p.pos += p.vel * delta
		p.vel *= 0.92
	particles = particles.filter(func(p): return p.life > 0.0)

func _add_float(text: String, pos: Vector2, color: Color) -> void:
	floaters.append({"text": text, "pos": pos, "color": color, "life": 1.8})

func _toast(text: String) -> void:
	toast = text
	toast_life = 2.6

# -------------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if phase == "VICTORY" or phase == "DEFEAT":
			if event.keycode == KEY_C and phase == "VICTORY":
				_continue_after_victory()
			elif event.keycode == KEY_R or event.keycode == KEY_N:
				_reset_game()
			elif event.keycode == KEY_F9:
				_load_game()
				_recompute_flow()
				_toast("已读取")
			elif event.keycode == KEY_ESCAPE:
				_save_game()
				get_tree().quit()
			return
		if event.keycode == KEY_SPACE:
			paused = not paused
		elif event.keycode == KEY_ESCAPE:
			_save_game()
			get_tree().quit()
		elif event.keycode == KEY_F5:
			_save_game()
			_toast("已保存")
		elif event.keycode == KEY_F9:
			_load_game()
			_recompute_flow()
			_toast("已读取")
		elif event.keycode == KEY_U:
			show_upgrades = not show_upgrades
		elif event.keycode == KEY_B:
			show_builds = not show_builds
		elif event.keycode == KEY_R:
			_repair_nearest()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_6:
			selected_build = event.keycode - KEY_1
	if event is InputEventMouseMotion:
		hover_cell = _mouse_cell(event.position)
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and selected_build > 0:
			_try_place(hover_cell)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			selected_build = 0
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_on_left_click(event.position)

func _on_left_click(pos: Vector2) -> void:
	if phase == "VICTORY" or phase == "DEFEAT":
		for b in end_buttons:
			if b.rect.has_point(pos):
				_end_action(b.action)
				return
		return
	for t in sidebar_tabs:
		if t.rect.has_point(pos):
			sidebar_tab = t.tab
			return
	for b in upgrade_buttons:
		if b.rect.has_point(pos):
			_buy_upgrade(b.id)
			return
	for b in build_buttons:
		if b.rect.has_point(pos):
			selected_build = b.index
			return
	var vs := _view_size()
	if pos.x >= vs.x - SIDEBAR_W and pos.y >= HUD_H:
		return
	_click_cell(_mouse_cell(pos))

func _end_action(action: String) -> void:
	match action:
		"continue":
			_continue_after_victory()
		"restart":
			_reset_game()
		"load":
			_load_game()
			_recompute_flow()
			_toast("已读取")
		"exit":
			_save_game()
			get_tree().quit()

func _continue_after_victory() -> void:
	if phase != "VICTORY":
		return
	victory_reached = true
	phase = "BATTLE"
	paused = false
	wave_time = 60.0
	toast = ""
	toast_life = 0.0
	_toast("继续防守 - 第 %02d 波" % wave)
	_save_game()

func _reset_game() -> void:
	hq_cell = Vector2i(20, 15)
	outpost_cell = Vector2i(7, 19)
	_init_buildings()
	_init_resources()
	enemies.clear()
	spawn_queue.clear()
	projectiles.clear()
	floaters.clear()
	particles.clear()
	resources = {"wood": 90, "stone": 70, "metal": 35}
	upgrades = {"wall_tier": 1, "tower_damage": 0, "tower_range": 0,
		"gather_speed": 0, "outpost_capacity": 0, "repair_speed": 0}
	player = Vector2(19.5, 16.0)
	cam = player * TILE
	move_target = Vector2(-1, -1)
	phase = "BATTLE"
	day = 1
	wave_time = 60.0
	paused = false
	selected_build = 0
	wave = 0
	victory_reached = false
	shake = 0.0
	toast = ""
	toast_life = 0.0
	hover_cell = Vector2i(-1, -1)
	_recompute_flow()
	_save_game()
	_toast("新游戏开始 - 准备时间 60 秒")

func _click_cell(cell: Vector2i) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= COLS or cell.y >= ROWS:
		return
	for n in nodes:
		if n.cell == cell and n.amount > 0:
			var g: int = mini(n.amount, 5 + upgrades.gather_speed * 2)
			n.amount -= g
			resources[n.kind] += g
			_add_float("+%d %s" % [g, RES_NAMES[n.kind]], Vector2(cell) + Vector2(0.5, 0.4), RES_COLORS[n.kind])
			_burst(Vector2(cell) + Vector2(0.5, 0.5), RES_COLORS[n.kind], 8, 3.5)
			_play("chop" if n.kind == "wood" else "mine")
			return
	if selected_build > 0:
		_try_place(cell)
		return
	if buildings.has(cell):
		_repair(cell)
		return
	move_target = Vector2(cell) + Vector2(0.5, 0.5)

func _can_afford(cost: Dictionary) -> bool:
	for k in cost:
		if resources[k] < cost[k]:
			return false
	return true

func _is_tower(kind: String) -> bool:
	return kind in ["ARROW", "CANNON", "SLOW"]

func _outpost_tower_count() -> int:
	if not buildings.has(outpost_cell) or buildings[outpost_cell].hp <= 0.0:
		return 0
	var count := 0
	for cell in buildings:
		if not _is_tower(buildings[cell].kind):
			continue
		if absi(cell.x - outpost_cell.x) <= 3 and absi(cell.y - outpost_cell.y) <= 3:
			count += 1
	return count

func _outpost_slot_full(cell: Vector2i) -> bool:
	if not _is_tower(BUILD_KINDS[selected_build]):
		return false
	var capacity: int = 2 + int(upgrades.outpost_capacity)
	var outpost_alive: bool = buildings.has(outpost_cell) and buildings[outpost_cell].hp > 0.0
	var near_outpost: bool = outpost_alive and absi(cell.x - outpost_cell.x) <= 3 and absi(cell.y - outpost_cell.y) <= 3
	return near_outpost and _outpost_tower_count() >= capacity

func _try_place(cell: Vector2i) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= COLS or cell.y >= ROWS:
		return
	if buildings.has(cell):
		return
	for n in nodes:
		if n.cell == cell:
			return
	var kind: String = BUILD_KINDS[selected_build]
	var cost: Dictionary = BUILD_COSTS[selected_build]
	if _is_tower(kind) and _outpost_slot_full(cell):
		_toast("哨站塔位已满")
		return
	if not _can_afford(cost):
		_toast("资源不足")
		return
	for k in cost:
		resources[k] -= cost[k]
	var hp := 100.0
	if kind == "WALL_WOOD":
		hp = 150.0 + (upgrades.wall_tier - 1) * 60.0
	elif kind == "WALL_STONE":
		hp = 220.0 + (upgrades.wall_tier - 1) * 90.0
	elif kind == "CANNON":
		hp = 120.0
	buildings[cell] = {"kind": kind, "hp": hp, "max": hp, "cool": 0.0}
	_recompute_flow()
	_add_float("建造完成", Vector2(cell) + Vector2(0.5, 0.4), Color("#9fe3b1"))
	_burst(Vector2(cell) + Vector2(0.5, 0.5), Color("#c9b48a"), 8, 3.0)
	_play("build")

func _repair(cell: Vector2i) -> void:
	var b: Dictionary = buildings[cell]
	if b.hp >= b.max:
		_add_float("完好无损", Vector2(cell) + Vector2(0.5, 0.4), Color("#9a8fc0"))
		return
	if resources.stone < 10:
		_toast("需要石头修复")
		return
	resources.stone -= 10
	var heal: float = 40.0 + float(upgrades.repair_speed) * 25.0
	b.hp = minf(b.max, b.hp + heal)
	_add_float("+%d 修复" % int(heal), Vector2(cell) + Vector2(0.5, 0.4), Color("#9fe3b1"))
	_burst(Vector2(cell) + Vector2(0.5, 0.5), Color("#9fe3b1"), 5, 2.5)
	_play("build", 1.2)

func _repair_nearest() -> void:
	var best := Vector2i(-1, -1)
	var best_d := 1e9
	for cell in buildings:
		var b: Dictionary = buildings[cell]
		if b.hp >= b.max:
			continue
		var d: float = Vector2(cell).distance_squared_to(player)
		if d < best_d:
			best_d = d
			best = cell
	if best.x >= 0:
		_repair(best)
	else:
		_toast("没有可修复的建筑")

func _upgrade_cost(id: String) -> Dictionary:
	var out := {}
	var level: int = int(upgrades[id]) + 1
	for k in UPGRADE_BASE[id]:
		out[k] = int(UPGRADE_BASE[id][k] * level)
	return out

func _buy_upgrade(id: String) -> void:
	var label: String = UPGRADE_NAMES[UPGRADE_IDS.find(id)]
	if upgrades[id] >= UPGRADE_MAX[id]:
		_toast("%s 已满级" % label)
		return
	var cost := _upgrade_cost(id)
	if not _can_afford(cost):
		_toast("资源不足")
		return
	for k in cost:
		resources[k] -= cost[k]
	upgrades[id] += 1
	_play("upgrade")
	shake = maxf(shake, 4.0)
	_add_float("%s 等级%d" % [label, upgrades[id]], Vector2(hq_cell) + Vector2(0.5, -0.3), Color("#ffe39a"))
	_burst(Vector2(hq_cell) + Vector2(0.5, 0.5), Color("#ffe39a"), 16, 6.0)

# --------------------------------------------------------------- coordinates
func _view_size() -> Vector2:
	return get_viewport_rect().size

func _world_offset() -> Vector2:
	var vs := _view_size()
	var map_w := vs.x - SIDEBAR_W
	var vc := Vector2(map_w * 0.5, HUD_H + (vs.y - HUD_H) * 0.5)
	var c := cam
	if MAP_SIZE.x <= map_w:
		c.x = MAP_SIZE.x * 0.5
	else:
		c.x = clampf(c.x, vc.x, MAP_SIZE.x - map_w + vc.x)
	var half_h := (vs.y - HUD_H) * 0.5
	if MAP_SIZE.y <= vs.y - HUD_H:
		c.y = MAP_SIZE.y * 0.5
	else:
		c.y = clampf(c.y, half_h, MAP_SIZE.y - half_h)
	var sh := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * shake
	return Vector2(vc.x - c.x, vc.y - c.y) + sh

func _mouse_cell(pos: Vector2) -> Vector2i:
	var world := pos - _world_offset()
	return Vector2i(floor(world.x / TILE), floor(world.y / TILE))

func _center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)

# ------------------------------------------------------------------- drawing
func _blit(name: String, rect: Rect2, tint := Color.WHITE) -> void:
	if tex.has(name):
		draw_texture_rect(tex[name], rect, false, tint)
	else:
		draw_rect(rect, tint)

func _draw() -> void:
	var off := _world_offset()
	_draw_terrain(off)
	_draw_nodes(off)
	_draw_buildings(off)
	_draw_placement(off)
	_draw_enemies(off)
	_draw_projectiles(off)
	_draw_particles(off)
	_draw_player(off)
	_draw_floaters(off)
	var vs := _view_size()
	draw_rect(Rect2(0, HUD_H, vs.x, vs.y - HUD_H), Color(0.95, 0.78, 0.45, 0.07))
	_draw_hud()
	_draw_overlays()

func _draw_terrain(off: Vector2) -> void:
	var vs := _view_size()
	draw_rect(Rect2(off, MAP_SIZE), Color("#3d5a33"))
	var x0 := maxi(0, int(floor((0.0 - off.x) / TILE)) - 1)
	var x1 := mini(COLS - 1, int(ceil((vs.x - off.x) / TILE)) + 1)
	var y0 := maxi(0, int(floor((HUD_H - off.y) / TILE)) - 1)
	var y1 := mini(ROWS - 1, int(ceil((vs.y - off.y) / TILE)) + 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var h := ((x * 73856093) ^ (y * 19349663)) & 7
			var tint := Color(1, 1, 1).lerp(Color(0.92, 0.98, 0.9), h / 14.0)
			_blit("terrain", Rect2(off + Vector2(x, y) * TILE, Vector2(TILE, TILE)), tint)
	for x in range(x0, x1 + 1):
		if x % 10 == 0:
			draw_line(Vector2(off.x + x * TILE, off.y), Vector2(off.x + x * TILE, off.y + MAP_SIZE.y), Color(1, 1, 1, 0.05), 1.0)
	for y in range(y0, y1 + 1):
		if y % 10 == 0:
			draw_line(Vector2(off.x, off.y + y * TILE), Vector2(off.x + MAP_SIZE.x, off.y + y * TILE), Color(1, 1, 1, 0.05), 1.0)
	draw_rect(Rect2(off, MAP_SIZE), Color("#1b2a1a"), false, 3.0)

func _draw_nodes(off: Vector2) -> void:
	for n in nodes:
		var p := off + _center(n.cell) * TILE
		draw_circle(p + Vector2(1, 3), 14.0, Color(0, 0, 0, 0.18))
		_blit(RES_ICONS[n.kind], Rect2(p - Vector2(16, 16), Vector2(32, 32)))
		var label := "%s %d" % [RES_NAMES[n.kind], n.amount]
		var w := 56.0
		draw_rect(Rect2(p.x - w * 0.5, p.y + 17, w, 14), Color(0, 0, 0, 0.55))
		draw_string(font, Vector2(p.x - w * 0.5, p.y + 28), label, HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color(1, 1, 1, 0.9))
		if n.amount > 0:
			var frac := float(n.amount) / 100.0
			draw_rect(Rect2(p.x - 14, p.y - 20, 28, 4), Color(0, 0, 0, 0.45))
			draw_rect(Rect2(p.x - 14, p.y - 20, 28 * frac, 4), RES_COLORS[n.kind])

func _draw_buildings(off: Vector2) -> void:
	for cell in buildings:
		var b: Dictionary = buildings[cell]
		var p := off + _center(cell) * TILE
		var size := 40.0 if b.kind == "HQ" else (34.0 if b.kind == "OUTPOST" else 30.0)
		if b.kind == "HQ":
			draw_arc(p, 25.0, 0.0, TAU, 32, Color(0.95, 0.82, 0.45, 0.28), 3.0)
		draw_circle(p + Vector2(2, 4), size * 0.42, Color(0, 0, 0, 0.22))
		_blit(KIND_ICONS.get(b.kind, "wall_wood"), Rect2(p - Vector2(size, size) * 0.5, Vector2(size, size)))
		if b.kind == "HQ" or b.kind == "OUTPOST":
			var name_cn := "总部" if b.kind == "HQ" else "哨站"
			draw_rect(Rect2(p.x - 24, p.y + size * 0.5 + 1, 48, 14), Color(0, 0, 0, 0.55))
			draw_string(font, Vector2(p.x - 24, p.y + size * 0.5 + 12), name_cn, HORIZONTAL_ALIGNMENT_CENTER, 48, 10, Color(1, 1, 1, 0.9))
		if b.hp < b.max:
			var frac: float = clampf(b.hp / b.max, 0.0, 1.0)
			draw_rect(Rect2(p.x - 14, p.y - size * 0.5 - 8, 28, 4), Color(0, 0, 0, 0.5))
			draw_rect(Rect2(p.x - 14, p.y - size * 0.5 - 8, 28 * frac, 4), Color("#6fd2a8").lerp(Color("#e0708a"), 1.0 - frac))

func _draw_placement(off: Vector2) -> void:
	if selected_build <= 0 or hover_cell.x < 0 or hover_cell.x >= COLS or hover_cell.y < 0 or hover_cell.y >= ROWS:
		return
	var p := off + _center(hover_cell) * TILE
	var ok := not buildings.has(hover_cell) and _can_afford(BUILD_COSTS[selected_build])
	for n in nodes:
		if n.cell == hover_cell:
			ok = false
	if _outpost_slot_full(hover_cell):
		ok = false
	var tint := Color(0.6, 1.0, 0.7, 0.55) if ok else Color(1.0, 0.5, 0.5, 0.55)
	draw_rect(Rect2(off + Vector2(hover_cell) * TILE, Vector2(TILE, TILE)), Color(0, 0, 0, 0.25))
	_blit(BUILD_ICONS[selected_build], Rect2(p - Vector2(16, 16), Vector2(32, 32)), tint)
	draw_rect(Rect2(off + Vector2(hover_cell) * TILE, Vector2(TILE, TILE)), tint, false, 2.0)

func _draw_enemies(off: Vector2) -> void:
	for e in enemies:
		var p: Vector2 = off + e.pos * TILE
		var r := 11.0 if e.kind == "breaker" else (8.5 if e.kind == "fast" else 10.0)
		if e.kind == "boss":
			r = 18.0
		draw_circle(p + Vector2(1, 3), r, Color(0, 0, 0, 0.22))
		var tint := Color(1, 1, 1)
		if e.get("slow", 0.0) > 0.0:
			tint = Color("#9fd4ff")
		_blit(ENEMY_ICONS[e.kind], Rect2(p - Vector2(r + 3, r + 3), Vector2((r + 3) * 2, (r + 3) * 2)), tint)
		if e.hp < e.max:
			var frac: float = clampf(e.hp / e.max, 0.0, 1.0)
			var bar_w := 34.0 if e.kind == "boss" else 22.0
			draw_rect(Rect2(p.x - bar_w * 0.5, p.y - r - 8, bar_w, 3), Color(0, 0, 0, 0.5))
			draw_rect(Rect2(p.x - bar_w * 0.5, p.y - r - 8, bar_w * frac, 3), Color("#e0708a"))

func _draw_projectiles(off: Vector2) -> void:
	for p in projectiles:
		var world: Vector2 = off + p.pos * TILE
		draw_set_transform(world, p.vel.angle(), Vector2.ONE)
		if tex.has("arrow"):
			draw_texture_rect(tex["arrow"], Rect2(-7, -7, 14, 14), false, Color.WHITE if p.get("slow", 0.0) <= 0.0 else Color("#9fd4ff"))
		else:
			draw_circle(Vector2.ZERO, 3.0, Color("#ffe69b"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_particles(off: Vector2) -> void:
	for p in particles:
		var a: float = clampf(p.life / p.max, 0.0, 1.0)
		var c: Color = p.color
		c.a = a
		draw_circle(off + p.pos * TILE, p.size * a, c)

func _draw_player(off: Vector2) -> void:
	var p := off + player * TILE
	draw_circle(p + Vector2(1, 4), 11.0, Color(0, 0, 0, 0.28))
	draw_circle(p, 10.0, Color("#f4d38b"))
	draw_arc(p, 10.0, 0.0, TAU, 24, Color("#5a4a2a"), 2.0)
	draw_circle(p + Vector2(0, -2), 3.0, Color("#3a2f1c"))
	if move_target.x >= 0.0:
		var t := off + move_target * TILE
		draw_arc(t, 7.0, 0.0, TAU, 20, Color(1, 1, 1, 0.35), 2.0)

func _draw_floaters(off: Vector2) -> void:
	for f in floaters:
		var a: float = clampf(f.life / 1.8, 0.0, 1.0)
		var c: Color = f.color
		c.a = a
		var p: Vector2 = off + f.pos * TILE
		draw_string(font, Vector2(p.x - 80, p.y), f.text, HORIZONTAL_ALIGNMENT_CENTER, 160, 13, c)

# ----------------------------------------------------------------------- HUD
func _chip(pos: Vector2, size: Vector2, bg: Color) -> void:
	draw_rect(Rect2(pos, size), bg)
	draw_rect(Rect2(pos, size), Color(1, 1, 1, 0.08), false, 1.0)

func _draw_hud() -> void:
	var vs := _view_size()
	build_buttons.clear()
	upgrade_buttons.clear()
	draw_rect(Rect2(0, 0, vs.x, HUD_H), Color("#171329"))
	draw_rect(Rect2(0, HUD_H - 2, vs.x, 2), Color("#4a3f7a"))

	# Right sidebar: build palette and upgrades live outside the map.
	var sx := vs.x - SIDEBAR_W
	draw_rect(Rect2(sx, HUD_H, SIDEBAR_W, vs.y - HUD_H), Color("#171329"))
	draw_rect(Rect2(sx, HUD_H, 2, vs.y - HUD_H), Color("#4a3f7a"))

	sidebar_tabs.clear()
	var tw := 116.0
	var th := 26.0
	var ty := HUD_H + 12.0
	for i in 2:
		var tab: String = "build" if i == 0 else "upgrade"
		var r := Rect2(sx + 10 + i * (tw + 8), ty, tw, th)
		sidebar_tabs.append({"rect": r, "tab": tab})
		var sel := sidebar_tab == tab
		draw_rect(r, Color("#332a55") if sel else Color("#211c33"))
		draw_rect(r, Color("#8f7cf0") if sel else Color(1, 1, 1, 0.12), false, 2.0)
		draw_string(font, r.position + Vector2(10, 18), "建造" if tab == "build" else "升级", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f2ecff"))

	var x := 16.0
	for key in ["wood", "stone", "metal"]:
		_chip(Vector2(x, 14), Vector2(150, 44), Color("#221c38"))
		draw_rect(Rect2(x, 14, 4, 44), RES_COLORS[key])
		_blit(RES_ICONS[key], Rect2(x + 10, 22, 28, 28))
		draw_string(font, Vector2(x + 46, 30), RES_NAMES[key], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#9a8fc0"))
		draw_string(font, Vector2(x + 46, 52), str(resources[key]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#f2ecff"))
		x += 158

	var cx := vs.x * 0.5
	var wave_title := "第 %02d 天 · 准备阶段" % day
	if wave > 0:
		wave_title = "第 %02d 天 · 第 %02d 波" % [day, wave]
	draw_string(font, Vector2(cx - 130, 34), wave_title, HORIZONTAL_ALIGNMENT_CENTER, 260, 24, Color("#f4d38b"))
	var timer_label := "准备时间" if wave == 0 else ("下一波" if wave < WIN_WAVES or victory_reached else "本波进行中")
	draw_string(font, Vector2(cx - 130, 54), timer_label, HORIZONTAL_ALIGNMENT_CENTER, 260, 13, Color("#6fd2a8"))
	var frac: float = clampf(wave_time / 60.0, 0.0, 1.0)
	draw_rect(Rect2(cx - 130, 62, 260, 8), Color("#2a2342"))
	draw_rect(Rect2(cx - 130, 62, 260 * frac, 8), Color("#6fd2a8"))
	draw_string(font, Vector2(cx - 130, 88), "%0.0fs" % maxf(wave_time, 0.0), HORIZONTAL_ALIGNMENT_CENTER, 260, 12, Color("#9a8fc0"))

	var rx := vs.x - 300.0
	draw_string(font, Vector2(rx, 34), "怪物 %d" % enemies.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#ffb45b"))
	var hq: Dictionary = buildings[hq_cell]
	var hf: float = clampf(hq.hp / hq.max, 0.0, 1.0)
	draw_rect(Rect2(rx, 62, 220, 10), Color("#2a2342"))
	draw_rect(Rect2(rx, 62, 220 * hf, 10), Color("#6fd2a8").lerp(Color("#e0708a"), 1.0 - hf))
	draw_string(font, Vector2(rx, 88), "总部 %d/%d" % [int(hq.hp), int(hq.max)], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
	if paused and phase != "VICTORY" and phase != "DEFEAT":
		draw_string(font, Vector2(rx + 234, 34), "暂停", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffe3ad"))

	var bw := 240.0
	var bh := 44.0
	var by := HUD_H + 48.0
	if sidebar_tab == "build":
		if show_builds:
			for i in BUILD_NAMES.size():
				var r := Rect2(sx + 10, by + i * (bh + 6), bw, bh)
				build_buttons.append({"rect": r, "index": i})
				var sel := selected_build == i
				draw_rect(r, Color("#332a55") if sel else Color("#211c33"))
				draw_rect(r, Color("#8f7cf0") if sel else Color(1, 1, 1, 0.12), false, 2.0)
				if i > 0:
					_blit(BUILD_ICONS[i], Rect2(r.position + Vector2(8, 6), Vector2(32, 32)))
				else:
					draw_string(font, r.position + Vector2(12, 30), "WASD", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#9a8fc0"))
				draw_string(font, r.position + Vector2(48, 20), "[%d] %s" % [i + 1, BUILD_NAMES[i]], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f2ecff"))
				var cost_txt := ""
				for k in BUILD_COSTS[i]:
					cost_txt += "%d %s " % [BUILD_COSTS[i][k], RES_SHORT[k]]
				if cost_txt == "":
					cost_txt = "免费"
				var afford := _can_afford(BUILD_COSTS[i])
				draw_string(font, r.position + Vector2(48, 38), cost_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#9a8fc0") if afford else Color("#e0708a"))
		else:
			draw_string(font, Vector2(sx + 10, by + 10), "建造栏已隐藏 (B)", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#9a8fc0"))
	elif sidebar_tab == "upgrade":
		if show_upgrades:
			for i in UPGRADE_IDS.size():
				var id: String = UPGRADE_IDS[i]
				var r := Rect2(sx + 10, by + i * 39, bw, 34)
				upgrade_buttons.append({"rect": r, "id": id})
				var maxed: bool = upgrades[id] >= UPGRADE_MAX[id]
				var afford := _can_afford(_upgrade_cost(id)) and not maxed
				draw_rect(r, Color("#2a2342") if afford else Color("#1e1a30"))
				draw_rect(r, Color("#6fd2a8") if afford else Color(1, 1, 1, 0.08), false, 1.0)
				draw_string(font, r.position + Vector2(10, 14), UPGRADE_NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f2ecff"))
				var info := "等级 %d/%d" % [upgrades[id], UPGRADE_MAX[id]]
				if not maxed:
					var parts := []
					var cost := _upgrade_cost(id)
					for k in cost:
						parts.append("%d %s" % [cost[k], RES_SHORT[k]])
					info += "   " + " ".join(parts)
				draw_string(font, r.position + Vector2(10, 28), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#9a8fc0") if afford else Color("#e0708a"))
		else:
			draw_string(font, Vector2(sx + 10, by + 10), "升级面板已隐藏 (U)", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#9a8fc0"))

func _draw_end_screen(vs: Vector2, title: String, subtitle: String, color: Color) -> void:
	end_buttons = []
	draw_rect(Rect2(0, 0, vs.x, vs.y), Color(0.05, 0.02, 0.06, 0.55))
	var cx := vs.x * 0.5
	var panel := Rect2(cx - 320, vs.y * 0.5 - 80, 640, 200)
	draw_rect(panel, Color(0.05, 0.02, 0.06, 0.72))
	draw_rect(panel, Color(1, 1, 1, 0.08), false, 1.0)
	draw_string(font, Vector2(cx - 300, vs.y * 0.5 - 50), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 44, color)
	draw_string(font, Vector2(cx - 300, vs.y * 0.5 - 10), subtitle, HORIZONTAL_ALIGNMENT_CENTER, 600, 18, Color("#f2ecff"))
	var hq: Dictionary = buildings[hq_cell]
	var stats := "第 %d 天 · 第 %d 波  |  总部 %d/%d" % [day, wave, int(hq.hp), int(hq.max)]
	draw_string(font, Vector2(cx - 300, vs.y * 0.5 + 24), stats, HORIZONTAL_ALIGNMENT_CENTER, 600, 16, Color("#9a8fc0"))
	var res := "木材 %d   石头 %d   金属 %d" % [resources.wood, resources.stone, resources.metal]
	draw_string(font, Vector2(cx - 300, vs.y * 0.5 + 50), res, HORIZONTAL_ALIGNMENT_CENTER, 600, 16, Color("#9a8fc0"))

	var actions: Array = []
	if phase == "VICTORY":
		actions = [["continue", "继续防守"], ["restart", "重新开始"], ["load", "读取存档"], ["exit", "退出游戏"]]
	else:
		actions = [["restart", "重新开始"], ["load", "读取存档"], ["exit", "退出游戏"]]
	var bw := 130.0
	var bh := 32.0
	var gap := 10.0
	var total_w := actions.size() * bw + (actions.size() - 1) * gap
	var bx := cx - total_w * 0.5
	var by := vs.y * 0.5 + 80.0
	for i in actions.size():
		var r := Rect2(bx + i * (bw + gap), by, bw, bh)
		end_buttons.append({"rect": r, "action": actions[i][0]})
		draw_rect(r, Color("#2a2342"))
		draw_rect(r, Color("#8f7cf0"), false, 1.5)
		draw_string(font, Vector2(r.position.x, r.position.y + 21), actions[i][1],
			HORIZONTAL_ALIGNMENT_CENTER, bw, 14, Color("#f2ecff"))

func _draw_overlays() -> void:
	var vs := _view_size()
	if toast_life > 0.0:
		var a: float = clampf(toast_life, 0.0, 1.0)
		var c := Color("#ffd08a")
		c.a = a
		draw_string(font, Vector2(vs.x * 0.5 - 300, HUD_H + 60), toast, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, c)
	if phase == "DEFEAT":
		_draw_end_screen(vs, "总部被摧毁", "第 %d 波" % wave, Color("#ff8d86"))
	elif phase == "VICTORY":
		_draw_end_screen(vs, "胜利", "守住 %d 波" % WIN_WAVES, Color("#ffe39a"))
	elif paused:
		draw_rect(Rect2(0, 0, vs.x, vs.y), Color(0.04, 0.03, 0.09, 0.45))
		draw_string(font, Vector2(vs.x * 0.5 - 300, vs.y * 0.5), "暂停", HORIZONTAL_ALIGNMENT_CENTER, 600, 40, Color("#ffe3ad"))

# ------------------------------------------------------------------ save/load
func _save_game() -> void:
	var data := {
		"version": 2,
		"player": {"x": player.x, "y": player.y},
		"outpost_cell": {"x": outpost_cell.x, "y": outpost_cell.y},
		"wave": wave,
		"victory_reached": victory_reached,
		"paused": paused,
		"resources": resources,
		"upgrades": upgrades,
		"day": day,
		"phase": phase,
		"wave_time": wave_time,
		"spawn_queue": [],
		"nodes": [],
		"buildings": [],
	}
	for item in spawn_queue:
		data.spawn_queue.append({"x": item.pos.x, "y": item.pos.y, "kind": item.kind,
			"wave": item.wave, "delay": item.delay})
	for n in nodes:
		data.nodes.append({"x": n.cell.x, "y": n.cell.y, "kind": n.kind, "amount": n.amount})
	for c in buildings:
		data.buildings.append({"x": c.x, "y": c.y, "data": buildings[c]})
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func _safe_int(v: Variant, fallback: int) -> int:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_STRING or typeof(v) == TYPE_BOOL:
		return int(v)
	return fallback

func _safe_float(v: Variant, fallback: float) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_STRING or typeof(v) == TYPE_BOOL:
		return float(v)
	return fallback

func _safe_bool(v: Variant, fallback: bool) -> bool:
	if typeof(v) == TYPE_BOOL:
		return v
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return v != 0
	if typeof(v) == TYPE_STRING:
		return v.to_lower() == "true"
	return fallback

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var ver = _safe_int(parsed.get("version", 0), 0)
	if ver != 1 and ver != 2:
		return
	var p = parsed.get("player", {})
	if typeof(p) == TYPE_DICTIONARY:
		player = Vector2(_safe_float(p.get("x", player.x), player.x),
			_safe_float(p.get("y", player.y), player.y))
	wave = _safe_int(parsed.get("wave", wave), wave)
	paused = _safe_bool(parsed.get("paused", paused), paused)
	if ver == 1 and (not parsed.has("outpost_cell") or typeof(parsed.get("outpost_cell", {})) != TYPE_DICTIONARY):
		outpost_cell = Vector2i(7, 19)
	var oc = parsed.get("outpost_cell", {})
	if typeof(oc) == TYPE_DICTIONARY:
		outpost_cell = Vector2i(_safe_int(oc.get("x", outpost_cell.x), outpost_cell.x),
			_safe_int(oc.get("y", outpost_cell.y), outpost_cell.y))
	if ver == 1 and outpost_cell == Vector2i(7, 23):
		outpost_cell = Vector2i(7, 19)
	var r = parsed.get("resources", resources)
	if typeof(r) == TYPE_DICTIONARY:
		for k in ["wood", "stone", "metal"]:
			resources[k] = _safe_int(r.get(k, resources[k]), resources[k])
	else:
		resources = {"wood": 90, "stone": 70, "metal": 35}
	var u = parsed.get("upgrades", upgrades)
	if typeof(u) == TYPE_DICTIONARY:
		for id in UPGRADE_IDS:
			upgrades[id] = _safe_int(u.get(id, upgrades[id]), upgrades[id])
	else:
		upgrades = {"wall_tier": 1, "tower_damage": 0, "tower_range": 0,
			"gather_speed": 0, "outpost_capacity": 0, "repair_speed": 0}
	day = _safe_int(parsed.get("day", wave + 1), wave + 1)
	var ph = parsed.get("phase", phase)
	if typeof(ph) == TYPE_STRING and (ph == "BATTLE" or ph == "DEFEAT" or ph == "VICTORY" or ph == "DAY" or ph == "NIGHT"):
		if ph == "DAY" or ph == "NIGHT":
			phase = "BATTLE"
		else:
			phase = ph
	if parsed.has("victory_reached"):
		victory_reached = _safe_bool(parsed.get("victory_reached", false), false)
	else:
		victory_reached = (phase == "VICTORY")
	wave_time = _safe_float(parsed.get("wave_time", parsed.get("phase_time", wave_time)), wave_time)
	var sq = parsed.get("spawn_queue", [])
	if parsed.has("spawn_queue") and typeof(sq) == TYPE_ARRAY:
		spawn_queue = []
		for item in sq:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			spawn_queue.append({
				"pos": Vector2(_safe_float(item.get("x", 0.0), 0.0), _safe_float(item.get("y", 0.0), 0.0)),
				"kind": str(item.get("kind", "walker")),
				"wave": _safe_int(item.get("wave", wave), wave),
				"delay": _safe_float(item.get("delay", 0.0), 0.0),
			})
	else:
		spawn_queue.clear()
	var nd = parsed.get("nodes", [])
	if parsed.has("nodes") and typeof(nd) == TYPE_ARRAY:
		nodes = []
		for item in nd:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var kind := str(item.get("kind", ""))
			if kind not in ["wood", "stone", "metal"]:
				kind = "wood"
			nodes.append({
				"cell": Vector2i(_safe_int(item.get("x", 0), 0), _safe_int(item.get("y", 0), 0)),
				"kind": kind,
				"amount": _safe_int(item.get("amount", 0), 0),
			})
	else:
		_init_resources()
	var bl = parsed.get("buildings", [])
	if parsed.has("buildings") and typeof(bl) == TYPE_ARRAY:
		buildings.clear()
		for item in bl:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var data_item = item.get("data", {})
			if typeof(data_item) != TYPE_DICTIONARY:
				continue
			var bd: Dictionary = data_item
			buildings[Vector2i(_safe_int(item.get("x", 0), 0), _safe_int(item.get("y", 0), 0))] = {
				"kind": str(bd.get("kind", "")),
				"hp": _safe_float(bd.get("hp", 0.0), 0.0),
				"max": _safe_float(bd.get("max", 0.0), 0.0),
				"cool": _safe_float(bd.get("cool", 0.0), 0.0),
			}
	else:
		_init_buildings()
	if ver == 1:
		var old_outpost := Vector2i(7, 23)
		if buildings.has(old_outpost):
			var old_data: Dictionary = buildings[old_outpost]
			if buildings.has(outpost_cell) and buildings[outpost_cell].kind == "OUTPOST" and buildings[outpost_cell].hp > 0.0:
				buildings.erase(old_outpost)
			elif not buildings.has(outpost_cell):
				buildings[outpost_cell] = old_data
				buildings.erase(old_outpost)
			else:
				var previous_outpost := outpost_cell
				var moved := false
				for candidate in [Vector2i(6, 19), Vector2i(8, 19), Vector2i(7, 18), Vector2i(7, 20),
					Vector2i(5, 19), Vector2i(9, 19), Vector2i(6, 18), Vector2i(8, 18),
					Vector2i(6, 20), Vector2i(8, 20)]:
					if not buildings.has(candidate):
						buildings[candidate] = old_data
						outpost_cell = candidate
						moved = true
						break
				if not moved:
					buildings[outpost_cell] = old_data
				if moved and buildings.has(previous_outpost) and buildings[previous_outpost].kind == "OUTPOST" and buildings[previous_outpost].hp <= 0.0:
					buildings.erase(previous_outpost)
				buildings.erase(old_outpost)
	if not buildings.has(hq_cell) or buildings[hq_cell].kind != "HQ" or buildings[hq_cell].max <= 0.0:
		buildings[hq_cell] = {"kind": "HQ", "hp": 1000.0, "max": 1000.0}
	cam = player * TILE
	move_target = Vector2(-1, -1)
	enemies.clear()
	projectiles.clear()
	floaters.clear()
	particles.clear()
	shake = 0.0
	toast = ""
	toast_life = 0.0
