class_name Herd
extends Node2D
## Pastoreio no próprio mapa ("herds" da região): ovelhas soltas que se afastam
## de quem chega perto; o jogador as conduz até a área indicada. Não há tempo
## nem perda. Ao juntar todas, grava a flag "herd:<id>" (use em objetivos e
## condições). Campos: id, count, spots [[x, y]...], fold [x, y, w, h], if, done.

const FLEE := 36.0
const DRAWN := 46.0
const SPEED := 64.0

var map: GameMap
var def: Dictionary = {}
var fold := Rect2()
var sheep: Array[HerdSheep] = []
var _told := 0


static func flag(id: String) -> String:
	return "herd:" + id


func setup(m: GameMap, d: Dictionary) -> void:
	map = m
	def = d
	name = "Herd_" + String(d.id).to_pascal_case()
	var f: Array = d.fold
	fold = Rect2(float(f[0]), float(f[1]), float(f[2]), float(f[3]))


func _ready() -> void:
	add_to_group("herd")
	GameState.flag_changed.connect(_on_change)
	QuestManager.objective_changed.connect(_on_change)
	refresh.call_deferred()


func _exit_tree() -> void:
	GameState.flag_changed.disconnect(_on_change)
	QuestManager.objective_changed.disconnect(_on_change)


func _on_change(_a: Variant = null, _b: Variant = null) -> void:
	refresh.call_deferred()


func is_done() -> bool:
	return GameState.get_flag(flag(String(def.id))) == true


func refresh() -> void:
	if not is_inside_tree() or not sheep.is_empty():
		return
	if not is_done() and not Conditions.check(def.get("if")):
		return
	if is_done() and not Conditions.check(def.get("stay_if")):
		return
	var spots: Array = def.spots
	for i in spots.size():
		var s := HerdSheep.new()
		s.herd = self
		var at := Vector2(float(spots[i][0]), float(spots[i][1]))
		if is_done():
			at = fold.position + Vector2(fold.size.x * (0.2 + 0.6 * float(i) / maxf(spots.size() - 1, 1)), fold.size.y * (0.35 + 0.3 * (i % 2)))
		s.position = at
		sheep.append(s)
		get_parent().add_child(s)


func penned() -> int:
	var n := 0
	for s in sheep:
		if s.penned:
			n += 1
	return n


func on_penned() -> void:
	AudioManager.play("amb_sheep")
	var n := penned()
	if n > _told and n < sheep.size():
		_told = n
		get_tree().call_group("hud", "show_toast", "%d de %d ovelhas reunidas" % [n, sheep.size()])
	if n == sheep.size() and not is_done():
		get_tree().call_group("hud", "show_toast", String(def.get("done", "O rebanho está reunido.")))
		GameState.set_flag(flag(String(def.id)), true)
