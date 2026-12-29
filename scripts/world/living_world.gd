class_name LivingWorld
extends Node2D
## O que dá vida a um mapa sem ser missão: grade de caminhos dos moradores,
## tempo que faz, conversas soltas entre personagens fictícios e pequena vida
## do ambiente (aves, borboletas, fumaça, pegadas). Criado por GameMap; tudo
## vem de data/living e nada aqui altera missões ou relatos.

const BARKS_PATH := "res://data/living/barks.json"
const HEAR := 130.0
const NEAR := 72.0
const GAP := Vector2(7.0, 15.0)
const RECENT := 8
## Segundos entre trovões distantes quando chove (raro, nunca em cima da fala).
const THUNDER := Vector2(35.0, 90.0)

static var _barks: Array = []
static var bark_errors := PackedStringArray()

var map: GameMap
var nav: MapNav
var _nav_size := Vector2.ZERO
var fx: WeatherFx
var life: AmbientLife
var _rng := RandomNumberGenerator.new()
var _wait := 6.0
var _thunder_left := 20.0
var _sync_left := 0.0
var _recent: Array[String] = []
var _queue: Array = []
var _balloon: Node2D


static func barks() -> Array:
	if _barks.is_empty():
		reload_barks()
	return _barks


static func reload_barks() -> void:
	bark_errors = PackedStringArray()
	_barks = []
	var data: Variant = JsonUtil.read_file(BARKS_PATH, bark_errors)
	if data is Dictionary:
		_barks = data.get("barks", [])


func setup(m: GameMap) -> void:
	map = m
	name = "Living"
	_rng.randomize()
	_nav_size = Vector2(m.map_size_tiles * m.tile_size)
	rebuild_nav()


func _ready() -> void:
	z_index = 45
	var outdoors := not WorldManager.is_interior(map.region_id)
	life = AmbientLife.new()
	life.setup(map)
	add_child(life)
	if outdoors:
		fx = WeatherFx.new()
		fx.map = map
		add_child(fx)
	Weather.sync_flag()
	DialogueManager.dialogue_started.connect(_on_dialogue_started)


func _exit_tree() -> void:
	if DialogueManager.dialogue_started.is_connected(_on_dialogue_started):
		DialogueManager.dialogue_started.disconnect(_on_dialogue_started)
	AudioManager.set_weather("")


func _physics_process(_delta: float) -> void:
	# Um quadro de folga para as colisões do mapa entrarem no espaço físico.
	if not nav.ready and Engine.get_physics_frames() > 2:
		nav.step(get_world_2d().direct_space_state)


func _process(delta: float) -> void:
	_sync_left -= delta
	if _sync_left <= 0.0:
		_sync_left = 0.5
		var w := Weather.sync_flag()
		if fx:
			fx.show_state(w if not map.lighting_locked else Weather.CLEAR)
			AudioManager.set_weather(w if not map.lighting_locked else Weather.CLEAR)
			if w == "rain" and not map.lighting_locked and not DialogueManager.is_active():
				_thunder_left -= 0.5
				if _thunder_left <= 0.0:
					_thunder_left = _rng.randf_range(THUNDER.x, THUNDER.y)
					AudioManager.play("amb_thunder")
	_wait -= delta
	if _wait > 0.0:
		return
	if GameState.is_ui_blocked() or DialogueManager.is_active() or map.lighting_locked:
		_wait = 1.0
		return
	if _queue.is_empty():
		_pick_bark()
	else:
		_say(_queue.pop_front())


# --- Conversas soltas ---------------------------------------------------------

## Personagens presentes e visíveis, por id (o mais perto do jogador vence).
func _npcs_by_id(center: Vector2) -> Dictionary:
	var out := {}
	for n in get_tree().get_nodes_in_group("npc"):
		var npc := n as NPC
		if npc == null or not map.is_ancestor_of(npc) or not npc.is_present() or npc.is_talking():
			continue
		if npc.global_position.distance_to(center) > HEAR:
			continue
		var cur: NPC = out.get(npc.character_id)
		if cur == null or npc.global_position.distance_to(center) < cur.global_position.distance_to(center):
			out[npc.character_id] = npc
	return out


func candidates(center: Vector2) -> Array:
	var here := _npcs_by_id(center)
	var out: Array = []
	for b in barks():
		if String(b.id) in _recent or not Conditions.check(b.get("if")):
			continue
		var ok := true
		var first: NPC = null
		for l in b.lines:
			var npc: NPC = here.get(String(l.who))
			if npc == null or (first != null and npc.global_position.distance_to(first.global_position) > NEAR):
				ok = false
				break
			if first == null:
				first = npc
		if ok:
			out.append(b)
	return out


func _pick_bark() -> void:
	_wait = _rng.randf_range(GAP.x, GAP.y)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var options := candidates(player.global_position)
	if options.is_empty():
		_wait = 2.5
		return
	var b: Dictionary = options[_rng.randi() % options.size()]
	_recent.append(String(b.id))
	if _recent.size() > RECENT:
		_recent.pop_front()
	_queue = (b.lines as Array).duplicate()
	_say(_queue.pop_front())


func _say(line: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var npc: NPC = _npcs_by_id(player.global_position).get(String(line.who)) if player else null
	if npc == null:
		_queue.clear()
		return
	var text := String(line.text)
	var time := 1.8 + text.length() * 0.05
	_clear_balloon()
	_balloon = balloon(text)
	npc.add_child(_balloon)
	var t := _balloon.create_tween()
	t.tween_property(_balloon, "modulate:a", 1.0, 0.2)
	t.tween_interval(time)
	t.tween_property(_balloon, "modulate:a", 0.0, 0.3)
	t.tween_callback(_balloon.queue_free)
	_wait = time + 0.6 if not _queue.is_empty() else time + _rng.randf_range(GAP.x, GAP.y)


static func balloon(text: String) -> Node2D:
	var root := Node2D.new()
	root.name = "Balloon"
	root.z_index = 48
	root.modulate.a = 0.0
	var l := UiStyle.label(text, 6, UiStyle.INK)
	UiStyle.reading(l)
	var font := l.get_theme_font("font")
	var width := minf(ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x) + 2.0, 104.0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var height := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, 6).y
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiStyle.panel(Color(UiStyle.PARCHMENT, 0.92), UiStyle.BROWN, 1, 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	p.position = Vector2(-roundf(width * 0.5) - 3.0, -40.0 - height)
	root.add_child(p)
	return root


func _on_dialogue_started(_id: String) -> void:
	_queue.clear()
	_clear_balloon()
	_wait = maxf(_wait, 4.0)


func _clear_balloon() -> void:
	if _balloon != null and is_instance_valid(_balloon):
		_balloon.queue_free()
	_balloon = null


## Refaz a grade de caminhos: as paredes mudam ao entrar no 3D e ao sair dele.
func rebuild_nav() -> void:
	nav = MapNav.new(_nav_size)
