class_name TravelerOptions
extends VBoxContainer
## Escolha do modo de jogo e da origem do viajante (PlayMode), usada no novo
## jogo e na pausa. As mudanças só valem depois de apply().

var _mode := 0
var _origin := 0
var _mode_label: Label
var _origin_label: Label
var _mode_text: Label
var _origin_text: Label


func _init() -> void:
	add_theme_constant_override("separation", 1)


func _ready() -> void:
	_mode_label = _row("Modo", func(d: int): _mode = wrapi(_mode + d, 0, PlayMode.modes().size()); _refresh())
	_mode_text = _text()
	_origin_label = _row("Origem", func(d: int): _origin = wrapi(_origin + d, 0, PlayMode.origins().size()); _refresh())
	_origin_text = _text()
	_refresh()


func load_state() -> void:
	_mode = maxi(_index(PlayMode.modes(), PlayMode.mode()), 0)
	_origin = maxi(_index(PlayMode.origins(), PlayMode.origin()), 0)
	_refresh()


func apply() -> void:
	PlayMode.set_mode(String(PlayMode.modes()[_mode].id))
	PlayMode.set_origin(String(PlayMode.origins()[_origin].id))


static func _index(list: Array, id: String) -> int:
	for i in list.size():
		if String(list[i].id) == id:
			return i
	return -1


func _row(title: String, step: Callable) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	var name_label := UiStyle.label(title, 7, UiStyle.MUTED)
	name_label.custom_minimum_size.x = 34
	row.add_child(name_label)
	var prev := UiStyle.small_button("<", 8, true)
	prev.pressed.connect(step.bind(-1))
	row.add_child(prev)
	var value := UiStyle.label("", 8, UiStyle.BROWN)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value)
	var next := UiStyle.small_button(">", 8, true)
	next.pressed.connect(step.bind(1))
	row.add_child(next)
	return value


func _text() -> Label:
	var l := UiStyle.label("", 6, UiStyle.INK, true)
	l.custom_minimum_size = Vector2(270, 26)
	add_child(l)
	return l


func _refresh() -> void:
	if _mode_label == null:
		return
	var m: Dictionary = PlayMode.modes()[_mode]
	var o: Dictionary = PlayMode.origins()[_origin]
	_mode_label.text = String(m.label)
	_mode_text.text = String(m.description)
	_origin_label.text = String(o.label)
	_origin_text.text = String(o.description)
