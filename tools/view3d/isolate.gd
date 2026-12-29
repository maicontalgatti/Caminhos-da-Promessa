extends Node
## Quanto custa cada parte da cena: desliga uma de cada vez e mede a GPU.
##   godot --path . res://tools/view3d/isolate.tscn -- <preset> <LxA>
var view: View3D


func _ready() -> void:
	get_tree().create_timer(100.0).timeout.connect(func(): get_tree().quit(2))
	var a := OS.get_cmdline_user_args()
	var size := a[1].split("x")
	CameraRig3D.allow_capture = false
	Graphics3D.path = "user://graphics3d_bench.cfg"
	Graphics3D.load_config()
	Graphics3D.set_preset(a[0])
	Graphics3D.fps_limit = 0
	Graphics3D.vsync = false
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	GameState.new_game()
	GameState.set_flag("prologue_seen", true)
	GameState.current_map = "res://scenes/maps/canaan_village.tscn"
	var game: Node = load("res://scenes/core/game.tscn").instantiate()
	add_child(game)
	Graphics3D.apply_video()
	await get_tree().create_timer(1.0).timeout
	view = View3D.current
	view.force_weather = "clear"
	view.force_progress = 0.35
	var player := get_tree().get_first_node_in_group("player") as Player
	var vp := get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var s := view.scene
	var parts := {
		"terreno": [s.get_node("Terrain")], "casas e objetos": [s.get_node("Static")],
		"arvores perto": [], "arvores medias": [], "vegetacao longe": [s.get_node("Tree_far"), s.get_node("Tree_hills")], "arbustos": [], "capim": [],
		"personagens": view.actors, "efeitos": [view.fx], "interface": [game.hud, view.overlay],
	}
	for c in s.get_children():
		var n := String(c.name)
		if n.begins_with("Tree_") and n.ends_with("_0"):
			parts["arvores perto"].append(c)
		elif n.begins_with("Tree_") and n.ends_with("_1"):
			parts["arvores medias"].append(c)
		elif n.begins_with("Bush"):
			parts.arbustos.append(c)
		elif n.begins_with("Grass"):
			parts.capim.append(c)
	for spot in [["praca", 30.0, 27.5, 0.0, 27.0], ["bosque", 17.0, 7.5, 0.6, 20.0]]:
		player.global_position = Vector2(spot[1], spot[2]) * 16.0
		view.traveler.snap()
		view.rig.set_orbit(spot[3], spot[4])
		view.rig.snap_to(view.traveler.position)
		await _gpu(vp, 0.4)
		var base := await _gpu(vp, 0.8)
		var line := "%s: tudo %.2f ms" % [spot[0], base]
		for k: String in parts:
			view.set_process(false)
			var kept := []
			for n in parts[k]:
				kept.append(n.visible)
				n.visible = false
			var t := await _gpu(vp, 0.6)
			for i in parts[k].size():
				parts[k][i].visible = kept[i]
			view.set_process(true)
			line += " | %s %+.2f" % [k, base - t]
		var env := view.sky.env
		env.background_mode = Environment.BG_COLOR
		line += " | ceu %+.2f" % (base - await _gpu(vp, 0.6))
		env.background_mode = Environment.BG_SKY
		view.visible = false
		line += " | tudo escondido resta %.2f" % await _gpu(vp, 0.6)
		view.visible = true
		# o que custaria o quadro intermediário (curva do motor) e a escala 3D reduzida
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		line += " | curva do motor %+.2f" % (await _gpu(vp, 0.6) - base)
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		var scale := vp.scaling_3d_scale
		vp.scaling_3d_scale = 0.75
		line += " | escala 0.75 %+.2f" % (await _gpu(vp, 0.6) - base)
		vp.scaling_3d_scale = scale
		vp.disable_3d = true
		line += " | sem 3D resta %.2f" % await _gpu(vp, 0.6)
		vp.disable_3d = false
		print(line)
	get_tree().quit()


func _gpu(vp: Viewport, secs: float) -> float:
	for i in 6:
		await get_tree().process_frame
	var t := 0.0
	var n := 0
	var from := Time.get_ticks_usec()
	while Time.get_ticks_usec() - from < secs * 1000000.0:
		await get_tree().process_frame
		t += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
		n += 1
	return t / n
