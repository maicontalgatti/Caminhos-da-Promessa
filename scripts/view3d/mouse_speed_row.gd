class_name MouseSpeedRow
extends HBoxContainer
## "Sensibilidade do mouse" da versão 3D: vale para o olhar em primeira pessoa e para o
## giro da câmera em terceira. Aparece em Controles e em Gráficos, com o mesmo valor.

var slider := HSlider.new()
var _value: Label


func _ready() -> void:
	Graphics3D.load_config()
	name = "Row_mouse"
	add_theme_constant_override("separation", 3)
	var l := UiStyle.label("Sensibilidade do mouse", 7)
	l.custom_minimum_size.x = 96
	add_child(l)
	slider.name = "Slider"
	# em escala de razão: o meio do trilho é o normal, e cada passo pesa igual para os dois lados
	slider.min_value = _to_track(Graphics3D.MOUSE_RANGE.x)
	slider.max_value = _to_track(Graphics3D.MOUSE_RANGE.y)
	slider.step = 0.01
	slider.custom_minimum_size = Vector2(80, 14)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(slider)
	_value = UiStyle.label("", 7, UiStyle.BROWN)
	_value.custom_minimum_size.x = 30
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_value)
	refresh()
	slider.value_changed.connect(_on_change)
	slider.drag_ended.connect(func(_c): Graphics3D.save_config())
	visibility_changed.connect(refresh)


static func _to_track(v: float) -> float:
	return log(v) / log(2.0)


func refresh() -> void:
	slider.set_value_no_signal(_to_track(Graphics3D.mouse_speed))
	_value.text = "%d%%" % roundi(Graphics3D.mouse_speed * 100.0)


func _on_change(v: float) -> void:
	Graphics3D.set_mouse_speed(pow(2.0, v))
	_value.text = "%d%%" % roundi(Graphics3D.mouse_speed * 100.0)
	# pelo teclado ou controle não há fim de arrasto
	Graphics3D.save_config()
