extends Node2D

const COLS := 40
const ROWS := 30
const TILE := 32
const MAP_SIZE := Vector2(COLS * TILE, ROWS * TILE)
const HUD_H := 96
var rng := RandomNumberGenerator.new()
var grid: Array = []
var buildings: Dictionary = {}
var resources := {"wood": 90, "stone": 70, "metal": 35}
var upgrades := {"wall_tier": 1, "tower_damage": 0, "tower_range": 0, "gather_speed": 0, "outpost_capacity": 0, "repair_speed": 0}
var nodes: Array = []
var enemies: Array = []
var projectiles: Array = []
var floaters: Array = []
var player := Vector2(19.5, 16.0)
var hq_cell := Vector2i(20, 15)
var outpost_cell := Vector2i(7, 23)
var phase := "DAY"
var day := 1
var phase_time := 30.0
var paused := false
var selected_build := 1
var target := Vector2(-1, -1)
var wave := 0
var shake := 0.0
var font: Font

func _ready() -> void:
 rng.randomize(); font = ThemeDB.fallback_font
 _init_grid(); _init_buildings(); _init_resources(); _load_game()
 queue_redraw()

func _init_grid() -> void:
 grid.clear()
 for y in ROWS:
  var row := []
  for x in COLS: row.append(0)
  grid.append(row)

func _init_buildings() -> void:
 buildings[hq_cell] = {"kind":"HQ", "hp":1000.0, "max":1000.0}
 buildings[outpost_cell] = {"kind":"OUTPOST", "hp":350.0, "max":350.0}

func _init_resources() -> void:
 nodes.clear()
 for p in [Vector2i(5,5),Vector2i(11,8),Vector2i(31,6),Vector2i(35,20),Vector2i(5,24),Vector2i(14,25),Vector2i(28,24)]:
  var kind = ["wood","stone","metal"][nodes.size() % 3]
  nodes.append({"cell":p,"kind":kind,"amount":100})

func _process(delta: float) -> void:
 if not paused:
  phase_time -= delta; _simulate(delta)
  if phase_time <= 0.0: _switch_phase()
 queue_redraw()

func _simulate(delta: float) -> void:
 if phase == "NIGHT":
  if enemies.size() < 8 + day * 3 and rng.randf() < delta * 0.7: _spawn_enemy()
  for e in enemies:
   var pos: Vector2 = e.pos
   var d := pos.distance_to(Vector2(hq_cell) + Vector2(0.5,0.5))
   if d < 1.15:
    buildings[hq_cell].hp -= e.damage * delta
   else:
    var dir := (Vector2(hq_cell)+Vector2(0.5,0.5)-pos).normalized()
    e.pos += dir * e.speed * delta
  _tower_fire(delta)
  if buildings[hq_cell].hp <= 0: buildings[hq_cell].hp = 0; phase = "DEFEAT"; paused = true
 for p in projectiles:
  p.pos += p.vel * delta
  p.life -= delta
  for e in enemies:
   if p.pos.distance_to(e.pos) < 0.35: e.hp -= p.damage; p.life = 0; shake = 3.0
 projectiles = projectiles.filter(func(p): return p.life > 0)
 enemies = enemies.filter(func(e): return e.hp > 0)
 for f in floaters: f.life -= delta; f.pos.y -= delta * 0.35
 floaters = floaters.filter(func(f): return f.life > 0)
 shake = maxf(0.0, shake - delta * 8.0)

func _switch_phase() -> void:
 if phase == "DAY":
  phase = "NIGHT"; phase_time = 45.0; wave += 1
  _add_float("WAVE %d" % wave, Vector2(20, 3), Color("#ffb45b"))
 else:
  phase = "DAY"; day += 1; phase_time = 30.0
  for n in nodes: n.amount = 100
  _save_game()

func _spawn_enemy() -> void:
 var side := rng.randi_range(0,3); var c := Vector2(rng.randi_range(1,COLS-2), rng.randi_range(1,ROWS-2))
 if side == 0: c = Vector2(rng.randi_range(0,COLS-1), 0)
 elif side == 1: c = Vector2(rng.randi_range(0,COLS-1), ROWS-1)
 elif side == 2: c = Vector2(0, rng.randi_range(0,ROWS-1))
 else: c = Vector2(COLS-1, rng.randi_range(0,ROWS-1))
 var kind = ["walker","fast","breaker"][rng.randi_range(0,2)]
 enemies.append({"pos":c+Vector2(0.5,0.5),"hp":30.0+day*8,"damage":8.0+day,"speed":0.7 if kind=="walker" else (1.25 if kind=="fast" else 0.45),"kind":kind})

func _tower_fire(delta: float) -> void:
 for cell in buildings:
  var b = buildings[cell]
  if not (b.kind in ["ARROW","CANNON","SLOW"]): continue
  b.cool = maxf(0.0, float(b.get("cool",0.0))) - delta
  if b.cool > 0: continue
  var range = 5.0 + upgrades.tower_range
  var best = null; var dist := 999.0
  for e in enemies:
   var d: float = (Vector2(cell)+Vector2(0.5,0.5)).distance_to(e.pos)
   if d < range and d < dist: best=e; dist=d
  if best != null:
   var origin := Vector2(cell)+Vector2(0.5,0.5); var vel = (best.pos-origin).normalized()*8.0
   projectiles.append({"pos":origin,"vel":vel,"damage":(12.0+upgrades.tower_damage*4.0)*(2.0 if b.kind=="CANNON" else 1.0),"life":2.0})
   b.cool = 0.7 if b.kind=="ARROW" else 1.2

func _unhandled_input(event: InputEvent) -> void:
 if event is InputEventKey and event.pressed:
  if event.keycode == KEY_SPACE: paused = not paused
  elif event.keycode == KEY_ESCAPE: _save_game(); get_tree().quit()
  elif event.keycode >= KEY_1 and event.keycode <= KEY_4: selected_build = event.keycode - KEY_0
  elif event.keycode == KEY_F5: _save_game()
  elif event.keycode == KEY_F9: _load_game()
 if event is InputEventMouseButton and event.pressed:
  var c := _mouse_cell(event.position)
  if event.button_index == MOUSE_BUTTON_RIGHT: target = Vector2(-1,-1)
  elif event.button_index == MOUSE_BUTTON_LEFT: _click_cell(c)
 if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
  _click_cell(_mouse_cell(event.position))

func _click_cell(c: Vector2i) -> void:
 if c.x<0 or c.y<0 or c.x>=COLS or c.y>=ROWS: return
 for n in nodes:
  if n.cell == c and n.amount > 0:
   var gain = 5 + upgrades.gather_speed*2; n.amount -= gain; resources[n.kind] += gain; _add_float("+%d %s" % [gain,n.kind], Vector2(c)+Vector2(0.5,0.5), Color("#ffd98a")); return
 if selected_build == 0: target = Vector2(c)+Vector2(0.5,0.5); return
 if buildings.has(c): return
 var kind = ["WALL_WOOD","WALL_STONE","ARROW","CANNON"][clampi(selected_build-1,0,3)]
 var cost = {"WALL_WOOD":{"wood":12},"WALL_STONE":{"stone":15},"ARROW":{"wood":25,"metal":8},"CANNON":{"stone":30,"metal":18}}[kind]
 for k in cost: if resources[k] < cost[k]: return
 for k in cost: resources[k] -= cost[k]
 buildings[c] = {"kind":kind,"hp":150.0 if "WALL" in kind else 100.0,"max":150.0 if "WALL" in kind else 100.0,"cool":0.0}
 _add_float("BUILT %s" % kind, Vector2(c)+Vector2(0.5,0.5), Color("#9fe3b1"))

func _mouse_cell(pos: Vector2) -> Vector2i: return Vector2i(floor(pos.x/TILE), floor((pos.y-HUD_H)/TILE))
func _add_float(text:String, pos:Vector2, color:Color) -> void: floaters.append({"text":text,"pos":pos,"color":color,"life":2.0})

func _draw() -> void:
 draw_rect(Rect2(0,0,1280,720), Color("#171525")); draw_rect(Rect2(0,0,1280,HUD_H), Color("#29213a"))
 draw_string(font,Vector2(24,32),"FRONTIER BASTION",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("#ffe3ad")); draw_string(font,Vector2(24,62),"DAY %02d  •  %s  •  %02d:%02d" % [day,phase,int(phase_time)/60,int(phase_time)%60],0,-1,18,Color("#d5c7eb"))
 draw_string(font,Vector2(360,34),"WOOD %03d   STONE %03d   METAL %03d" % [resources.wood,resources.stone,resources.metal],0,-1,18,Color("#f2d6ad"))
 draw_string(font,Vector2(920,34),"[1] WOOD WALL  [2] STONE  [3] ARROW  [4] CANNON",0,-1,13,Color("#bcaed7")); draw_string(font,Vector2(920,63),"SPACE pause   F5 save   F9 load",0,-1,13,Color("#8f84a8"))
 var off := Vector2(0,HUD_H); var tint := Color("#34304b") if phase=="NIGHT" else Color("#4b604f")
 draw_rect(Rect2(off,MAP_SIZE),tint)
 for y in ROWS:
  for x in COLS: draw_rect(Rect2(off+Vector2(x*TILE,y*TILE),Vector2(TILE-1,TILE-1)), Color("#516653") if (x+y)%2==0 else Color("#49604f"))
 for n in nodes:
  var p:=off+(Vector2(n.cell)+Vector2(0.5,0.5))*TILE; var col:=Color("#55a766") if n.kind=="wood" else (Color("#a8a6ad") if n.kind=="stone" else Color("#c58a62")); draw_circle(p,10,col); draw_string(font,p+Vector2(-16,22),n.kind.substr(0,1).to_upper(),0,-1,12,Color.WHITE)
 for cell in buildings:
  var b=buildings[cell]; var p:=off+(Vector2(cell)+Vector2(0.5,0.5))*TILE; var col:=Color("#e7a45b")
  if b.kind=="HQ": col=Color("#e6c46a")
  elif b.kind=="OUTPOST": col=Color("#d98265")
  elif "STONE" in b.kind: col=Color("#a8a6ad")
  elif "ARROW" in b.kind: col=Color("#72b6d7")
  elif "CANNON" in b.kind: col=Color("#d17b66")
  draw_rect(Rect2(p-Vector2(12,12),Vector2(24,24)),col); draw_string(font,p+Vector2(-10,5),b.kind.substr(0,1),0,-1,16,Color("#211a2d"))
 for e in enemies: draw_circle(off+e.pos*TILE,8,Color("#d85f62") if e.kind!="breaker" else Color("#9b5b9d"))
 for p in projectiles: draw_circle(off+p.pos*TILE,3,Color("#ffe69b"))
 draw_circle(off+player*TILE,9,Color("#f4d38b")); draw_circle(off+(Vector2(hq_cell)+Vector2(0.5,0.5))*TILE,18,Color(1,1,1,0.08),false,2)
 for f in floaters: draw_string(font,off+f.pos*TILE,f.text,1,-1,14,f.color)
 if paused: draw_rect(Rect2(440,300,400,100),Color(0.05,0.04,0.1,0.9)); draw_string(font,Vector2(585,360),"PAUSED",0,-1,32,Color("#ffe3ad"))
 if phase=="DEFEAT": draw_string(font,Vector2(480,410),"HQ DESTROYED — F9 TO LOAD",0,-1,24,Color("#ff8d86"))

func _save_game() -> void:
 var data={"version":1,"resources":resources,"upgrades":upgrades,"day":day,"phase":phase,"phase_time":phase_time,"buildings":[]}
 for c in buildings: data.buildings.append({"x":c.x,"y":c.y,"data":buildings[c]})
 var f:=FileAccess.open("user://frontier_save.json",FileAccess.WRITE); if f: f.store_string(JSON.stringify(data)); f.close()
func _load_game() -> void:
 if not FileAccess.file_exists("user://frontier_save.json"): return
 var f:=FileAccess.open("user://frontier_save.json",FileAccess.READ); var parsed=JSON.parse_string(f.get_as_text()); f.close()
 if typeof(parsed)!=TYPE_DICTIONARY or parsed.get("version",0)!=1: return
 resources=parsed.resources; upgrades=parsed.upgrades; day=parsed.day; phase=parsed.phase; phase_time=parsed.phase_time; buildings.clear()
 for item in parsed.buildings: buildings[Vector2i(item.x,item.y)]=item.data
