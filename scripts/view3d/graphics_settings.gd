class_name GraphicsSettingsPanel
extends VBoxContainer
## Opções gráficas da versão 3D: presets, ajustes finos e a medição automática que
## recomenda um preset para este computador. Usado no menu principal e na pausa.

const NAMES := {
	"textures": ["Texturas", ["512", "1024"]],
	"shadows": ["Sombras", ["Assadas", "Baixas", "Médias", "Altas"]],
	"distance": ["Distância de visão", ["Mínima", "Curta", "Média", "Longa", "Máxima"]],
	"aa": ["Suavização de bordas", ["Não", "MSAA 2x", "MSAA 4x"]],
	"post": ["Pós-processamento", ["Não", "Leve"]],
}
const TARGET_MS := 16.7
const FLOOR_MS := 33.3

var _rows := {}
var _status: Label
var _busy := false
var _measure: Button


func _ready() -> void:
	Graphics3D.load_config()
	add_theme_constant_override("separation", 1)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cycle("enabled", "Visual", func(d): _toggle_mode(d))
	_cycle("preset", "Qualidade", func(d): _change_preset(d))
	_measure = Button.new()
	_measure.name = "Measure"
	_measure.text = "Medir este computador e recomendar"
	_measure.add_theme_font_size_override("font_size", 7)
	_measure.pressed.connect(measure)
	add_child(_measure)
	_status = UiStyle.label("", 7, UiStyle.MUTED, true)
	_status.name = "Status"
	_status.visible = false
	add_child(_status)
	_cycle("camera", "Câmera (tecla V)", func(_d): _toggle_camera())
	add_child(MouseSpeedRow.new())
	_cycle("ui", "Tamanho dos textos e painéis", func(d): _change_ui(d))
	_cycle("lens", "Lente de cinema nas cenas", func(_d): _toggle_lens())
	_cycle("resolution", "Tamanho da janela", func(d): _change_resolution(d))
	_cycle("render_scale", "Escala de renderização", func(d): _step("render_scale", 0.05 * d))
	_cycle("vegetation", "Densidade do capim", func(d): _step("vegetation", 0.1 * d))
	for k: String in NAMES:
		_cycle(k, NAMES[k][0], func(d): _step(k, d))
	_cycle("fps", "Limite de quadros", func(d): _change_fps(d))
	_cycle("vsync", "Sincronia vertical", func(_d): _toggle_vsync())
	refresh()


func _cycle(key: String, title: String, change: Callable) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + key
	row.add_theme_constant_override("separation", 3)
	var l := UiStyle.label(title, 7)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var prev := UiStyle.small_button("<", 7, true)
	prev.name = "Prev"
	prev.pressed.connect(func(): change.call(-1))
	row.add_child(prev)
	var v := UiStyle.label("", 7, UiStyle.BROWN)
	v.custom_minimum_size.x = 66
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(v)
	var next := UiStyle.small_button(">", 7, true)
	next.name = "Next"
	next.pressed.connect(func(): change.call(1))
	row.add_child(next)
	add_child(row)
	_rows[key] = v


func refresh() -> void:
	_rows.enabled.text = "3D" if Graphics3D.enabled else "2D clássico"
	_rows.preset.text = Graphics3D.PRESET_LABELS[Graphics3D.preset]
	_rows.resolution.text = "Atual" if Graphics3D.resolution == Vector2i.ZERO else "%d x %d" % [Graphics3D.resolution.x, Graphics3D.resolution.y]
	_rows.render_scale.text = "%d%%" % roundi(Graphics3D.render_scale * 100.0)
	_rows.vegetation.text = "%d%%" % roundi(Graphics3D.vegetation * 100.0)
	for k: String in NAMES:
		_rows[k].text = NAMES[k][1][int(Graphics3D.value(k))]
	_rows.fps.text = "Sem limite" if Graphics3D.fps_limit == 0 else "%d" % Graphics3D.fps_limit
	_rows.vsync.text = "Ligada" if Graphics3D.vsync else "Desligada"
	_rows.camera.text = "1ª pessoa" if Graphics3D.first_person else "3ª pessoa"
	_rows.ui.text = Graphics3D.UI_LABELS[Graphics3D.ui_size]
	_rows.lens.text = "Ligada" if Graphics3D.lens else "Desligada"
	_measure.visible = Graphics3D.enabled
	for k in ["preset", "camera", "ui", "lens", "render_scale", "vegetation"] + NAMES.keys():
		(_rows[k].get_parent() as Control).visible = Graphics3D.enabled


func _commit(video := false) -> void:
	Graphics3D.save_config()
	if video:
		Graphics3D.apply_video()
	elif View3D.current:
		View3D.current.refresh_mode()
	refresh()


func _toggle_mode(_d: int) -> void:
	Graphics3D.enabled = not Graphics3D.enabled
	_commit()


func _change_preset(d: int) -> void:
	var i := Graphics3D.PRESETS.find(Graphics3D.preset)
	Graphics3D.set_preset(Graphics3D.PRESETS[wrapi(i + d, 0, Graphics3D.PRESETS.size()) if i >= 0 else 2])
	_commit()


func _step(key: String, d: float) -> void:
	Graphics3D.set_value(key, snappedf(float(Graphics3D.value(key)) + d, 0.05))
	_commit()


func _toggle_camera() -> void:
	if View3D.current and View3D.current.active:
		View3D.current.rig.set_first_person(not Graphics3D.first_person)
	else:
		Graphics3D.first_person = not Graphics3D.first_person
	_commit()


func _change_ui(d: int) -> void:
	Graphics3D.ui_size = wrapi(Graphics3D.ui_size + d, 0, Graphics3D.UI_BASE.size())
	_commit()


func _toggle_lens() -> void:
	Graphics3D.lens = not Graphics3D.lens
	_commit()


func _change_fps(d: int) -> void:
	var i := Graphics3D.FPS_LIMITS.find(Graphics3D.fps_limit)
	Graphics3D.fps_limit = Graphics3D.FPS_LIMITS[wrapi(i + d, 0, Graphics3D.FPS_LIMITS.size())]
	_commit(true)


func _toggle_vsync() -> void:
	Graphics3D.vsync = not Graphics3D.vsync
	_commit(true)


func _change_resolution(d: int) -> void:
	var list: Array = [Vector2i.ZERO] + Graphics3D.RESOLUTIONS
	Graphics3D.resolution = list[wrapi(list.find(Graphics3D.resolution) + d, 0, list.size())]
	_commit(true)


# --- Medição ------------------------------------------------------------------------

func measure() -> void:
	if _busy:
		return
	_status.visible = true
	if View3D.current == null or not View3D.current.active:
		_status.text = "A medição usa o cenário 3D: abra esta tela pelo menu de pausa, na aldeia."
		return
	_busy = true
	_measure.disabled = true
	var before := Graphics3D.preset
	_status.text = "Medindo..."
	var result := await benchmark(get_viewport(), func(id): _status.text = "Medindo: %s..." % Graphics3D.PRESET_LABELS[id])
	Graphics3D.set_preset(String(result.preset) if result.preset != "" else before)
	Graphics3D.tuned = true
	_commit()
	Graphics3D.apply_video()
	_busy = false
	_measure.disabled = false
	_status.text = "Recomendado: %s (%.1f ms por quadro neste computador, na resolução atual)." % [Graphics3D.PRESET_LABELS[Graphics3D.preset], result.ms]


## Mede os presets do mais alto ao mais baixo e devolve o primeiro que sobra folga
## para 60 quadros; se nenhum, o que passa de 30. {preset, ms, all}
static func benchmark(vp: Viewport, progress := Callable()) -> Dictionary:
	var tree := vp.get_tree()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var all := {}
	var pick := ""
	var ms := 0.0
	for i in range(Graphics3D.PRESETS.size() - 1, -1, -1):
		var id: String = Graphics3D.PRESETS[i]
		if progress.is_valid():
			progress.call(id)
		Graphics3D.set_preset(id)
		View3D.current.apply_quality()
		for k in 20:
			await tree.process_frame
		var times := PackedFloat32Array()
		var t0 := Time.get_ticks_usec()
		var last := t0
		while Time.get_ticks_usec() - t0 < 1200000:
			await tree.process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		times.sort()
		# o 9º decil pesa mais que a média: o que incomoda é o quadro lento
		ms = times[int(times.size() * 0.9)]
		all[id] = ms
		pick = id
		if ms <= TARGET_MS * 0.88:
			break
	if ms > TARGET_MS * 0.88:
		for i in range(Graphics3D.PRESETS.size() - 1, -1, -1):
			var id: String = Graphics3D.PRESETS[i]
			if all.has(id) and all[id] <= FLOOR_MS * 0.8:
				pick = id
				ms = all[id]
				break
	return {"preset": pick, "ms": ms, "all": all}
