class_name CraftScreen
extends CanvasLayer
## Minijogos de ofício, abertos por {"craft": id} no fim do diálogo. O "kind"
## da receita (data/crafts/crafts.json) escolhe o gesto:
##   timing  — E quando a marca passa pela faixa clara (barro, foice);
##   grind   — alternar esquerda e direita num ritmo calmo (mó);
##   bake    — segurar E para avivar o fogo e manter o calor na faixa (forno);
##   pattern — repetir a sequência mostrada (tear, rede).
## Errar nunca estraga nada: só não avança.

signal closed

const KINDS := ["timing", "grind", "bake", "pattern"]
const STAGE := Vector2(260, 40)
const DIRS := {"move_left": Vector2.LEFT, "move_right": Vector2.RIGHT, "move_up": Vector2.UP, "move_down": Vector2.DOWN}
const DARK := Color("3A2A1A")
const LIGHT := Color("C8A878")
const PALE := Color("F4E6C8")
const EMBER := Color("D8743A")

var craft_id := ""
var kind := "timing"
var _recipe: Dictionary = {}
var _hits := 0
var _need := 3
var _marker := 0.0
var _dir := 1.0
var _zone_center := 0.55
var _zone_half := 0.12
## grind: último lado e o tempo desde então.
var _side := 0
var _beat := 9.0
## bake: calor (0..1), tempo na faixa e quanto falta.
var _heat := 0.2
var _kept := 0.0
## pattern: sequência da rodada, posição e tempo de exibição.
var _sequence: Array[String] = []
var _at := 0
var _show_left := 0.0
var _flash := 0.0
var _feedback: Label
var _title: Label
var _hint: Label
var _stage: Control
var _hits_label: Label


func _ready() -> void:
	layer = 38
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func is_open() -> bool:
	return visible


func open(id: String) -> void:
	craft_id = id
	_recipe = Craft.recipe(id)
	var busy := Craft.can_start(id)
	if _recipe.is_empty():
		push_warning("CraftScreen: ofício inexistente %s" % id)
		return
	if busy != "":
		get_tree().call_group("hud", "show_toast", busy)
		return
	kind = String(_recipe.get("kind", "timing"))
	_need = int(_recipe.get("hits_needed", 3))
	_hits = 0
	_marker = 0.0
	_dir = 1.0
	_zone_center = 0.45 + randf() * 0.2
	_side = 0
	_beat = 9.0
	_heat = 0.2
	_kept = 0.0
	_title.text = String(_recipe.get("title", "Ofício")).to_upper()
	_hint.text = String(_recipe.get("hint", ""))
	_feedback.text = String(_recipe.get("subtitle", ""))
	if kind == "pattern":
		_new_sequence()
	_refresh_progress()
	visible = true
	get_tree().paused = true
	GameState.block_ui("craft")
	AudioManager.play("ui_confirm")
	_stage.queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	GameState.unblock_ui("craft")
	closed.emit()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.45)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	panel.add_theme_stylebox_override("panel", UiStyle.wood_frame())
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	_title = UiStyle.label("OFÍCIO", 9, UiStyle.BROWN)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_title)
	_feedback = UiStyle.label("", 7, UiStyle.MUTED)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_feedback)
	_hint = UiStyle.label("", 6, UiStyle.MUTED, true)
	_hint.custom_minimum_size.x = 270
	vb.add_child(_hint)
	_stage = Control.new()
	_stage.custom_minimum_size = STAGE
	_stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stage.draw.connect(_draw_stage)
	vb.add_child(_stage)
	_hits_label = UiStyle.label("", 7, UiStyle.BROWN)
	_hits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_hits_label)
	var cancel := Button.new()
	cancel.text = "Deixar para depois"
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.set_meta("sfx", "ui_cancel")
	cancel.pressed.connect(close)
	vb.add_child(cancel)


func _refresh_progress() -> void:
	match kind:
		"bake":
			_hits_label.text = "Calor certo: %d de %d s" % [int(_kept), _need]
		"pattern":
			_hits_label.text = "Fileiras: %d de %d" % [_hits, _need]
		"grind":
			_hits_label.text = "Voltas: %d de %d" % [_hits, _need]
		_:
			_hits_label.text = "Acertos: %d de %d" % [_hits, _need]


func _process(delta: float) -> void:
	if not visible:
		return
	_flash = maxf(_flash - delta * 3.0, 0.0)
	match kind:
		"timing":
			_marker += _dir * delta * float(_recipe.get("speed", 0.85))
			if _marker >= 1.0:
				_marker = 1.0
				_dir = -1.0
			elif _marker <= 0.0:
				_marker = 0.0
				_dir = 1.0
		"grind":
			_beat += delta
		"bake":
			_bake(delta, Input.is_action_pressed("interact"))
		"pattern":
			_show_left = maxf(_show_left - delta, 0.0)
	_stage.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
		return
	if kind == "timing" and event.is_action_pressed("interact"):
		_try_hit()
		get_viewport().set_input_as_handled()
		return
	if kind in ["grind", "pattern"]:
		for action in DIRS:
			if event.is_action_pressed(action):
				press(action)
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()


## Um gesto de direção (mó e tear).
func press(action: String) -> void:
	if kind == "grind":
		_grind(action)
	elif kind == "pattern":
		_repeat(action)


func _miss(fallback: String) -> void:
	_feedback.text = String(_recipe.get("miss_text", fallback))
	AudioManager.play("ui_denied")


func _good() -> void:
	_flash = 1.0
	AudioManager.play(String(_recipe.get("sound", "interact_ceramic")))


func _finish() -> void:
	var err := Craft.complete(craft_id)
	if err != "":
		_feedback.text = err
		return
	var done := String(_recipe.get("done_text", "Pronto."))
	close()
	get_tree().call_group("hud", "show_toast", done)


func _try_hit() -> void:
	if absf(_marker - _zone_center) > _zone_half:
		_miss("Escapou. Tente de novo.")
		return
	_hits += 1
	_good()
	_zone_center = 0.35 + randf() * 0.35
	_refresh_progress()
	if _hits >= _need:
		_finish()


## Mover a pedra de um lado para o outro; depressa demais, o grão salta fora.
func _grind(action: String) -> void:
	var side := -1 if action == "move_left" else (1 if action == "move_right" else 0)
	if side == 0 or side == _side:
		return
	if _side != 0 and _beat < 0.22:
		_beat = 0.0
		_side = side
		_miss("Devagar: com pressa, o grão salta para fora.")
		return
	_side = side
	_beat = 0.0
	_hits += 1
	_good()
	_refresh_progress()
	if _hits >= _need:
		_finish()


func _bake(delta: float, fanning: bool) -> void:
	_heat = clampf(_heat + (0.42 if fanning else -0.26) * delta, 0.0, 1.0)
	var before := int(_kept)
	if absf(_heat - _zone_center) <= _zone_half:
		_kept += delta
	if int(_kept) != before:
		_good()
		_refresh_progress()
	if _kept >= _need:
		_finish()


func _new_sequence() -> void:
	_sequence.clear()
	_at = 0
	var names := DIRS.keys()
	for i in 3 + _hits:
		_sequence.append(String(names[randi() % names.size()]))
	_show_left = 1.4 + _sequence.size() * 0.35


func _repeat(action: String) -> void:
	_show_left = 0.0
	if _sequence[_at] != action:
		_at = 0
		_show_left = 1.4 + _sequence.size() * 0.35
		_miss("O fio saiu do lugar. Veja a fileira de novo.")
		return
	_at += 1
	_good()
	if _at < _sequence.size():
		return
	_hits += 1
	_refresh_progress()
	if _hits >= _need:
		_finish()
	else:
		_new_sequence()


# --- Desenho ------------------------------------------------------------------

func _draw_stage() -> void:
	var w := STAGE.x
	match kind:
		"timing":
			_stage.draw_rect(Rect2(0, 9, w, 22), DARK)
			_stage.draw_rect(Rect2((_zone_center - _zone_half) * w, 9, _zone_half * 2.0 * w, 22), LIGHT.lerp(PALE, _flash))
			_stage.draw_rect(Rect2(_marker * w - 2.0, 9, 4, 22), PALE)
		"bake":
			_stage.draw_rect(Rect2(0, 9, w, 22), DARK)
			_stage.draw_rect(Rect2((_zone_center - _zone_half) * w, 9, _zone_half * 2.0 * w, 22), LIGHT)
			_stage.draw_rect(Rect2(0, 14, _heat * w, 12), EMBER.lerp(PALE, _flash * 0.5))
			_stage.draw_rect(Rect2(0, 35, w * clampf(_kept / _need, 0.0, 1.0), 3), UiStyle.GOLD)
		"grind":
			var x := w * 0.5 + _side * 34.0
			_stage.draw_rect(Rect2(w * 0.5 - 62, 24, 124, 10), Color("6B6258"))
			_stage.draw_rect(Rect2(w * 0.5 - 62, 24, 124, 2), Color("8E8478"))
			for i in 14:
				_stage.draw_rect(Rect2(w * 0.5 - 56 + i * 8, 22 - (i * 5 % 3), 2, 2), Color("D9B65C") if i % 14 >= _hits * 14 / _need else PALE)
			_stage.draw_rect(Rect2(x - 15, 12, 30, 11), Color("9A9084").lerp(PALE, _flash * 0.4))
			_stage.draw_rect(Rect2(x - 15, 12, 30, 2), Color("B8AEA0"))
			_arrow(Vector2(14, 20), Vector2.LEFT, _side != -1)
			_arrow(Vector2(w - 14, 20), Vector2.RIGHT, _side != 1)
		"pattern":
			var step := 26.0
			var x0 := w * 0.5 - (_sequence.size() - 1) * step * 0.5
			for i in _sequence.size():
				var c := Vector2(x0 + i * step, 20)
				_stage.draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), LIGHT if i < _at else DARK)
				if i < _at or _show_left > 0.0:
					_arrow(c, DIRS[_sequence[i]], i >= _at)


func _arrow(c: Vector2, dir: Vector2, bright: bool) -> void:
	var side := dir.orthogonal()
	_stage.draw_colored_polygon(PackedVector2Array([c + dir * 6.0, c - dir * 4.0 + side * 6.0, c - dir * 4.0 - side * 6.0]), PALE if bright else Color("8B6B46"))
