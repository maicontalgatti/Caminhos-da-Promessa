class_name AmbientLife
extends Node2D
## Pequena vida do ambiente (data/living/ambient.json, por bioma): aves que
## levantam voo quando alguém chega, borboletas de dia, vaga-lumes à noite,
## fumaça de fornos e fogueiras e pegadas em terra e areia. Só enfeite.

const PATH := "res://data/living/ambient.json"
const SCARE := 44.0
const PRINTS_MAX := 36
const PRINT_TIME := 9.0
const PRINT_ON := ["dirt", "sand"]

static var _defs: Dictionary = {}

var map: GameMap
var def: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _birds: Array = []
var _bugs: Array = []
var _smoke: Array[Vector2] = []
var _prints: Array = []
var _print_layer: Node2D
var _time := 0.0
var _left := false


static func biomes() -> Dictionary:
	if _defs.is_empty():
		var data: Variant = JsonUtil.read_file(PATH)
		if data is Dictionary:
			_defs = data.get("biomes", {})
	return _defs


func setup(m: GameMap) -> void:
	map = m
	_rng.seed = hash(m.region_id)
	def = biomes().get(String(m.get_region().get("biome", "")), {})
	if WorldManager.is_interior(m.region_id):
		def = {}


func _ready() -> void:
	name = "AmbientLife"
	var size := Vector2(map.map_size_tiles * map.tile_size)
	for i in int(def.get("birds", 0)):
		var p := Vector2(_rng.randf_range(40, size.x - 40), _rng.randf_range(40, size.y - 40))
		for k in _rng.randi_range(1, 3):
			_birds.append({"home": p, "pos": p + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-8, 8)), "vel": Vector2.ZERO, "alt": 0.0, "back": 0.0, "phase": _rng.randf() * TAU})
	for i in int(def.get("insects", 0)):
		_bugs.append({"home": Vector2(_rng.randf_range(30, size.x - 30), _rng.randf_range(30, size.y - 30)), "phase": _rng.randf() * 100.0,
			"color": Color(["F2E2B0", "E8A85C", "C9D6E8"][i % 3])})
	for n in map.find_children("*", "StaticBody2D", true, false):
		var nm := String(n.name).to_lower()
		if nm.contains("firepit") or nm.contains("oven") or nm.contains("tannur"):
			_smoke.append((n as Node2D).global_position + Vector2(0, -8))
	_print_layer = Node2D.new()
	_print_layer.name = "Footprints"
	_print_layer.draw.connect(_draw_prints)
	map.add_child.call_deferred(_print_layer)
	_place_prints.call_deferred()
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.sprite.step.connect(_on_step.bind(player))


## As pegadas ficam sobre o chão e sob os personagens.
func _place_prints() -> void:
	var world := map.get_node_or_null("World")
	if world and world.get_parent() == map and is_instance_valid(_print_layer) and _print_layer.get_parent() == map:
		map.move_child(_print_layer, world.get_index())


func _on_step(player: Player) -> void:
	if player.is_blocked() or player.real_speed < player.step_min_speed or not map.is_ancestor_of(player):
		return
	if not (map.surface_at(player.global_position) in PRINT_ON):
		return
	_left = not _left
	var side := player.facing.orthogonal() * (2.0 if _left else -2.0)
	_prints.append({"pos": (player.global_position + side).round(), "t": _time, "wide": absf(player.facing.x) > absf(player.facing.y)})
	if _prints.size() > PRINTS_MAX:
		_prints.pop_front()


func _process(delta: float) -> void:
	_time += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var ppos := player.global_position if player else Vector2(-9999, -9999)
	for b in _birds:
		if b.alt <= 0.0 and b.back <= 0.0:
			if (b.pos as Vector2).distance_to(ppos) < SCARE:
				var away: Vector2 = ((b.pos as Vector2) - ppos).normalized()
				b.vel = (away + Vector2(_rng.randf_range(-0.5, 0.5), -0.6)).normalized() * _rng.randf_range(70, 105)
				b.alt = 0.1
		elif b.alt > 0.0:
			b.pos += b.vel * delta
			b.alt = minf(b.alt + delta * 34.0, 70.0)
			if b.alt >= 70.0:
				b.alt = 0.0
				b.back = _rng.randf_range(18.0, 40.0)
		else:
			b.back -= delta
			if b.back <= 0.0:
				# Só volta a pousar onde ninguém está olhando de perto.
				if (b.home as Vector2).distance_to(ppos) < 300.0:
					b.back = 6.0
				else:
					b.pos = b.home + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-8, 8))
	queue_redraw()
	if _print_layer and is_instance_valid(_print_layer):
		if not _prints.is_empty() and _time - float(_prints[0].t) > PRINT_TIME:
			_prints.pop_front()
		_print_layer.queue_redraw()


func _draw_prints() -> void:
	for p in _prints:
		var a := clampf(1.0 - (_time - float(p.t)) / PRINT_TIME, 0.0, 1.0) * 0.26
		_print_layer.draw_rect(Rect2(p.pos, Vector2(3, 2) if p.wide else Vector2(2, 3)), Color(0.20, 0.13, 0.07, a))


func _draw() -> void:
	var phase := WorldClock.phase()
	var weather := Weather.current()
	var calm := not (weather in ["rain", "dust"])
	if phase != "night" and calm:
		for b in _birds:
			if b.back <= 0.0:
				_draw_bird(b)
		if phase != "evening":
			for g in _bugs:
				_draw_butterfly(g)
	elif phase == "night" and calm:
		for g in _bugs:
			var glow := maxf(sin(_time * 1.3 + g.phase), 0.0)
			if glow > 0.2:
				draw_rect(Rect2(_bug_pos(g).round(), Vector2(1, 1)), Color(0.95, 1.0, 0.55, glow))
	for s in _smoke:
		for i in 5:
			var k := fposmod(_time * 0.22 + i * 0.2, 1.0)
			var drift := 14.0 if weather == "wind" else 4.0
			var p := s + Vector2(sin(_time + i * 2.0) * 2.0 - k * drift, -k * 26.0)
			var r := 1.0 + roundf(k * 3.0)
			draw_rect(Rect2((p - Vector2(r, r) * 0.5).round(), Vector2(r, r)), Color(0.86, 0.84, 0.80, 0.30 * (1.0 - k)))


func _bug_pos(g: Dictionary) -> Vector2:
	var t: float = _time * 0.5 + g.phase
	return g.home + Vector2(sin(t) * 22.0 + sin(t * 2.7) * 7.0, cos(t * 1.3) * 12.0 + sin(t * 3.1) * 4.0)


func _draw_butterfly(g: Dictionary) -> void:
	var p := _bug_pos(g).round()
	var c: Color = g.color
	if sin(_time * 14.0 + g.phase) > 0.0:
		draw_rect(Rect2(p + Vector2(-2, -1), Vector2(2, 2)), c)
		draw_rect(Rect2(p + Vector2(1, -1), Vector2(2, 2)), c)
	else:
		draw_rect(Rect2(p + Vector2(-1, -2), Vector2(1, 2)), c)
		draw_rect(Rect2(p + Vector2(1, -2), Vector2(1, 2)), c)
	draw_rect(Rect2(p, Vector2(1, 2)), Color("4A3526"))


func _draw_bird(b: Dictionary) -> void:
	var p: Vector2 = ((b.pos as Vector2) - Vector2(0, b.alt)).round()
	var body := Color("8C7660")
	var dark := Color("5C4A3A")
	if b.alt > 0.0:
		draw_rect(Rect2(b.pos.round() + Vector2(-1, 0), Vector2(3, 1)), Color(0, 0, 0, 0.18 * (1.0 - b.alt / 70.0)))
		var up := sin(_time * 26.0 + b.phase) > 0.0
		draw_rect(Rect2(p, Vector2(3, 1)), body)
		draw_rect(Rect2(p + Vector2(0, -2 if up else 1), Vector2(1, 2)), dark)
		draw_rect(Rect2(p + Vector2(2, -2 if up else 1), Vector2(1, 2)), dark)
		return
	var peck := sin(_time * 3.0 + b.phase * 3.0) > 0.75
	draw_rect(Rect2(p + Vector2(-2, -2), Vector2(4, 2)), body)
	draw_rect(Rect2(p + Vector2(2, -1 if peck else -3), Vector2(1, 1)), dark)
	draw_rect(Rect2(p + Vector2(-3, -2), Vector2(1, 1)), dark)
	draw_rect(Rect2(p + Vector2(0, 0), Vector2(1, 1)), dark)
