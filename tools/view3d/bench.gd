extends Node
## Mede o jogo 3D de verdade (partida aberta, moradores, interface) num roteiro fixo
## e grava os números. Sem vsync e sem limite de quadros.
##   godot --path . res://tools/view3d/bench.tscn -- <saida.json> <presets csv> <LxA> [segundos por ponto] [região] [tempo] [hora 0..1]
## Com "cena=<id>[:marca]" no lugar do tempo, mede quadro a quadro a cena dirigida inteira (relógio 6x).
## Rode com APPDATA apontando para uma pasta descartável e nada pesado ao lado.
const SPOTS := {"canaan_village": [
	# x, z, giro, inclinação, distância, primeira pessoa
	["praca", 30.0, 27.5, 0.0, 27.0, 7.2, false], ["casas", 38.0, 12.5, 0.1, 22.0, 7.2, false],
	["curral", 30.5, 33.0, 0.5, 27.0, 7.2, false], ["olival", 48.0, 20.5, 0.2, 18.0, 7.2, false],
	["bosque", 12.0, 34.0, 0.4, 24.0, 7.2, false], ["praca_1a_pessoa", 30.0, 28.5, 0.1, 27.0, 7.2, true],
], "caravan_road": [
	["entrada", 5.0, 18.5, -1.2, 22.0, 7.2, false], ["pouso", 25.5, 19.0, 0.2, 24.0, 7.2, false],
	["alto", 33.0, 12.5, 0.0, 14.0, 7.2, false], ["bosque_sul", 20.0, 30.0, 0.3, 22.0, 7.2, false],
	["descida", 47.0, 20.5, 1.1, 18.0, 7.2, false], ["estrada_1a_pessoa", 40.0, 13.5, 1.6, 27.0, 7.2, true],
], "dothan": [
	["entrada", 6.0, 20.5, -1.2, 22.0, 7.2, false], ["acampamento", 27.0, 10.5, 0.1, 24.0, 7.2, false],
	["curral", 35.5, 28.5, 0.3, 26.0, 7.2, false], ["cisterna", 49.0, 17.0, 0.2, 20.0, 7.2, false],
	["bosque_sul", 16.0, 34.0, 0.3, 22.0, 7.2, false], ["acampamento_1a_pessoa", 28.0, 12.0, 0.1, 27.0, 7.2, true],
], "hill_path": [
	["entrada", 5.0, 31.5, -1.2, 22.0, 7.2, false], ["nascente", 19.5, 22.0, 0.2, 24.0, 7.2, false],
	["pouso", 24.0, 30.0, 0.2, 24.0, 7.2, false], ["alto", 41.0, 11.0, 3.0, 14.0, 7.2, false],
	["bosque_sul", 17.0, 36.0, 0.3, 22.0, 7.2, false], ["alto_1a_pessoa", 41.0, 11.0, 3.0, 27.0, 7.2, true],
], "bethlehem_hills": [
	["aldeia", 3.0, 22.0, 4.7, 22.0, 7.2, false],
	["aprisco", 40.0, 33.0, 0.0, 22.0, 7.2, false],
	["ribeiro", 48.0, 14.0, 5.8, 22.0, 7.2, false],
	["olival", 29.0, 28.0, 0.3, 22.0, 7.2, false],
	["caminho_1a", 41.0, 22.0, 4.7, 22.0, 7.2, true],
], "bethlehem_fields": [
	["portao", 32.0, 12.0, 0.0, 22.0, 7.2, false],
	["cevada", 24.0, 30.0, 5.8, 22.0, 7.2, false],
	["eira", 50.0, 28.0, 0.3, 22.0, 7.2, false],
	["olival", 57.0, 15.0, 0.0, 22.0, 7.2, false],
	["campo_1a", 24.0, 26.0, 1.6, 22.0, 7.2, true],
], "bethlehem_night": [
	["fogo", 30.0, 24.0, 0.0, 22.0, 7.2, false],
	["aprisco", 20.0, 20.0, 0.4, 22.0, 7.2, false],
	["casas", 45.0, 16.0, 5.8, 22.0, 7.2, false],
	["campo_1a", 30.0, 26.0, 3.1, 22.0, 7.2, true],
], "galilee_shore": [
	["casas", 22.0, 9.0, 0.0, 22.0, 7.2, false],
	["praia", 14.0, 20.0, 0.3, 22.0, 7.2, false],
	["pier", 32.0, 27.0, 3.1, 14.0, 7.2, false],
	["lago_1a", 20.0, 22.0, 3.5, 22.0, 7.2, true],
], "sea_camp": [
	["acampamento", 20.0, 54.0, 0.0, 20.0, 9.0, false],
	["fogueira", 33.0, 55.0, 0.5, 22.0, 9.0, false],
	["rebanho", 46.0, 55.0, 5.2, 18.0, 9.0, false],
	["mar_1a", 30.0, 44.0, 0.0, 22.0, 7.2, true],
], "sin_desert": [
	["tendas", 8.0, 27.0, 4.7, 22.0, 7.2, false],
	["centro", 24.0, 28.0, 0.0, 25.0, 10.0, false],
	["sul", 30.0, 33.0, 3.1, 22.0, 7.2, false],
	["centro_1a", 20.0, 26.0, 5.2, 22.0, 7.2, true],
], "egypt_house": [
	["patio", 22.0, 20.0, 0.0, 22.0, 7.2, false],
	["portao", 22.0, 29.0, 0.0, 20.0, 12.0, false],
	["celeiro", 51.0, 21.0, 0.0, 22.0, 7.2, false],
	["rio", 30.0, 32.0, 3.1, 14.0, 7.2, false],
	["patio_1a", 22.0, 24.0, 0.0, 22.0, 7.2, true],
], "egypt_granaries": [
	["silos", 22.0, 20.0, 0.0, 22.0, 7.2, false],
	["patio", 32.0, 24.0, 0.0, 22.0, 7.2, false],
	["rio", 30.0, 32.0, 3.1, 14.0, 7.2, false],
	["patio_1a", 32.0, 24.0, 0.0, 22.0, 7.2, true],
], "canaan_ezer_house": [
	["sala", 10.0, 8.0, 0.0, 22.0, 7.2, false],
	["sala_1a", 10.0, 11.0, 0.0, 22.0, 7.2, true],
]}
var view: View3D
var player: Player


func _ready() -> void:
	get_tree().create_timer(110.0, true, false, true).timeout.connect(func(): get_tree().quit(2))
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var presets := a[1].split(",")
	var size := a[2].split("x")
	var secs := float(a[3]) if a.size() > 3 else 1.2
	CameraRig3D.allow_capture = false
	Graphics3D.path = "user://graphics3d_bench.cfg"
	Graphics3D.load_config()
	Graphics3D.fps_limit = 0
	Graphics3D.vsync = false
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	GameState.new_game()
	GameState.set_flag("prologue_seen", true)
	var region: String = a[4] if a.size() > 4 else "canaan_village"
	GameState.current_map = "res://scenes/maps/%s.tscn" % region
	var t0 := Time.get_ticks_msec()
	var game: Node = load("res://scenes/core/game.tscn").instantiate()
	add_child(game)
	var load_ms := Time.get_ticks_msec() - t0
	Graphics3D.apply_video()
	await get_tree().create_timer(1.0).timeout
	view = View3D.current
	player = get_tree().get_first_node_in_group("player")
	if a.size() > 5 and a[5].begins_with("cena="):
		await _bench_scene(game, a[5].trim_prefix("cena=").split(":"), presets, out)
		return
	view.force_weather = a[5] if a.size() > 5 else "clear"
	view.force_progress = float(a[6]) if a.size() > 6 else 0.35
	if a.size() > 5:
		# o tempo entra aos poucos
		await get_tree().create_timer(6.0).timeout
	var vp := get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var res := {"gpu": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(), "window": "%dx%d" % [get_window().size.x, get_window().size.y], "load_ms": load_ms, "presets": {}}
	for p in presets:
		Graphics3D.set_preset(p)
		view.apply_quality()
		var all := PackedFloat32Array()
		var row := {"spots": {}}
		var gpu := 0.0
		var cpu := 0.0
		var logic := 0.0
		var n := 0
		var draws := 0
		var tris := 0
		var shadow := 0
		for s in SPOTS[region]:
			player.global_position = Vector2(s[1], s[2]) * 16.0
			view.traveler.snap()
			Graphics3D.first_person = s[6]
			view.rig.set_orbit(s[3], s[4], s[5])
			view.rig.snap_to(view.traveler.position)
			for i in 12:
				await get_tree().process_frame
			var times := PackedFloat32Array()
			var from := Time.get_ticks_usec()
			var last := from
			while Time.get_ticks_usec() - from < secs * 1000000.0:
				# gira devagar: a troca de detalhe das árvores entra na conta
				view.rig._yaw_t += 0.004
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				times.append((now - last) / 1000.0)
				last = now
				var m := PerfOverlay.sample(vp)
				gpu += m.gpu
				logic += PerfOverlay.logic_ms
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
				n += 1
				draws = maxi(draws, m.draws)
				tris = maxi(tris, m.tris)
				shadow = maxi(shadow, m.shadow_tris)
			all.append_array(times)
			row.spots[s[0]] = snappedf(_mean(times), 0.01)
		all.sort()
		row.ms = snappedf(_mean(all), 0.01)
		row.fps = snappedf(1000.0 / _mean(all), 0.1)
		row.p99_ms = snappedf(all[int(all.size() * 0.99)], 0.01)
		row.gpu_ms = snappedf(gpu / n, 0.01)
		row.render_cpu_ms = snappedf(cpu / n, 0.01)
		row.logic_ms = snappedf(logic / n, 0.01)
		row.draws = draws
		row.tris = tris
		row.shadow_tris = shadow
		row.vram_mb = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576
		res.presets[p] = row
		print("%s %s: %.1f FPS (%.2f ms; pior 1%% %.2f) GPU %.2f CPU desenho %.2f lógica %.2f | %d desenhos %dk tri +%dk sombra | %s" % [res.window, p, row.fps, row.ms, row.p99_ms, row.gpu_ms, row.render_cpu_ms, row.logic_ms, draws, tris / 1000, shadow / 1000, row.spots])
	var o := []
	if OS.has_feature("windows"):
		OS.execute("powershell", ["-NoProfile", "-Command", "$p=Get-Process -Id %d; [int]($p.WorkingSet64/1MB); [int]($p.PeakWorkingSet64/1MB)" % OS.get_process_id()], o)
		var mb := String(o[0]).split("\n", false)
		res.ram_mb = int(mb[0])
		res.ram_peak_mb = int(mb[1])
	print("%s | RAM %s MB (pico %s) | vídeo %d MB | carga %d ms" % [res.gpu, res.get("ram_mb"), res.get("ram_peak_mb"), res.presets[presets[-1]].vram_mb, load_ms])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "\t"))
	f.close()
	get_tree().quit()


func _bench_scene(game: Node, what: PackedStringArray, presets: PackedStringArray, out: String) -> void:
	var vp := get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	if what.size() > 1:
		GameState.set_flag(what[1], true)
	var res := {}
	for p in presets:
		Graphics3D.set_preset(p)
		view.apply_quality()
		await get_tree().create_timer(1.0).timeout
		Engine.time_scale = 6.0
		var data: Dictionary = game.scene_director.database.get_scene(what[0])
		game.scene_director.play_data(data.merged({"repeatable": true}, true), view.map)
		var times := PackedFloat32Array()
		var gpu := 0.0
		var last := Time.get_ticks_usec()
		while game.scene_director.is_playing():
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
			gpu += PerfOverlay.sample(vp).gpu
		Engine.time_scale = 1.0
		times.sort()
		var ms := _mean(times)
		res[p] = {"fps": 1000.0 / ms, "p99_ms": times[int(times.size() * 0.99)], "gpu_ms": gpu / times.size()}
		print("cena %s %s: %.1f FPS (%.2f ms; pior 1%% %.2f) GPU %.2f, %d quadros" % [what[0], p, 1000.0 / ms, ms, res[p].p99_ms, res[p].gpu_ms, times.size()])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "\t"))
	f.close()
	get_tree().quit()


func _mean(v: PackedFloat32Array) -> float:
	var t := 0.0
	for x in v:
		t += x
	return t / maxf(v.size(), 1.0)
