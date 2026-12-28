class_name NPC
extends CharacterBody2D
## Personagem não jogável configurado por data/characters/*.json.
## Comportamentos: "idle" e "wander". "schedule" dá a rotina por fase do dia
## (e "rain", quando chove): "home", "hidden" ou uma parada
## {"at": [x, y], "do": "idle"|"wander"|"hidden", "radius": n, "face": "left"}.
## O NPC anda até a parada; sem entrada para a fase, volta ao lugar de origem.

const FACES := {"down": Vector2.DOWN, "up": Vector2.UP, "left": Vector2.LEFT, "right": Vector2.RIGHT}
const ROUTE_SPEED := 34.0
const STUCK_TIME := 1.4

@export var character_id: String = ""

var data: Dictionary = {}
## Rotina desta instância (região); vazia = a do personagem.
var schedule: Dictionary = {}
var behavior := "idle"
var speed := 26.0
var wander_radius := 40.0
var facing := Vector2.DOWN
var home := Vector2.ZERO

var _rng := RandomNumberGenerator.new()
var _target := Vector2.ZERO
var _wait := 0.0
var _walking := false
var _stuck_time := 0.0
var _talking := false
var _day_behavior := "idle"
var _base_visible := true
var _radius := 40.0
## Lugar da parada atual (centro de "wander") e o caminho até ela.
var _anchor := Vector2.ZERO
var _stop: Dictionary = {}
var _route := PackedVector2Array()
var _route_pending := false
var _route_tries := 0

@onready var sprite: CharacterSprite = $Sprite
@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	add_to_group("npc")
	home = global_position
	_anchor = home
	_rng.seed = hash(character_id + str(global_position))
	_wait = _rng.randf_range(0.5, 2.5)
	data = GameData.get_character(character_id)
	if data.is_empty():
		push_warning("NPC: personagem \"%s\" não encontrado em data/characters" % character_id)
		return
	var spr: Dictionary = data.get("sprite", {})
	var sheet_path := String(spr.get("sheet", ""))
	if ResourceLoader.exists(sheet_path):
		sprite.configure(load(sheet_path), int(spr.get("hframes", 6)), int(spr.get("vframes", 4)), int(spr.get("directions", 4)))
	var beh: Dictionary = data.get("behavior", {})
	behavior = String(beh.get("type", "idle"))
	_day_behavior = behavior
	speed = float(beh.get("speed", speed))
	wander_radius = float(beh.get("wander_radius", wander_radius))
	_radius = wander_radius
	facing = Vector2(beh.get("facing_x", 0.0), beh.get("facing_y", 1.0))
	interactable.dialogue_id = String(data.get("dialogue_id", ""))
	interactable.kind = Interactable.Kind.TALK if data.get("kind", "person") == "person" else Interactable.Kind.EXAMINE
	interactable.prompt_text = String(data.get("prompt", ""))
	interactable.interacted.connect(_on_interacted)
	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)
	GameState.flag_changed.connect(_on_flag_changed)
	_apply_schedule(true)


func _exit_tree() -> void:
	if GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.disconnect(_on_flag_changed)


func is_present() -> bool:
	return visible


func is_talking() -> bool:
	return _talking


func is_on_route() -> bool:
	return _route_pending or not _route.is_empty()


func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag == "day_phase" or flag == Weather.FLAG:
		_apply_schedule(WorldClock.skipping)


# --- Rotina -------------------------------------------------------------------

## Parada que vale agora, sempre como dicionário ({} = lugar de origem).
func current_stop() -> Dictionary:
	var sched: Dictionary = schedule if not schedule.is_empty() else data.get("schedule", {})
	var s: Variant = sched.get("rain") if sched.has("rain") and Weather.current() == "rain" else sched.get(WorldClock.phase())
	if s is Dictionary:
		return s
	match String(s) if s is String else "":
		"home": return {"do": "idle"}
		"hidden": return {"do": "hidden"}
	return {}


func _apply_schedule(instant := false) -> void:
	if data.is_empty():
		return
	_stop = current_stop()
	var at: Variant = _stop.get("at")
	var target := Vector2(float(at[0]), float(at[1])) if at is Array and at.size() == 2 else home
	var hide_here: bool = _stop.get("do") == "hidden" and not (at is Array)
	if hide_here:
		_route = PackedVector2Array()
		_route_pending = false
		_set_present(false)
		return
	var was_present := visible
	if _stop.get("do") != "hidden":
		_set_present(true)
	_radius = float(_stop.get("radius", wander_radius))
	if target.is_equal_approx(_anchor) and not instant and not is_on_route():
		_arrive()
		return
	_anchor = target
	_walking = false
	if instant or not was_present and _stop.get("do") == "hidden":
		_route = PackedVector2Array()
		_route_pending = false
		if global_position.distance_to(target) > 1.0:
			global_position = target
		_arrive()
		return
	_route_tries = 0
	_plan_route()


func _arrive() -> void:
	behavior = String(_stop.get("do", _day_behavior))
	if behavior == "hidden":
		_set_present(false)
		return
	if FACES.has(String(_stop.get("face", ""))):
		facing = FACES[String(_stop.face)]
	_wait = _rng.randf_range(1.0, 3.0)


func _set_present(on: bool) -> void:
	visible = _base_visible and on
	if interactable:
		interactable.enabled = on
	set_collision_layer_value(3, on)
	if not on:
		velocity = Vector2.ZERO


func _living() -> LivingWorld:
	var m := get_tree().get_first_node_in_group("game_map") as GameMap
	return m.living if m and m.is_ancestor_of(self) else null


func _plan_route() -> void:
	var living := _living()
	_route_pending = living != null and not living.nav.ready
	if _route_pending:
		return
	_route = living.nav.path(global_position, _anchor) if living else PackedVector2Array()
	if _route.is_empty():
		_give_up()


## Sem caminho: aparece no destino se ninguém estiver vendo; senão fica onde está.
func _give_up() -> void:
	_route = PackedVector2Array()
	if _seen():
		_anchor = global_position
	else:
		global_position = _anchor
	_arrive()


func _seen() -> bool:
	if View3D.current and View3D.current.active:
		return View3D.current.sees(global_position)
	return get_viewport().get_visible_rect().grow(24).has_point(get_global_transform_with_canvas().origin)


# --- Movimento ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not visible:
		velocity = Vector2.ZERO
		return
	if _talking:
		velocity = Vector2.ZERO
	elif _route_pending:
		velocity = Vector2.ZERO
		_plan_route()
	elif not _route.is_empty():
		_follow_route(delta)
	else:
		match behavior:
			"wander":
				_wander(delta)
			_:
				_idle(delta)
	move_and_slide()
	sprite.update_animation(velocity, facing, velocity.length() / maxf(speed, 1.0), delta)


func _follow_route(delta: float) -> void:
	var to := _route[0] - global_position
	if to.length() < 2.5:
		_route.remove_at(0)
		_stuck_time = 0.0
		if _route.is_empty():
			velocity = Vector2.ZERO
			_arrive()
		return
	var v := maxf(speed, ROUTE_SPEED)
	velocity = to.normalized() * v
	facing = to.normalized()
	_stuck_time = _stuck_time + delta if get_real_velocity().length() < v * 0.3 else 0.0
	if _stuck_time > STUCK_TIME:
		_stuck_time = 0.0
		_route_tries += 1
		if _route_tries > 4:
			_give_up()
		else:
			_plan_route()


func _idle(delta: float) -> void:
	velocity = Vector2.ZERO
	_wait -= delta
	if _wait <= 0.0:
		_wait = _rng.randf_range(2.5, 6.0)
		var dirs := [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]
		facing = dirs[_rng.randi() % dirs.size()]
		# Quem trabalha numa parada volta sempre a olhar para o trabalho.
		if FACES.has(String(_stop.get("face", ""))) and _rng.randf() < 0.75:
			facing = FACES[String(_stop.face)]


func _wander(delta: float) -> void:
	if not _walking:
		velocity = velocity.move_toward(Vector2.ZERO, 400 * delta)
		_wait -= delta
		if _wait <= 0.0:
			var angle := _rng.randf() * TAU
			_target = _anchor + Vector2.from_angle(angle) * _rng.randf_range(_radius * 0.3, _radius)
			_walking = true
			_stuck_time = 0.0
		return
	var to := _target - global_position
	if to.length() < 3.0 or _stuck_time > 1.2:
		_walking = false
		_wait = _rng.randf_range(1.5, 4.5)
		return
	velocity = to.normalized() * speed
	facing = to.normalized()
	if get_real_velocity().length() < speed * 0.3:
		_stuck_time += delta
	else:
		_stuck_time = 0.0


func _on_interacted(interactor: Node) -> void:
	_talking = true
	_walking = false
	if interactor is Node2D:
		var dir := (interactor as Node2D).global_position - global_position
		facing = dir.normalized()
		if interactor.has_method("face"):
			interactor.face(-dir)


func _on_dialogue_ended(_id: String) -> void:
	if _talking:
		_talking = false
		_wait = _rng.randf_range(1.0, 2.0)
