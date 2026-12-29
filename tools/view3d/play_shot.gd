extends Node
## Abre a partida de verdade em 3D e fotografa momentos do jogo.
##   godot --path . res://tools/view3d/play_shot.tscn -- <pasta> [momentos] [preset] [LxA] [região]
## Um momento também pode ser um ponto: "x:z:giro:inclinação:distância" (metros e graus).
## "olhos=x:z:giro" fotografa em primeira pessoa. Também vale "fala=<personagem>" (conversa) e "flag=<nome>" (liga uma marca da história).
## "cena=<id>[:intervalo[:zoom de tempo]]" toca uma cena dirigida da região e a fotografa a cada intervalo (s do jogo).
## "ui=<0..2>" muda o tamanho da interface; "olhar1a" passa à primeira pessoa e fica; "depois" fotografa em seguida; "cajado=<peça>" equipa um cajado da feira.
## Rode com APPDATA apontando para uma pasta descartável: a ferramenta cria uma partida.
var game: Node
var out := "user://"
var view: View3D
var player: Player

const SHOTS := ["inicio", "andando", "correndo", "conversa", "poco", "noite", "fogueira", "chuva", "manha", "tarde", "perto", "curral", "casas", "poeira", "nevoa", "primeira", "primeira_curral", "primeira_conversa", "graficos", "cocho", "escolha", "controles", "telas"]


func _ready() -> void:
	# erro no meio do caminho não pode deixar a janela aberta
	# (relógio de verdade: cena acelerada não pode encurtar o prazo)
	get_tree().create_timer(75.0, true, false, true).timeout.connect(func(): get_tree().quit(2))
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	var wanted: Array = Array(a[1].split(",")) if a.size() > 1 and a[1] != "" else SHOTS
	CameraRig3D.allow_capture = false
	get_window().unfocusable = true
	Graphics3D.path = "user://graphics3d_shot.cfg"
	Graphics3D.load_config()
	Graphics3D.set_preset(a[2] if a.size() > 2 else "high")
	Graphics3D.fps_limit = 60
	var size := a[3].split("x") if a.size() > 3 else PackedStringArray(["1280", "720"])
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	GameState.new_game()
	GameState.set_flag("prologue_seen", true)
	GameState.current_map = "res://scenes/maps/%s.tscn" % (a[4] if a.size() > 4 else "canaan_village")
	game = load("res://scenes/core/game.tscn").instantiate()
	add_child(game)
	await wait(0.6)
	view = View3D.current
	player = get_tree().get_first_node_in_group("player")
	if not view.active:
		push_error("play_shot: a versão 3D não ligou")
		get_tree().quit(1)
		return
	view.force_weather = "clear"
	view.force_progress = 0.35
	game.hud.location.visible = false
	await wait(0.4)
	for s: String in wanted:
		if has_method("_shot_" + s):
			await call("_shot_" + s)
		elif s.begins_with("fala="):
			await _talk_to(s.trim_prefix("fala="))
		elif s.begins_with("cena="):
			await _play_scene(s.trim_prefix("cena="))
		elif s.begins_with("gesto="):
			await _gesture(s.trim_prefix("gesto="))
		elif s.begins_with("ui="):
			Graphics3D.ui_size = int(s.trim_prefix("ui="))
			get_window().content_scale_size = Graphics3D.ui_base()
		elif s == "olhar1a":
			# fica em primeira pessoa para o que vier depois
			Graphics3D.first_person = true
			await wait(0.8)
			await snap("olhar1a")
		elif s == "depois":
			await wait(2.5)
			await snap("depois")
		elif s.begins_with("cajado="):
			var id := s.trim_prefix("cajado=")
			GameState.set_flag("market:owned:" + id, true)
			Market.equip(id)
			await wait(0.4)
			for i in 2:
				view.rig._yaw_t = PI * (0.85 if i == 0 else 0.3)
				view.rig._dist_t = 3.2
				await wait(1.4)
				await snap("cajado_%d" % i)
			hold("move_down")
			await wait(0.7)
			await snap("cajado_andando")
			hold("move_down", false)
		elif s.begins_with("flag="):
			GameState.set_flag(s.trim_prefix("flag="), true)
			await wait(0.6)
		elif s.begins_with("olhos="):
			# "olhos=x:z:giro[:hora]": o ponto visto em primeira pessoa
			var e := s.trim_prefix("olhos=").split_floats(":")
			view.force_progress = e[3] if e.size() > 3 else 0.35
			view.rig.set_first_person(true)
			await put(e[0], e[1], deg_to_rad(e[2]))
			await snap(s.replace("=", "_").replace(":", "_").replace("-", "m"))
			view.rig.set_first_person(false)
		elif ":" in s:
			var p := s.split_floats(":")
			view.force_progress = p[5] if p.size() > 5 else 0.35
			await put(p[0], p[1], deg_to_rad(p[2]), p[3], p[4])
			await snap(s.replace(":", "_").replace("-", "m"))
	get_tree().quit()


func _play_scene(spec: String) -> void:
	var p := spec.split(":")
	var every := float(p[1]) if p.size() > 1 else 6.0
	view.force_weather = ""
	view.force_progress = -1.0
	Engine.time_scale = float(p[2]) if p.size() > 2 else 3.0
	if not game.play_scene(p[0]):
		push_error("play_shot: a cena %s não tocou" % p[0])
	var i := 0
	while game.scene_director.is_playing():
		await wait(every)
		if game.scene_director.is_playing():
			await snap("cena_%s_%02d" % [p[0], i])
			i += 1
	Engine.time_scale = 1.0


## "gesto=<nome>[:<momento 0..1>]": o viajante faz o gesto onde está, por fora e pelos olhos dele.
func _gesture(spec: String) -> void:
	var p := spec.split(":")
	var k := float(p[1]) if p.size() > 1 else 0.45
	for first: bool in [false, true]:
		view.rig.set_first_person(first)
		if not first:
			view.rig.set_orbit(view.traveler.rotation.y + 0.9, 14.0, 3.6)
		else:
			view.rig.set_orbit(view.traveler.rotation.y + PI)
		await wait(0.7)
		if p[0] == "draw":
			view.hands._well = Vector3(30, view.scene.height_at(30, 21), 21)
		if p[0] == "gather":
			view.hands._item.mesh = view._prop_meshes.wool
		view.hands.play(p[0], view.hands._well if p[0] == "draw" else Vector3.INF)
		await wait(view.hands._length * k if not p[0] in Hands3D.HELD else 1.6)
		await snap("%s_%s" % [p[0], "olhos" if first else "fora"])
		view.hands.stop()
		await wait(0.4)
	view.rig.set_first_person(false)


## O poço de verdade: a missão ativa, o cântaro na bolsa e a conversa que o enche.
func _shot_puxar() -> void:
	QuestManager.start_quest("canaan_wells", true)
	for first: bool in [false, true]:
		view.rig.set_first_person(first)
		Inventory.add("clay_jar")
		await put(30.1, 22.1, 0.9, 16.0, 4.2)
		if first:
			view.rig.set_orbit(0.0)
			await wait(0.5)
		var well: Interactable = null
		for n in get_tree().get_nodes_in_group("interactable"):
			if (n as Interactable).dialogue_id == "well_examine":
				well = n
		player.detector.focus_changed.emit(well)
		well.interact(player)
		var who := "olhos" if first else "fora"
		await wait(1.8)
		await snap("poco_desce_" + who)
		while DialogueManager.is_active() and Inventory.count("clay_jar_full") == 0:
			DialogueManager.advance()
			await wait(0.1)
		await wait(2.4)
		await snap("poco_sobe_" + who)
		await _finish_talk()
		Inventory.remove("clay_jar_full")
		# fecha o cartão de descoberta que a conversa abriu
		for i in 6:
			var e := InputEventAction.new()
			e.action = "interact"
			e.pressed = true
			Input.parse_input_event(e)
			await wait(0.35)
		await _finish_talk()
		view.hands.stop()
	view.rig.set_first_person(false)


## Conversa com qualquer personagem da região, em terceira pessoa.
func _talk_to(who: String) -> void:
	for n: NPC in get_tree().get_nodes_in_group("npc"):
		if n.character_id == who and n.visible:
			await put(n.global_position.x / 16.0 + 0.2, n.global_position.y / 16.0 + 1.2)
			n.interactable.interact(player)
			await wait(1.6)
			await snap("fala_" + who)
			await _finish_talk()
			return
	push_error("play_shot: ninguém chamado %s nesta região" % who)


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func put(x: float, z: float, yaw := 0.0, pitch := 27.0, dist := 7.2) -> void:
	player.global_position = Vector2(x, z) * 16.0
	view.traveler.snap()
	view.rig.set_orbit(yaw, pitch, dist)
	view.rig.snap_to(view.traveler.position)
	await wait(0.5)


func hold(action: String, on := true) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func snap(label: String) -> void:
	while game.hud._card_open:
		game.hud._close_card()
		await wait(0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/p_%s.jpg" % [out, label], 0.9)
	var vp := get_viewport().get_viewport_rid()
	var n := 0
	var t := 0
	for k in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		n += RenderingServer.viewport_get_render_info(vp, k, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		t += RenderingServer.viewport_get_render_info(vp, k, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	print("%s: %d fps, %d desenhos, %d triângulos, %d personagens" % [label, Engine.get_frames_per_second(), n, t, view.actors.size()])


func _shot_inicio() -> void:
	await put(30, 26.2)
	await snap("inicio")


func _shot_andando() -> void:
	await put(24, 20.0, 0.6)
	hold("move_up")
	await wait(0.9)
	await snap("andando")
	hold("move_up", false)


## Passada em quatro instantes, de costas e de frente (é onde se vê se as pernas abrem).
func _shot_passada() -> void:
	for front: bool in [false, true]:
		await put(30, 24.0, 0.0, 12.0, 3.4)
		hold("move_down" if front else "move_up")
		await wait(0.7)
		for i in 4:
			await wait(0.16)
			await snap("passada_%s_%d" % ["frente" if front else "costas", i])
		hold("move_down" if front else "move_up", false)
		await wait(0.3)


func _shot_correndo() -> void:
	await put(34, 20.0, -0.9, 18.0, 4.2)
	hold("move_up")
	hold("run")
	await wait(0.75)
	await snap("correndo")
	hold("run", false)
	hold("move_up", false)
	await wait(0.3)


func _shot_conversa() -> void:
	var npc: NPC = null
	for n in get_tree().get_nodes_in_group("npc"):
		if (n as NPC).character_id == "adina":
			npc = n
	await put(npc.global_position.x / 16.0 + 0.2, npc.global_position.y / 16.0 + 1.1)
	npc.interactable.interact(player)
	await wait(1.6)
	await snap("primeira_conversa" if Graphics3D.first_person else "conversa")
	DialogueManager.call("end") if DialogueManager.has_method("end") else null
	for i in 12:
		if not DialogueManager.is_active():
			break
		var e := InputEventAction.new()
		e.action = "interact"
		e.pressed = true
		Input.parse_input_event(e)
		await wait(0.2)


func _shot_poco() -> void:
	await put(30.9, 22.4, 0.5, 22.0, 5.0)
	await wait(0.4)
	await snap("poco")


func _shot_noite() -> void:
	view.force_progress = 0.88
	await put(16.4, 27.0, 0.35, 16.0, 6.4)
	await snap("noite")
	view.force_progress = 0.35


func _shot_fogueira() -> void:
	view.force_progress = 0.88
	await put(16.0, 25.8, 0.9, 12.0, 3.6)
	await snap("fogueira")
	view.force_progress = 0.35


func _shot_chuva() -> void:
	view.force_weather = "rain"
	await put(33, 27.0, -0.5, 18.0, 6.2)
	await wait(4.0)
	await snap("chuva")
	view.force_weather = "clear"
	await wait(3.0)


func _shot_poeira() -> void:
	view.force_weather = "dust"
	await put(30, 18.0, 0.8, 14.0, 6.2)
	await wait(4.0)
	await snap("poeira")
	view.force_weather = "clear"
	await wait(3.0)


## Etapa 3: pó do passo, gotas no chão, fagulhas, vapor e bruma da manhã. Vale em qualquer região.
func _shot_particulas() -> void:
	view.force_progress = 0.35
	view.rig._dist_t = 3.4
	view.rig._pitch_t = 14.0
	Input.action_press("run")
	hold("move_right")
	await wait(0.9)
	await snap("po")
	hold("move_right", false)
	Input.action_release("run")
	await wait(0.8)
	await snap("pegadas")
	view.force_weather = "rain"
	await wait(5.0)
	await snap("gotas")
	view.force_weather = "clear"
	view.rig._dist_t = 11.0
	view.force_progress = 0.04
	await wait(6.0)
	await snap("bruma")
	view.force_progress = 0.35


## Feixes entre as copas: contra o sol e a favor, de manhã e à tarde, no ponto com mais árvores.
func _shot_feixes() -> void:
	var best := Vector3.ZERO
	var most := -1
	for t: Array in view.scene.trees_near(view.traveler.position, 45.0, 60):
		var n := view.scene.trees_near(t[0], 9.0, 20).size()
		if n > most:
			most = n
			best = t[0]
	for p: float in [0.05, 0.62]:
		view.force_progress = p
		var sun := SkyLight3D.sun_dir("morning" if p < 0.3 else "evening")
		var yaw := atan2(-sun.x, -sun.z)
		await put(best.x - sun.x * 5.0, best.z - sun.z * 5.0, yaw + 0.25, 10.0, 5.5)
		await wait(1.2)
		await snap("feixes_%s_contra" % ("manha" if p < 0.3 else "tarde"))
		await put(best.x - sun.x * 5.0, best.z - sun.z * 5.0, yaw + PI * 0.55, 14.0, 7.0)
		await wait(1.0)
		await snap("feixes_%s_lado" % ("manha" if p < 0.3 else "tarde"))
	view.force_progress = 0.35


## A primeira fogueira da região, de perto, de dia e à noite.
func _shot_brasa() -> void:
	if view.fx.fires.is_empty():
		push_error("play_shot: não há fogueira aqui")
		return
	var at: Vector3 = view.fx.fires[0].at
	for p: float in [0.35, 0.88]:
		view.force_progress = p
		await put(at.x, at.z + 1.5, 0.5, 10.0, 2.6)
		await wait(1.0)
		await snap("brasa_%s" % ("dia" if p < 0.5 else "noite"))
	view.force_progress = 0.35


## Sombras de nuvem no chão, do alto e em dois instantes: as manchas têm de ter andado.
func _shot_nuvens() -> void:
	view.force_weather = "clouds"
	await put(30, 27.0, 0.3, 24.0, 12.0)
	await wait(3.5)
	await snap("nuvens_0")
	await wait(4.0)
	await snap("nuvens_1")
	view.rig.set_first_person(true)
	view.rig.set_orbit(0.3, -14.0)
	await wait(0.6)
	await snap("nuvens_ceu_0")
	await wait(10.0)
	await snap("nuvens_ceu_1")
	view.rig.set_first_person(false)
	view.force_weather = "clear"
	await wait(3.0)


func _shot_nevoa() -> void:
	view.force_weather = "mist"
	view.force_progress = 0.05
	await put(20, 22.0, 0.4, 12.0, 6.2)
	await wait(4.0)
	await snap("nevoa")
	view.force_weather = "clear"
	view.force_progress = 0.35
	await wait(3.0)


func _shot_manha() -> void:
	view.force_progress = 0.05
	await put(37.5, 12.4, -0.5, 14.0, 6.2)
	await snap("manha")
	view.force_progress = 0.35


func _shot_tarde() -> void:
	view.force_progress = 0.65
	await put(30, 29.0, 0.2, 12.0, 6.6)
	await snap("tarde")
	view.force_progress = 0.35


func _shot_perto() -> void:
	await put(29.0, 26.0, PI - 0.5, 6.0, 2.6)
	await snap("perto")


func _shot_primeira() -> void:
	await put(30.0, 27.5, 0.12)
	Graphics3D.first_person = true
	await wait(0.6)
	hold("move_up")
	await wait(0.5)
	await snap("primeira")
	hold("move_up", false)
	Graphics3D.first_person = false


func _shot_primeira_curral() -> void:
	await put(30.0, 30.2, PI - 0.25)
	Graphics3D.first_person = true
	view.rig.look_by(Vector2(0, 60))
	await wait(0.6)
	await snap("primeira_curral")
	Graphics3D.first_person = false


func _shot_primeira_conversa() -> void:
	Graphics3D.first_person = true
	await _shot_conversa()
	Graphics3D.first_person = false


func _shot_graficos() -> void:
	await put(30, 26.2)
	for n in game.get_children():
		if n is PerfOverlay:
			n.toggle()
	await wait(0.8)
	game.pause_menu.open()
	game.pause_menu._open_graphics()
	for i in 6:
		await get_tree().process_frame
	await snap("graficos")
	game.pause_menu._close_graphics()
	game.pause_menu.close()


func _key(action: String) -> void:
	for on in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.05)


func _finish_talk() -> void:
	for i in 30:
		if not DialogueManager.is_active():
			return
		await _key("interact")
		await wait(0.12)


## Três cântaros no bebedouro: a mesma conversa e os mesmos itens da missão.
func _shot_cocho_olhos() -> void:
	QuestManager.start_quest("canaan_wells", true)
	view.rig.set_first_person(true)
	await put(27.7, 33.1)
	Inventory.add("clay_jar_full", 1)
	view.map.find_object("examinable", "canaan_trough").get_node("Interactable").interact(player)
	await wait(1.6)
	await snap("cocho_olhos")
	await _finish_talk()
	view.rig.set_first_person(false)


func _shot_cocho() -> void:
	QuestManager.start_quest("canaan_wells", true)
	for n in 3:
		await put(27.7, 33.1, [0.55, 0.55, 1.75][n], [30.0, 30.0, 14.0][n], [3.2, 3.2, 2.6][n])
		Inventory.add("clay_jar_full", 1)
		if n == 0:
			await snap("cocho_seco")
		view.map.find_object("examinable", "canaan_trough").get_node("Interactable").interact(player)
		if n > 0:
			for t in 4:
				await wait([0.75, 0.55, 0.5, 0.7][t])
				await snap("cocho_%d_%d" % [n + 1, t])
		else:
			await wait(3.2)
		await _finish_talk()
		await wait(0.8)
		await snap("cocho_%d_fim" % (n + 1))


## Conversa com opções: o pior caso para o tamanho da caixa.
func _shot_escolha() -> void:
	await put(24, 20.0, 0.6)
	var most := 0
	for n in get_tree().get_nodes_in_group("npc"):
		if (n as NPC).character_id == "ezer":
			await put(n.global_position.x / 16.0 + 0.2, n.global_position.y / 16.0 + 1.1)
			(n as NPC).interactable.interact(player)
	var box := game.find_child("DialogueBox", true, false).choices_box as Control
	for i in 14:
		await wait(0.35)
		if box.visible:
			most = box.get_child_count()
			break
		await _key("interact")
	await wait(0.4)
	print("opções na tela: %d" % most)
	await snap("escolha")
	await _finish_talk()


func _shot_controles() -> void:
	await put(30, 26.2)
	game.pause_menu.open()
	await wait(0.2)
	await snap("pausa")
	game.pause_menu._open_controls()
	await wait(0.2)
	await snap("controles")
	game.pause_menu._close_controls()
	game.pause_menu.close()


func _shot_telas() -> void:
	await put(30, 26.2)
	for s in [["diario", "journal"], ["bolsa", "inventory_screen"], ["mapa", "scripture_map"]]:
		var screen: Node = game.get(s[1])
		screen.open()
		await wait(0.7)
		await snap(s[0])
		screen.close()
		await wait(0.2)


func _shot_curral() -> void:
	await put(30.5, 33.5, 0.7, 24.0, 7.2)
	await snap("curral")


func _shot_casas() -> void:
	await put(38, 11.0, 0.15, 14.0, 6.0)
	await snap("casas")
