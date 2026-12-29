class_name PerfOverlay
extends CanvasLayer
## Painel de desempenho do desenvolvedor (F4): quadros por segundo, tempo de CPU e
## GPU, memória, chamadas de desenho, triângulos e entidades. Só mede enquanto
## está aberto, porque a medição de GPU também custa.

const KEEP := 120

var _label := Label.new()
var _box := PanelContainer.new()
var _times := PackedFloat32Array()
var _cpu := 0.0
var _gpu := 0.0
var _left := 0.0
var _from := 0
## Tempo de lógica do quadro: do começo do processamento até o começo do desenho.
static var logic_ms := 0.0


func _ready() -> void:
	name = "PerfOverlay"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.05, 0.05, 0.78)
	s.set_content_margin_all(4)
	_box.add_theme_stylebox_override("panel", s)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", load(UiStyle.READING_FONT))
	_label.add_theme_font_size_override("font_size", 6)
	_label.add_theme_color_override("font_color", Color("D8E6D0"))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_label)
	add_child(_box)
	_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_box.position.y = 4
	visible = false
	get_tree().process_frame.connect(func(): _from = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)


func _on_pre_draw() -> void:
	if _from > 0:
		logic_ms = (Time.get_ticks_usec() - _from) / 1000.0


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F4 and not event.alt_pressed:
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	visible = not visible
	_times.clear()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible)


func _process(delta: float) -> void:
	if not visible:
		return
	_times.append(delta)
	if _times.size() > KEEP:
		_times.remove_at(0)
	var m := sample(get_viewport())
	_cpu = lerpf(_cpu, m.cpu, 0.1)
	_gpu = lerpf(_gpu, m.gpu, 0.1)
	_left -= delta
	if _left > 0.0:
		return
	_left = 0.25
	var sorted := _times.duplicate()
	sorted.sort()
	var total := 0.0
	for t in _times:
		total += t
	var avg := total / maxf(_times.size(), 1.0)
	var worst := sorted[int(sorted.size() * 0.99)] if not sorted.is_empty() else 0.0
	var v := View3D.current
	var ents := 0
	if v and v.active:
		for a in v.actors:
			ents += int(a.visible)
	var size := get_viewport().get_visible_rect().size
	var win := get_window().size
	_label.text = "\n".join([
		"%d FPS   média %.1f ms   pior 1%% %.1f ms" % [Engine.get_frames_per_second(), avg * 1000.0, worst * 1000.0],
		"CPU %.2f ms   GPU %s" % [_cpu, "%.2f ms" % _gpu if _gpu > 0.0 else "n/d neste driver"],
		"desenhos %d   triângulos %s" % [m.draws, _k(m.tris)],
		"  sombra: %d desenhos, %s triângulos" % [m.shadow_draws, _k(m.shadow_tris)],
		"memória do jogo %d MB   vídeo %d MB" % [m.ram / 1048576, m.vram / 1048576],
		"personagens %d   nós %d" % [ents, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)],
		"%dx%d (escala %d%%)   %s   qualidade %s" % [win.x, win.y, roundi(get_viewport().scaling_3d_scale * 100.0), "3D" if v and v.active else "2D", Graphics3D.PRESET_LABELS.get(Graphics3D.preset, "?")],
		RenderingServer.get_video_adapter_name(),
	])
	_box.reset_size()
	_box.position = Vector2(size.x - _box.size.x - 4.0, 4.0)


static func _k(n: int) -> String:
	return "%.1f mil" % (n / 1000.0) if n < 1000000 else "%.2f mi" % (n / 1000000.0)


## Números do último quadro. gpu = 0 quando o driver não informa.
static func sample(vp: Viewport) -> Dictionary:
	var rid := vp.get_viewport_rid()
	var seen := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var shade := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var d := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	var p := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
	return {
		"cpu": RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu() + logic_ms + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"gpu": RenderingServer.viewport_get_measured_render_time_gpu(rid),
		"draws": RenderingServer.viewport_get_render_info(rid, seen, d), "tris": RenderingServer.viewport_get_render_info(rid, seen, p),
		"shadow_draws": RenderingServer.viewport_get_render_info(rid, shade, d), "shadow_tris": RenderingServer.viewport_get_render_info(rid, shade, p),
		"ram": OS.get_static_memory_usage(), "vram": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)),
	}
