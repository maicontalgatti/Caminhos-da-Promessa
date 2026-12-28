class_name HerdSheep
extends CharacterBody2D
## Ovelha de um Herd: foge devagar de quem chega perto, procura as outras e
## entra sozinha no cercado quando está quase nele.

const CHARACTER := "sheep"

var herd: Herd
var penned := false
var _sprite := CharacterSprite.new()
var _facing := Vector2.RIGHT
var _graze := Vector2.ZERO
var _wait := 0.0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(8, 5)
	cs.shape = shape
	cs.position = Vector2(0, -2.5)
	add_child(cs)
	add_child(_sprite)
	var spr: Dictionary = GameData.get_character(String(herd.def.get("character", CHARACTER))).get("sprite", {})
	_sprite.configure(load(String(spr.sheet)), int(spr.get("hframes", 6)), int(spr.get("vframes", 2)), int(spr.get("directions", 2)))
	penned = herd.is_done()


func _physics_process(delta: float) -> void:
	velocity = velocity.move_toward(desired(delta), 260.0 * delta)
	if velocity.length() > 6.0:
		_facing = velocity.normalized()
	move_and_slide()
	_sprite.update_animation(velocity, _facing, velocity.length() / 30.0, delta)
	if not penned and herd.fold.has_point(global_position):
		penned = true
		herd.on_penned()


func desired(delta: float) -> Vector2:
	if penned:
		# Fica no cercado, mesmo se o pastor entrar.
		var inner := herd.fold.grow(-5)
		if not inner.has_point(global_position):
			return global_position.direction_to(inner.get_center()) * 22.0
		return _grazing(delta, 0.4)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var away := global_position - player.global_position if player else Vector2.INF
	if away.length() < Herd.FLEE:
		var dir := away.normalized()
		var near := _toward_flock()
		return (dir + near * 0.35).normalized() * Herd.SPEED * (1.25 - away.length() / Herd.FLEE * 0.5)
	var c := herd.fold.get_center()
	if global_position.distance_to(c) < herd.fold.size.length() * 0.5 + Herd.DRAWN:
		return global_position.direction_to(c) * 30.0
	return _grazing(delta, 1.0)


func _toward_flock() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for s in herd.sheep:
		if s != self and not s.penned and s.global_position.distance_to(global_position) < 90.0:
			sum += s.global_position
			n += 1
	return global_position.direction_to(sum / n) if n > 0 else Vector2.ZERO


func _grazing(delta: float, scale: float) -> Vector2:
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(1.5, 4.0)
		_graze = Vector2.from_angle(randf() * TAU) * 10.0 if randf() < 0.45 else Vector2.ZERO
	return _graze * scale
