class_name Overlay3D
extends CanvasLayer
## Avisos sobre a cena 3D: o que a tecla de interagir faz agora, para onde ir no
## objetivo e as falas soltas dos moradores. Lê o mesmo estado do 2D
## (InteractionDetector, ObjectiveGuide, LivingWorld) e só projeta na tela.

const GOLD := Color("E2BE5A")
const INK := Color("1C140E")
const EDGE := 26.0

var view: Node
var cam: Camera3D
var _canvas := Control.new()
var _prompt: PanelContainer
var _key: Label
var _text: Label
var _balloon: PanelContainer
var _said: Label
var _marks: Array[Dictionary] = []
var _glints: Array[Vector3] = []
var _alpha := 0.0
var _time := 0.0
var _font: Font
## Ponto no centro da tela (primeira pessoa).
var aim := false
## Cabeça e pés do viajante, para a etiqueta não o cobrir.
var body_top := Vector3.INF
var body_feet := Vector3.INF


func _ready() -> void:
	# acima do mundo e abaixo do HUD (camada 1)
	layer = 0
	_font = load(UiStyle.READING_FONT)
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_marks)
	add_child(_canvas)
	_prompt = PanelContainer.new()
	_prompt.add_theme_stylebox_override("panel", _dark_box())
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.visible = false
	add_child(_prompt)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	_prompt.add_child(row)
	var cap := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color("EDE3CB")
	s.set_corner_radius_all(2)
	s.content_margin_left = 3.5
	s.content_margin_right = 3.5
	cap.add_theme_stylebox_override("panel", s)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cap)
	_key = _label("E", 7, INK)
	cap.add_child(_key)
	_text = _label("", 8, Color("F4ECDA"))
	row.add_child(_text)
	_balloon = PanelContainer.new()
	_balloon.add_theme_stylebox_override("panel", _dark_box())
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balloon.visible = false
	add_child(_balloon)
	_said = _label("", 7, Color("F4ECDA"))
	_said.add_theme_font_override("font", load(UiStyle.READING_ITALIC_FONT))
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_balloon.add_child(_said)


func _label(text: String, size: int, color: Color) -> Label:
	var l := UiStyle.label(text, size, color)
	l.add_theme_font_override("font", _font)
	return l


func _dark_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.085, 0.062, 0.045, 0.74)
	s.set_corner_radius_all(3)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 2
	s.content_margin_bottom = 3
	return s


## `prompt_at` e os alvos são pontos 3D; INF esconde.
func refresh(delta: float, prompt_at: Vector3, prompt: String, marks: Array[Dictionary], glints: Array[Vector3], said_at: Vector3, said: String, said_alpha: float) -> void:
	_time += delta
	_marks = marks
	_glints = glints
	var show_p := prompt_at.is_finite() and not cam.is_position_behind(prompt_at)
	_alpha = move_toward(_alpha, 1.0 if show_p else 0.0, delta * 7.0)
	_prompt.visible = _alpha > 0.01
	_prompt.modulate.a = _alpha
	if show_p:
		_key.text = key_name("interact")
		_text.text = prompt
		_prompt.reset_size()
		_prompt.position = _keep_in(_off_body(cam.unproject_position(prompt_at) - Vector2(_prompt.size.x * 0.5, _prompt.size.y), _prompt.size), _prompt.size)
	_balloon.visible = said != "" and said_at.is_finite() and not cam.is_position_behind(said_at)
	if _balloon.visible:
		if _said.text != said:
			_said.text = said
			var w := minf(_font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 2.0, 128.0)
			_said.custom_minimum_size = Vector2(w, 0)
			# sem a largura certa agora, a quebra de linha é medida letra por letra e a
			# legenda nasce da altura da tela
			_said.size = Vector2(w, 0)
		_balloon.reset_size()
		_balloon.modulate.a = said_alpha
		_balloon.position = _keep_in(cam.unproject_position(said_at) - Vector2(_balloon.size.x * 0.5, _balloon.size.y), _balloon.size)
	_canvas.queue_redraw()


## A etiqueta nunca cobre o viajante: se cairia sobre ele, sobe para cima da cabeça.
func _off_body(p: Vector2, size: Vector2) -> Vector2:
	if aim or body_top == Vector3.INF or cam.is_position_behind(body_top):
		return p
	var head := cam.unproject_position(body_top)
	var tall := absf(cam.unproject_position(body_feet).y - head.y)
	var body := Rect2(head.x - tall * 0.20, head.y, tall * 0.40, tall)
	return Vector2(p.x, head.y - size.y - 2.0) if body.intersects(Rect2(p, size)) else p


func _keep_in(p: Vector2, size: Vector2) -> Vector2:
	var v := _canvas.size
	return Vector2(clampf(p.x, 4.0, maxf(v.x - size.x - 4.0, 4.0)), clampf(p.y, 4.0, maxf(v.y - size.y - 4.0, 4.0)))


static func key_name(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
			return OS.get_keycode_string(code)
	return "E"


func _draw_marks() -> void:
	if aim:
		var mid := _canvas.size * 0.5
		_canvas.draw_circle(mid, 1.5, Color(INK, 0.45), true, -1.0, true)
		_canvas.draw_circle(mid, 0.9, Color(1, 1, 1, 0.8), true, -1.0, true)
	for g in _glints:
		if cam.is_position_behind(g):
			continue
		var p := cam.unproject_position(g)
		var t := pow(maxf(sin(_time * 2.2 + g.x), 0.0), 6.0)
		var r := 1.5 + 4.0 * t
		var c := Color(1.0, 0.94, 0.74, 0.25 + 0.65 * t)
		_canvas.draw_line(p - Vector2(r, 0), p + Vector2(r, 0), c, 0.7, true)
		_canvas.draw_line(p - Vector2(0, r), p + Vector2(0, r), c, 0.7, true)
	var inner := Rect2(Vector2.ZERO, _canvas.size).grow(-EDGE)
	for m in _marks:
		var at: Vector3 = m.at
		var behind := cam.is_position_behind(at)
		var p := cam.unproject_position(at)
		if not behind and inner.has_point(p):
			var tip := p + Vector2(0, -3.0 + sin(_time * 3.0) * 1.3)
			_diamond(tip - Vector2(0, 6), 4.2)
			if float(m.dist) > 5.0:
				_distance(tip - Vector2(0, 14), m.dist)
			continue
		var c := inner.get_center()
		var d := p - c
		if behind:
			d = Vector2(-d.x, absf(d.y) + 40.0)
		d = d.normalized()
		var k := minf(INF if is_zero_approx(d.x) else inner.size.x * 0.5 / absf(d.x), INF if is_zero_approx(d.y) else inner.size.y * 0.5 / absf(d.y))
		var q := c + d * k
		var s := d.orthogonal()
		_canvas.draw_colored_polygon(PackedVector2Array([q + d * 7.5, q - d * 4.5 + s * 6.5, q - d * 1.6, q - d * 4.5 - s * 6.5]), Color(INK, 0.8))
		_canvas.draw_colored_polygon(PackedVector2Array([q + d * 5.6, q - d * 3.0 + s * 4.6, q - d * 0.6, q - d * 3.0 - s * 4.6]), GOLD)
		_distance(q - d * 13.0 + Vector2(0, 2), m.dist)


func _diamond(c: Vector2, r: float) -> void:
	for pass_ in [[r + 1.3, Color(INK, 0.75)], [r, GOLD]]:
		var a: float = pass_[0]
		_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -a * 1.25), c + Vector2(a * 0.8, 0), c + Vector2(0, a * 1.25), c + Vector2(-a * 0.8, 0)]), pass_[1])


func _distance(at: Vector2, meters: float) -> void:
	var t := "%d m" % roundi(meters)
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	_canvas.draw_string_outline(_font, at - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, 3, Color(INK, 0.85))
	_canvas.draw_string(_font, at - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("F4ECDA"))
