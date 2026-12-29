extends RefCounted
## Camada 3D (scripts/view3d): cenário em dia com o mapa 2D, predefinições de
## qualidade, luz igual entre arte assada e jogo, montagem e desmontagem sem deixar
## rastro no 2D, primeira pessoa e saves intactos. Roda sem janela: o que se vê na
## tela é conferido por fotos (tools/view3d), não aqui.
## Chamado por tests/test_runner.gd, que fornece check() e as esperas.

const GAME_SCENE := "res://scenes/core/game.tscn"
const TEST_CFG := "user://test_graphics3d.cfg"
const VILLAGE := "res://scenes/maps/canaan_village.tscn"

var r: Node


func _init(runner: Node) -> void:
	r = runner


func check(cond: bool, label: String) -> void:
	r.check(cond, label)


func wait(frames: int) -> void:
	await r._wait_physics(frames)


func begin() -> void:
	Graphics3D.path = TEST_CFG
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	Graphics3D.reset()


func finish() -> void:
	Graphics3D.force_headless = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	Graphics3D.path = Graphics3D.PATH
	Graphics3D.reset()


func test_layout_matches_2d() -> void:
	for region: String in View3D.REGIONS:
		var folder: String = View3D.REGIONS[region]
		check(RegionScene3D.exists_for(folder), "cenário 3D de %s existe" % region)
		var data: Dictionary = (load("res://assets/3d/%s/%s.json" % [folder, folder]) as JSON).data
		var now := View3DLayout.read_map("res://scenes/maps/%s.tscn" % region)
		check(String(data.layout_hash) == String(now.hash),
			"cenário 3D de %s foi gerado do mapa 2D atual (senão: ver docs/3d/ARCHITECTURE_3D.md)" % region)
		if data.get("interior", false):
			continue
		for k in ["hills", "trees", "bushes", "shrubs", "grass", "height"]:
			check(data.has(k), "dados do cenário 3D de %s têm \"%s\"" % [region, k])
	for f in DirAccess.get_files_at("res://scenes/maps"):
		if f.ends_with(".tscn"):
			check(View3D.REGIONS.has(f.get_basename()), "o mapa %s tem cenário 3D" % f.get_basename())
	check(not View3D.available("lugar_nenhum"), "região sem cenário 3D continua no mapa 2D")


func test_presets() -> void:
	for id: String in Graphics3D.PRESETS:
		Graphics3D.set_preset(id)
		check(Graphics3D.matching_preset() == id, "predefinição \"%s\" é reconhecida depois de aplicada" % id)
	Graphics3D.set_preset("low")
	check(Graphics3D.one_pass(), "nível Baixo usa a passada única (sol assado)")
	check(is_equal_approx(Graphics3D.render_scale, 1.0), "nível Baixo não reduz a escala 3D (custa mais do que economiza)")
	Graphics3D.set_preset("medium")
	check(not Graphics3D.one_pass() and Graphics3D.shadows > 0, "nível Médio tem sombra dinâmica")
	Graphics3D.set_value("vegetation", 0.42)
	check(Graphics3D.preset == "custom", "mudar uma opção deixa a predefinição personalizada")
	Graphics3D.first_person = true
	Graphics3D.mouse_speed = 1.4
	Graphics3D.save_config()
	Graphics3D.reset()
	Graphics3D.load_config()
	check(is_equal_approx(Graphics3D.vegetation, 0.42) and Graphics3D.first_person and is_equal_approx(Graphics3D.mouse_speed, 1.4),
		"opções gráficas e de câmera voltam do arquivo")
	var bad := FileAccess.open(TEST_CFG, FileAccess.WRITE)
	bad.store_string("[quality]\npreset=\"inexistente\"\nshadows=99\n")
	bad.close()
	Graphics3D.reset()
	Graphics3D.load_config()
	check(Graphics3D.shadows < Graphics3D.SHADOW_SIZE.size(), "arquivo gráfico com valor inválido é corrigido")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	Graphics3D.reset()


## A sombra assada nos geradores e o sol do jogo precisam apontar para o mesmo lado.
func test_sun_matches_bakes() -> void:
	var re := RegEx.create_from_string("\"(morning|day|evening|night)\": \\(([-.0-9]+), ([-.0-9]+), ([-.0-9]+)\\)")
	for file in ["bl_region.py", "make_hills.py"]:
		var path: String = "res://tools/art3d/" + file
		if not FileAccess.file_exists(path):
			continue
		var line := ""
		for l in FileAccess.get_file_as_string(path).split("\n"):
			if l.begins_with("SUN = "):
				line = l
		var found := re.search_all(line)
		check(found.size() == 4, "%s define o sol das quatro fases" % file)
		for m in found:
			var s: Vector3 = SkyLight3D.LOOK[m.get_string(1)].sun
			check(s.is_equal_approx(Vector3(float(m.get_string(2)), float(m.get_string(3)), float(m.get_string(4)))),
				"sol de \"%s\" em %s igual ao do jogo" % [m.get_string(1), file])


## Joelho dobra para trás e cotovelo para a frente, em todas as animações das pessoas.
func test_joints_bend_like_people() -> void:
	for id in ["traveler", "adina", "ezer", "yaron", "ari", "malik", "ozi", "rafi", "talia", "oren", "naama", "lavi", "keren", "hapu", "shai"]:
		var root: Node3D = (load("res://assets/3d/people/%s.glb" % id) as PackedScene).instantiate()
		r.add_child(root)
		var anim: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
		var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
		var worst_knee := 180.0
		var worst_elbow := 180.0
		var knee := {}
		var elbow := {}
		for a in ["idle", "walk", "run", "talk", "interact", "gather", "pour", "give"] + (["draw", "drink", "warm", "grind", "work", "reap", "look"] if id == "traveler" else []):
			if not anim.has_animation(a):
				check(false, "%s tem a animação %s" % [id, a])
				continue
			anim.play(a)
			knee[a] = 0.0
			elbow[a] = 0.0
			for i in 12:
				anim.seek(anim.get_animation(a).length * i / 12.0, true)
				anim.advance(0.0)
				for s in [".L", ".R"]:
					# frente do corpo = +Z: joelho dobrado leva a canela para trás, cotovelo leva o antebraço para a frente
					var k := -_bend(sk, "thigh" + s, "shin" + s, "foot" + s)
					var e := _bend(sk, "arm" + s, "forearm" + s, "hand" + s)
					worst_knee = minf(worst_knee, k)
					worst_elbow = minf(worst_elbow, e)
					knee[a] = maxf(knee[a], k)
					elbow[a] = maxf(elbow[a], e)
		check(worst_knee > -3.0 and worst_elbow > -3.0, "%s: nenhuma junta dobra ao contrário (joelho %.0f°, cotovelo %.0f°)" % [id, worst_knee, worst_elbow])
		check(knee.get("walk", 0.0) > 45.0 and knee.get("run", 0.0) > 90.0 and elbow.get("run", 0.0) > 70.0,
			"%s: joelhos e cotovelos dobram ao andar e correr (%.0f°, %.0f°, %.0f°)" % [id, knee.get("walk", 0.0), knee.get("run", 0.0), elbow.get("run", 0.0)])
		# andando e correndo, os pés pisam perto da linha do meio
		var apart := 0.0
		for a in ["walk", "run"]:
			anim.play(a)
			for i in 12:
				anim.seek(anim.get_animation(a).length * i / 12.0, true)
				anim.advance(0.0)
				var ankle := {}
				for s in [".L", ".R"]:
					ankle[s] = sk.get_bone_global_pose(sk.find_bone("foot" + s)).origin.x
				apart = maxf(apart, absf(ankle[".L"] - ankle[".R"]))
		check(apart < 0.16, "%s: anda e corre sem abrir as pernas (tornozelos a até %.0f cm)" % [id, apart * 100.0])
		root.queue_free()


## Dobra (graus) no plano do passo entre três ossos; a frente do corpo é +Z.
## Positiva quando a ponta vai para a frente em relação ao osso de cima.
static func _bend(sk: Skeleton3D, a: String, b: String, c: String) -> float:
	var p: Array[Vector3] = []
	for n: String in [a, b, c]:
		var i := sk.find_bone(n)
		p.append(sk.get_bone_global_pose(i if i >= 0 else sk.find_bone(n.replace(".", "_"))).origin)
	var u := p[1] - p[0]
	var v := p[2] - p[1]
	return rad_to_deg(wrapf(atan2(v.z, -v.y) - atan2(u.z, -u.y), -PI, PI))


func test_mouse_speed() -> void:
	Graphics3D.reset()
	var rig := CameraRig3D.new()
	r.add_child(rig)
	rig.set_first_person(true)
	var turned := []
	for v in [0.5, 1.0, 2.0]:
		Graphics3D.set_mouse_speed(v)
		var before := rig.heading()
		rig.look_by(Vector2(100, 0))
		turned.append(absf(before.angle_to(rig.heading())))
	check(is_equal_approx(turned[1], turned[0] * 2.0) and is_equal_approx(turned[2], turned[1] * 2.0), "o olhar gira na proporção da sensibilidade")
	Graphics3D.set_mouse_speed(99.0)
	check(is_equal_approx(Graphics3D.mouse_speed, Graphics3D.MOUSE_RANGE.y), "a sensibilidade tem limite")
	rig.queue_free()
	Graphics3D.set_mouse_speed(1.0)
	var row := MouseSpeedRow.new()
	r.add_child(row)
	row.slider.value = 1.0
	check(is_equal_approx(Graphics3D.mouse_speed, 2.0), "o controle deslizante muda a sensibilidade na hora")
	Graphics3D.reset()
	Graphics3D.load_config()
	check(is_equal_approx(Graphics3D.mouse_speed, 2.0), "a sensibilidade fica gravada")
	row.queue_free()
	Graphics3D.reset()


## Aldeia -> estrada -> Dotã -> interior -> estrada: o 3D segue de um mapa para o outro, e onde ele
## ainda não existe o jogo avisa e continua em 2D.
func test_travel() -> void:
	Graphics3D.force_headless = true
	Graphics3D.set_preset("low")
	GameState.new_game()
	GameState.set_flag("prologue_seen", true)
	WorldManager.travel("canaan_village", "default")
	var game: Node = load(GAME_SCENE).instantiate()
	r.add_child(game)
	await wait(5)
	var view: View3D = View3D.current
	await _go(game, "caravan_road", "from_canaan")
	check(view.active and view.map.region_id == "caravan_road", "a estrada abre em 3D ao sair da aldeia")
	if view.active:
		var who := {}
		for a in view.actors:
			who[a.model] = true
		check(who.has("malik") and who.has("ozi"), "os mercadores da estrada têm corpo 3D")
		check(view._props.has("examinables:cr_ridge_trail") and view._props.has("examinables:cr_marker") and view._props.size() >= 14, "marcos, fardos e coletas da estrada estão no 3D (%d)" % view._props.size())
		check(view._warned.is_empty(), "nada da estrada ficou sem modelo %s" % [view._warned.keys()])
		check(view.trough == null, "o cocho da aldeia não veio junto")
		var y := view.scene.height_at(32.0, 10.0) - view.scene.height_at(6.0, 17.0)
		check(y > 1.2, "o trecho alto da estrada é alto (%.1f m)" % y)
	await _go(game, "hill_path", "from_road")
	check(view.active and view.map.region_id == "hill_path", "a trilha da serra abre em 3D")
	if view.active:
		await _ridge(view)
	await _go(game, "dothan", "from_caravan_road")
	check(view.active and view.map.region_id == "dothan", "Dotã abre em 3D")
	if view.active:
		var there := {}
		for a in view.actors:
			there[a.model] = true
		check(there.has("rafi") and there.has("talia") and there.has("oren") and there.has("sheep"), "os pastores de Dotã e o rebanho têm corpo 3D")
		check(view._props.has("examinables:dothan_cistern") and view._warned.is_empty(), "a cisterna está lá e nada ficou sem modelo %s" % [view._warned.keys()])
	await _go(game, "canaan_tent", "from_village")
	check(view.active and view.scene.interior and not view.sky.sun.visible, "a tenda abre em 3D como interior, sem sol lá dentro")
	await _go(game, "caravan_road", "from_dothan")
	check(view.active and not view.scene.interior and view.sky.sun.visible != Graphics3D.one_pass(), "ao sair da tenda o céu volta")
	var scenes := 0
	for region: String in ["canaan_village", "caravan_road", "dothan", "hill_path", "canaan_tent", "canaan_ezer_house", "canaan_adina_house", "bethlehem_hills", "bethlehem_fields", "bethlehem_night",
			"galilee_shore", "sea_camp", "sin_desert", "egypt_house", "egypt_granaries"]:
		await _go(game, region, "default")
		check(view.active and view.map.region_id == region, "%s abre em 3D" % region)
		if view.active:
			await _whole_map(view, region)
			if region in ["canaan_ezer_house", "canaan_adina_house"]:
				view.fx.shafts = true
				view.fx.update_shafts(0.1, 0.0, Vector3.UP, view.traveler.position, 0.35)
				check(view.fx._shaft.visible_instance_count == view.fx.windows.size() * 2 and not view.fx.windows.is_empty(), "%s: entra luz por toda janela" % region)
				view.fx.update_shafts(0.1, 0.0, Vector3.UP, view.traveler.position, 0.9)
				check(view.fx._shaft.visible_instance_count == 0, "%s: à noite não entra sol pela janela" % region)
			scenes += await _scenes(view, game, region)
			if region == "canaan_village":
				await _well_edge(view)
				_particles(view)
	check(scenes == 12, "as 12 cenas dirigidas foram tocadas em 3D (%d)" % scenes)
	game.queue_free()
	await wait(3)
	GameState.new_game()
	Graphics3D.force_headless = false


## O que vale para qualquer mapa: tudo tem corpo, e as paredes 3D não trancam nada.
func _whole_map(view: View3D, region: String) -> void:
	var def := view.map.get_region()
	var missing := {}
	for n: Dictionary in def.get("npcs", []):
		if Actor3D.model_for(String(n.get("character", n.get("id", "")))) == "":
			missing[n.get("character", n.id)] = true
	for list: String in ["examinables", "decor", "pickups"]:
		for d: Dictionary in def.get(list, []):
			var prop := String(d.get("prop", ""))
			var id := String(View3D.ITEM_MESH.get(String(d.get("item", "")), "")) if list == "pickups" else String(View3D.PROP_MESH.get(prop, prop if prop in View3D.SAME_NAME else ""))
			if (d.has("item") or prop != "") and not View3D.CROWDS.has(prop) and not view._prop_meshes.has(id):
				missing["%s:%s" % [d.id, d.get("item", prop)]] = true
	check(missing.is_empty() and view._warned.is_empty(), "%s: tudo tem modelo 3D %s %s" % [region, missing.keys(), view._warned.keys()])
	for a in view.actors:
		if a.source != view.player and a.source is NPC and absf(a.position.y - view.scene.height_at(a.position.x, a.position.z)) > 0.6:
			check(false, "%s: %s está com os pés no chão" % [region, a.model])
	# alcance: o que dá para tocar no 2D continua ao alcance com o fundo das casas fechado
	var walls: Array[CollisionShape2D] = []
	for b in view._bodies:
		for c in (b as Node).get_children():
			if c is CollisionShape2D:
				walls.append(c)
	var closed := _reach(view)
	for w in walls:
		w.disabled = true
	await wait(2)
	var open := _reach(view)
	for w in walls:
		w.disabled = false
	await wait(2)
	var lost := []
	for s: Dictionary in view.map._spawn_defs():
		var d: Dictionary = s.def
		if not (d.has("x") and d.has("y")):
			continue
		var at := Vector2(float(d.x), float(d.y))
		if _near(open, at) and not _near(closed, at):
			lost.append(d.id)
	for n: NPC in r.get_tree().get_nodes_in_group("npc"):
		if view.map.is_ancestor_of(n) and _near(open, n.global_position) and not _near(closed, n.global_position):
			lost.append(n.character_id)
	# moradores: a grade de caminhos conhece as paredes 3D e leva cada um às suas paradas
	var nav := view.map.living.nav
	for i in 60:
		if nav.ready:
			break
		await wait(2)
	var stray := []
	for n: NPC in r.get_tree().get_nodes_in_group("npc"):
		if not view.map.is_ancestor_of(n):
			continue
		var sched: Dictionary = n.schedule if not n.schedule.is_empty() else n.data.get("schedule", {})
		for key in sched:
			var at: Array = sched[key].get("at", []) if sched[key] is Dictionary else []
			if at.size() == 2:
				var to := Vector2(float(at[0]), float(at[1]))
				var way := nav.path(n.home, to)
				if way.is_empty() or way[-1].distance_to(to) > 14.0:
					stray.append("%s/%s" % [n.character_id, key])
	check(nav.ready and stray.is_empty(), "%s: os moradores chegam às paradas entre as paredes 3D %s" % [region, stray])
	check(open.size() > 60 and closed.size() > open.size() * 0.75, "%s: dá para andar pelo mapa (%d de %d pontos)" % [region, closed.size(), open.size()])
	check(lost.is_empty(), "%s: as paredes 3D não trancam nada %s" % [region, lost])


## Pontos (de 8 em 8 px) a que se chega andando a partir do viajante.
func _reach(view: View3D) -> Dictionary:
	var start := Vector2i((view.player.global_position / 8.0).round())
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for k: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(c + k) and view.map.is_position_free(Vector2(c + k) * 8.0):
				seen[c + k] = true
				queue.append(c + k)
	return seen


func _near(seen: Dictionary, at: Vector2) -> bool:
	var c := Vector2i((at / 8.0).round())
	for y in range(-3, 4):
		for x in range(-3, 4):
			if seen.has(c + Vector2i(x, y)):
				return true
	return false


## O viajante para na borda do poço, sem entrar nas pedras.
func _well_edge(view: View3D) -> void:
	view.player.global_position = Vector2(30, 24) * 16.0
	Input.action_press("move_up")
	await wait(110)
	Input.action_release("move_up")
	var z := view.player.global_position.y / 16.0
	check(z > 22.1 and z < 22.7, "o viajante para na borda do poço (z = %.2f m)" % z)
	check(view.player.detector.focused != null, "e de lá alcança o poço")
	await wait(3)


## Trilha da serra: gente, objetos, subida de verdade e a ovelha que se perde.
func _ridge(view: View3D) -> void:
	var who := {}
	for a in view.actors:
		who[a.model] = int(who.get(a.model, 0)) + 1
	check(who.has("naama") and who.has("lavi") and who.has("keren") and who.has("donkey"), "quem está na serra tem corpo 3D %s" % [who.keys()])
	for id in ["hp_spring", "hp_channel", "hp_cairn", "hp_lookout", "hp_sign"]:
		check(view._props.has("examinables:" + id), "%s está no 3D" % id)
	check(view._props.has("pickups:hp_herbs_1"), "as ervas do campo estão no 3D")
	check(view._warned.is_empty(), "nada da serra ficou sem modelo %s" % [view._warned.keys()])
	var low := view.scene.height_at(2.0, 31.0)
	var spring := view.scene.height_at(19.0, 20.5)
	var top := view.scene.height_at(41.0, 11.0)
	check(spring > low + 1.2 and top > spring + 1.5, "a trilha sobe da entrada à nascente e ao alto (%.1f, %.1f, %.1f m)" % [low, spring, top])
	var steep := 0.0
	for p: Array in [[1, 31, 12, 31], [13, 30, 13, 22], [14, 21, 29, 21], [30, 20, 30, 12], [31, 11, 55, 11]]:
		var from := Vector2(p[0], p[1])
		var to := Vector2(p[2], p[3])
		var n := int(from.distance_to(to))
		for i in n:
			var q := from.lerp(to, float(i) / n)
			var w := from.lerp(to, float(i + 1) / n)
			steep = maxf(steep, absf(view.scene.height_at(w.x, w.y) - view.scene.height_at(q.x, q.y)) / q.distance_to(w))
	check(steep < 0.45, "nenhum trecho da trilha é íngreme demais para o passo (%.2f)" % steep)
	# Keren muda de lugar no meio da conversa: o nó dela sai do mapa com a fala aberta
	for n: NPC in r.get_tree().get_nodes_in_group("npc"):
		if n.character_id == "keren" and view.map.is_ancestor_of(n):
			n.interactable.interact(view.player)
			break
	check(DialogueManager.is_active() and view._partner() != null, "a conversa com Keren enquadra os dois")
	var talker: Node2D = view._partner().source if view._partner() else null
	if talker:
		talker.free()
	view._process(0.05)
	check(view._partner() == null, "quem sai do mapa no meio da conversa não derruba o 3D")
	DialogueManager._end()
	await wait(4)
	var before := int(who.get("sheep", 0))
	GameState.set_flag("hp_sheep_lost", true)
	await wait(4)
	view._sync()
	var lost: Actor3D = null
	var sheep := 0
	for a in view.actors:
		if a.model == "sheep":
			sheep += 1
			if a.source is HerdSheep:
				lost = a
	check(sheep == before + 1 and lost != null, "a ovelha perdida aparece no 3D (%d para %d)" % [before, sheep])
	if lost:
		view.traveler.source.global_position = lost.source.global_position + Vector2(20, 0)
		var from := lost.source.global_position
		for i in 40:
			await r.get_tree().physics_frame
		view._process(0.05)
		view._tick_actors(0.05, null)
		check(lost.source.global_position.distance_to(from) > 4.0, "a ovelha foge de quem chega perto, também no 3D")
		check(Vector2(lost.position.x, lost.position.z).distance_to(lost.source.global_position / 16.0) < 0.5, "o corpo 3D acompanha a ovelha")


func _go(game: Node, region: String, entry: String) -> void:
	WorldManager.travel(region, entry)
	var t := Time.get_ticks_msec()
	while not game.is_traveling() and Time.get_ticks_msec() - t < 2000:
		await wait(1)
	while game.is_traveling() and Time.get_ticks_msec() - t < 15000:
		await wait(1)
	await wait(4)


## Caixas e legendas ocupam pouco da tela no 3D, mesmo com texto longo.
func _interface(view: View3D, game: Node) -> void:
	var win := r.get_window()
	check(win.content_scale_size == Graphics3D.UI_BASE[1], "a interface do 3D parte do tamanho médio")
	Graphics3D.ui_size = 0
	view.apply_quality()
	check(win.content_scale_size == Graphics3D.UI_BASE[0], "o tamanho da interface muda na hora")
	Graphics3D.ui_size = 1
	view.apply_quality()
	var long := "Lã boa este ano. Os espinhos também acharam, e quem tosquia sabe o trabalho que dá."
	for i in 4:
		view.overlay.refresh(0.02, Vector3.INF, "", [] as Array[Dictionary], [] as Array[Vector3], view.traveler.top(), long, 1.0)
		check(view.overlay._balloon.size.y < 60.0, "legenda de fala baixa no quadro %d (%.0f px)" % [i, view.overlay._balloon.size.y]) if i in [0, 3] else null
		await wait(1)
	var box := game.find_child("DialogueBox", true, false)
	box._on_line_shown({"speaker_name": "Ezer", "speaker_id": "ezer", "portrait": null, "text": long + " " + long, "choices": ["Um", "Dois", "Três"]})
	box._finish_typing()
	await wait(3)
	var rect: Rect2 = box.panel.get_global_rect()
	var screen: Vector2 = box.panel.get_viewport_rect().size
	var tall := float(Graphics3D.UI_BASE[1].y)
	check(rect.size.y < tall * 0.40 and rect.end.y <= screen.y and rect.position.y > 0.0, "conversa com três opções cabe em menos de 40%% da altura (%.0f de %.0f)" % [rect.size.y, tall])
	box._on_dialogue_ended("")
	await wait(2)


## Cada interação tem o seu gesto, e o que as mãos seguram aparece e some na hora certa.
## As cenas dirigidas da região tocam em 3D: ninguém sem corpo, nada volta ao mapa 2D
## e o estado final é o do SceneDirector.
func _scenes(view: View3D, game: Node, region: String) -> int:
	var d: SceneDirector = game.scene_director
	var n := 0
	var seen := {}
	for id: String in d.database.order:
		var s: Dictionary = d.database.get_scene(id)
		if String(s.get("region", "")) != region or String(id).begins_with("test_"):
			continue
		n += 1
		for full: bool in [true, false]:
			seen.clear()
			var flat := false
			var poses := {}
			var base := view.map.lighting_locked
			if not d.play_data(s.merged({"repeatable": true}, true), view.map):
				check(false, "%s toca em 3D" % id)
				break
			await wait(3)
			flat = flat or view.map.visible or not view.visible or view.stage == null
			if full:
				# cada passo na hora, sem as esperas: só importa o que fica em cena
				d._token += 1
				for st: Dictionary in s.steps:
					if String(st.get("type", "")) in ["caption", "sfx", "wait"]:
						continue
					d._exec(st)
					if String(st.get("type", "")) in ["actor", "pose", "camera", "effect"]:
						view.stage.refresh()
						view._sync()
						for node: Node2D in view.stage.bodies:
							seen[node.name] = view.actor_of(node) != null
							var a := view.actor_of(node)
							if a and not a.animal and not a._anim.has_animation(String(node.get("pose"))) and String(node.get("pose")) != "stand":
								poses[String(node.get("pose"))] = true
						flat = flat or view.map.visible or not view.visible
						if String(st.get("type", "")) in ["effect", "actor"]:
							view._tick_stage()
							_scene_extras(view, id, st)
				await wait(3)
			view.lens.amount = 1.0
			view.lens.tick(true, 0.0)
			var low := view.lens._bottom.position.y
			check(view.lens.visible and d._caption_panel.get_viewport_rect().size.y + SceneDirector.CAPTION_BOTTOM - d.caption_lift < low, "%s: a legenda fica acima da faixa" % id)
			d.skip()
			check(d.caption_lift == 0.0, "%s: a legenda volta ao lugar" % id)
			view.lens.tick(false, 10.0)
			check(not view.lens.visible, "%s: as faixas saem" % id)
			await wait(3)
			check(not flat and not view.map.visible and view.visible and view.stage == null, "%s%s: a tela fica em 3D do começo ao fim" % [id, "" if full else " (pulada)"])
			var bare: Array = d.database.get_scene(id).steps.filter(func(st): return st.get("type") == "actor" and not String(st.get("kind", "person")) in Stage3D.CAST and String(st.get("sprite", "")) in ["", "silhouette"]).map(func(st): return String(st.get("kind", "person")))
			# barco e codorniz não são Actor3D: têm malha e bando próprios (View3D._tick_stage)
			check(bare.all(func(k): return k in ["boat", "quail"]), "%s: todo tipo de figurante tem corpo 3D %s" % [id, bare])
			check(not seen.values().has(false) and poses.is_empty(), "%s: todos têm corpo e todas as poses existem %s %s" % [id, seen.keys().filter(func(k): return not seen[k]), poses.keys()])
			check(view.map.lighting_locked == base and view.rig.stage_zoom == 0.0 and view.overlay.visible, "%s: luz, câmera e avisos são devolvidos" % id)
			check(view._boats.is_empty() and view._walls == null and view.rig.stage_up == 0.0 and Materials3D.water().get_shader_parameter("part_half") in [null, 0.0], "%s: barcos, mar aberto e câmera alta saem com a cena" % id)
			check(not view.actors.any(func(a): return a.source is SceneActor or a.source is Stage3D.Member), "%s: os figurantes saem com a cena" % id)
	return n


## Cada efeito ou figurante especial de uma cena tem o seu equivalente em 3D.
func _scene_extras(view: View3D, id: String, st: Dictionary) -> void:
	if st.get("on", true) == false:
		return
	match String(st.get("effect", "")):
		"light_glow":
			check(view.stage._live("light_glow").size() > 0, "%s: o clarão existe em 3D" % id)
			for g in view.stage.glows(view.scene):
				check(g.at.is_finite() and g.points.size() > 0, "%s: o clarão tem lugar" % id)
		"pillar":
			check(view.stage.pillars(view.scene).size() > 0, "%s: a coluna existe em 3D" % id)
		"water_walls":
			check(view._walls != null and view._walls.mesh.get_surface_count() == 1, "%s: o mar abre em 3D" % id)
	if String(st.get("sprite", "")).contains("boat"):
		check(view._boats.size() == view.stage.of_kind("boat").size() and not view._boats.is_empty(), "%s: todo barco tem malha" % id)
	if String(st.get("sprite", "")).contains("quail"):
		check(view.fx._quails.visible_instance_count == mini(view.stage.of_kind("quail").size() * Effects3D.COVEY, view.fx._quails.instance_count), "%s: todo bando tem aves" % id)


func _hands(view: View3D) -> void:
	var h := view.hands
	var anim := view.traveler._anim
	for v: String in Hands3D.VERBS:
		check(anim.has_animation(Hands3D.VERBS[v]), "o gesto de \"%s\" existe" % v)
	var it := Interactable.new()
	for q in [["Beber da nascente", "drink"], ["Olhar o fogo", "warm"], ["Olhar ao longe", "look"], ["Examinar a pedra", "interact"]]:
		it.prompt_text = q[0]
		check(Hands3D.gesture_for(it) == q[1], "%s: %s" % [q[0], q[1]])
	it.kind = Interactable.Kind.TALK
	check(Hands3D.gesture_for(it) == "", "conversar não mexe nas coisas")
	it.free()
	var arms := h._arms.mesh
	var tris := 0
	for s in arms.get_surface_count():
		tris += arms.surface_get_array_index_len(s) / 3
	check(tris > 300 and tris < 5000, "primeira pessoa mostra só os braços (%d triângulos)" % tris)
	h.play("drink")
	check(h.active(), "beber: as mãos trabalham")
	for i in 900:
		if not h.active():
			break
		await wait(1)
	check(not h.active() and not h._water.visible, "beber termina sozinho e a água some")
	h.play("warm")
	await wait(10)
	check(h.active(), "junto ao fogo, o gesto continua")
	h.stop()
	check(view.traveler._action_left == 0.0, "e acaba quando a conversa acaba")
	# a volta do poço, com a missão de verdade
	var home := view.player.global_position
	QuestManager.start_quest("canaan_wells", true)
	Inventory.add("clay_jar")
	var well: Interactable = null
	for n in r.get_tree().get_nodes_in_group("interactable"):
		if (n as Interactable).dialogue_id == Hands3D.WELL:
			well = n
	view.player.global_position = well.global_position + Vector2(0, 22)
	view.traveler.snap()
	view._on_focus(well)
	well.interact(view.player)
	check(h.kind == "draw", "no poço, com o cântaro: puxa a corda")
	for i in 900:
		if h._jar_y < 0.0:
			break
		await wait(1)
	check(h._jar.visible and h._jar_y < 0.0, "o cântaro desce no poço")
	for i in 20:
		if Inventory.count("clay_jar_full") > 0:
			break
		DialogueManager.advance()
		await wait(1)
	DialogueManager._end()
	check(h.kind == "draw" and h._raised, "leu depressa: a corda ainda termina de subir")
	for i in 900:
		if not h.active():
			break
		await wait(1)
	check(not h.active() and not h._jar.visible, "com o cântaro em cima, as mãos descansam")
	Inventory.remove("clay_jar_full")
	Inventory.remove("clay_jar", Inventory.count("clay_jar"))
	GameState.quests.erase("canaan_wells")
	view.player.global_position = home
	view.traveler.snap()
	await wait(3)


## A água do cocho sobe a cada cântaro, com encenação, e volta certa de um save.
func _trough(view: View3D) -> void:
	var t := view.trough
	check(t != null and t.level == 0.0 and not t._water.visible, "o bebedouro começa seco")
	if t == null:
		return
	var player := view.player
	var home := player.global_position
	player.global_position = Vector2(t.position.x, t.position.z + 1.1) * View3D.PX
	view.traveler.snap()
	GameState.set_flag("wells_trough_1", true)
	check(t.pouring(), "ao despejar, o viajante vira o cântaro")
	for i in 400:
		if t.level > 0.1:
			break
		await wait(1)
	check(t._water.visible and t.level > 0.0 and t.level < Trough3D.LEVELS[1], "a água vai subindo (%.2f)" % t.level)
	for i in 600:
		if not t.pouring():
			break
		await wait(1)
	check(not t.pouring() and is_equal_approx(t.level, Trough3D.LEVELS[1]) and not t._jar.visible, "primeiro cântaro: um terço do cocho")
	var low := t._water.position.y
	player.global_position = home
	view.traveler.snap()
	GameState.set_flag("wells_trough_2", true)
	await wait(2)
	check(is_equal_approx(t.level, Trough3D.LEVELS[2]) and t._water.position.y > low, "de longe (ou num save) o nível já aparece certo")
	GameState.set_flag("wells_trough_full", true)
	await wait(4)
	check(view.trough == t and is_equal_approx(t.level, 1.0), "cheio: continua o mesmo bebedouro")
	for f in Trough3D.FLAGS:
		GameState.set_flag(f, false)
	await wait(2)


## Sombra das nuvens: segue o tempo que faz, some à noite e dentro de casa, e toda
## variável global dos shaders está declarada no projeto (sem isso nada compila).
func test_clouds() -> void:
	var sky := SkyLight3D.new()
	r.add_child(sky)
	var got := {}
	for w: String in SkyLight3D.WEATHER:
		sky.update_sky(0.35, w, 0.0, true)
		got[w] = sky.clouds.x
	check(got.clouds > got.clear and got.clear > 0.0, "a sombra das nuvens é leve com sol e forte com nuvens")
	check(is_zero_approx(got.rain) and is_zero_approx(got.mist) and is_zero_approx(got.dust), "chuva, neblina e areia não têm sombra de nuvem")
	sky.update_sky(0.88, "clouds", 0.0, true)
	check(sky.night_amount > 0.99 and sky.clouds.is_zero_approx(), "à noite não há sombra de nuvem e as estrelas ficam paradas")
	sky.interior = true
	sky.update_sky(0.35, "clouds", 0.0, true)
	check(sky.clouds.is_zero_approx(), "dentro de casa não há sombra de nuvem")
	sky.queue_free()
	var re := RegEx.create_from_string("global uniform \\w+ (\\w+);")
	for m in re.search_all(FileAccess.get_file_as_string(Materials3D.SHADERS + "common.gdshaderinc")):
		check(ProjectSettings.has_setting("shader_globals/" + m.get_string(1)), "%s está declarada em project.godot" % m.get_string(1))


## Etapa 3: fagulhas, vapor, pó, gotas e bruma aparecem quando devem e só quando devem.
func _particles(view: View3D) -> void:
	var fx := view.fx
	var none: Array[Actor3D] = []
	var at := view.traveler.position
	var run := func(weather: String, night: float, progress: float, wet: float, secs: float) -> void:
		for i in int(secs * 10.0):
			fx.update(0.1, weather, night, 0.1, none, true, progress, wet, at)
	run.call("clear", 0.0, 0.35, 0.0, 6.0)
	var day := fx._spark.visible_instance_count
	check(day > 0 and fx._steam.visible_instance_count > 0, "a fogueira solta fagulhas e a panela, vapor")
	check(fx._ring.visible_instance_count == 0 and fx._bank.visible_instance_count == 0, "sem chuva não há gotas; de dia não há bruma")
	run.call("clear", 1.0, 0.88, 0.0, 1.0)
	check(fx._spark.visible_instance_count > day, "à noite sobem mais fagulhas (%d > %d)" % [fx._spark.visible_instance_count, day])
	fx.kick(at, 1.0)
	run.call("clear", 0.0, 0.35, 0.0, 0.2)
	check(fx._kick.visible_instance_count == 1, "o passo na terra seca levanta pó")
	run.call("clear", 0.0, 0.35, 0.0, 2.0)
	check(fx._kick.visible_instance_count == 0, "o pó baixa sozinho")
	run.call("rain", 0.0, 0.35, 0.9, 4.0)
	check(fx._ring.visible_instance_count > 0 and fx._ring.visible_instance_count == fx._splash.visible_instance_count, "a chuva faz anéis e respingos")
	check(fx._spark.visible_instance_count < day, "com chuva sobem menos fagulhas")
	fx.kick(at, 1.0)
	run.call("rain", 0.0, 0.35, 0.9, 0.2)
	check(fx._kick.visible_instance_count == 0, "chão molhado não levanta pó")
	run.call("clear", 0.0, 0.02, 0.0, 6.0)
	check(fx._bank.visible_instance_count > 0, "de manhã cedo a bruma se deita nas partes baixas")
	run.call("wind", 0.0, 0.02, 0.0, 6.0)
	check(fx._bank.visible_instance_count == 0, "o vento leva a bruma")
	run.call("clear", 0.0, 0.35, 0.0, 6.0)
	_shafts(view)
	# as cartas deitadas (pegada e anel) precisam escrever POSITION como as outras
	var code := FileAccess.get_file_as_string(Materials3D.SHADERS + "puff.gdshader")
	check(code.count("POSITION = ") == 2, "pegada e anel também escrevem POSITION")


## Feixes de luz: só com sol baixo e céu aberto, e nunca nos níveis de uma passada.
func _shafts(view: View3D) -> void:
	var sky := SkyLight3D.new()
	r.add_child(sky)
	var got := {}
	for c in [["manha", 0.02, "clear"], ["dia", 0.35, "clear"], ["tarde", 0.62, "clear"], ["noite", 0.88, "clear"], ["chuva", 0.62, "rain"]]:
		sky.update_sky(c[1], c[2], 0.0, true)
		got[c[0]] = sky.shaft_amount()
	sky.queue_free()
	check(got.manha > 0.3 and got.tarde > 0.3 and got.dia == 0.0 and got.noite == 0.0 and got.chuva == 0.0, "feixes só de manhã e à tarde, com sol %s" % [got])
	var fx := view.fx
	var before := fx.shafts
	var trees := view.scene.trees_near(view.traveler.position, 30.0, 14)
	fx.shafts = true
	fx.update_shafts(1.0, 1.0, SkyLight3D.sun_dir("evening"), view.traveler.position, 0.62)
	check(not trees.is_empty() and fx._shaft.visible_instance_count == trees.size() * Effects3D.SHAFTS, "cada árvore próxima tem seus feixes")
	fx.shafts = false
	fx.update_shafts(1.0, 1.0, SkyLight3D.sun_dir("evening"), view.traveler.position, 0.62)
	check(fx._shaft.visible_instance_count == 0, "sem a opção não há feixe")
	fx.shafts = before


## A onda que move a malha (shader) e a que move quem boia (Sea3D) são a mesma.
func test_sea() -> void:
	var code := FileAccess.get_file_as_string(Materials3D.SHADERS + "open_water.gdshader")
	var re := RegEx.create_from_string("vec4\\((-?[0-9.]+), (-?[0-9.]+), ([0-9.]+), ([0-9.]+)\\)")
	var table := code.substr(code.find("WAVES[5]"), 400)
	var got := []
	for m in re.search_all(table.left(table.find(";"))):
		got.append(Vector4(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3)), float(m.get_string(4))))
	check(got == Sea3D.WAVES, "as ondas do shader e de Sea3D são as mesmas %s" % [got])
	var share := 0.0
	for w: Vector4 in Sea3D.WAVES:
		share += w.w
		check(absf(Vector2(w.x, w.y).length() - 1.0) < 0.01, "direção de onda com tamanho 1")
	check(is_equal_approx(share, 1.0), "as partes da altura somam 1")
	var sea := Sea3D.new()
	var tops := []
	for storm: float in [0.0, 1.0]:
		for i in 80:
			sea.advance(0.1, storm, storm)
		var top := 0.0
		for i in 400:
			top = maxf(top, absf(sea.height(i * 0.7, i * 0.31)))
		check(top <= sea.amount + 0.001, "a onda não passa da altura pedida")
		tops.append(top)
	check(tops[0] < 0.06 and tops[1] > 0.35, "mar calmo quase liso, tempestade alta %s" % [tops])
	# a inclinação é mesmo a derivada da altura
	var e := 0.01
	var d := (sea.height(5.0 + e, 3.0) - sea.height(5.0 - e, 3.0)) / (2.0 * e)
	check(absf(d - sea.slope(5.0, 3.0).x) < 0.002, "a inclinação acompanha a altura")


func test_shader_variants() -> void:
	for n in ["surface", "terrain", "foliage", "grass", "actor"]:
		check(ResourceLoader.exists(Materials3D.SHADERS + n + ".gdshader") and ResourceLoader.exists(Materials3D.SHADERS + n + "_fast.gdshader"),
			"material %s tem as duas variantes" % n)
	Materials3D.surface()
	Materials3D.set_quality(0, false, true)
	check(Materials3D.surface().shader == Materials3D.shader("surface_fast"), "qualidade baixa troca o material para a passada única")
	Materials3D.set_quality(1, true, false)
	check(Materials3D.surface().shader == Materials3D.shader("surface"), "qualidade média volta ao material completo")


func test_attach_and_detach() -> void:
	Graphics3D.force_headless = true
	Graphics3D.set_preset("low")
	GameState.new_game()
	GameState.set_flag("prologue_seen", true)
	WorldManager.travel("canaan_village", "default")
	var game: Node = load(GAME_SCENE).instantiate()
	r.add_child(game)
	await wait(5)
	await r._close_cards(game.get_node("HUD"))
	var view: View3D = View3D.current
	check(view != null and view.active, "a aldeia abre em 3D")
	if view == null or not view.active:
		game.queue_free()
		await wait(3)
		return
	var player := r.get_tree().get_first_node_in_group("player") as Player
	check(not view.map.visible, "o mapa 2D continua valendo, mas não é desenhado")
	check(is_equal_approx(player.walk_speed, View3D.WALK), "o passo segue a escala do 3D")
	check(view.traveler.position.distance_to(View3D.to_3d(player.global_position, view.scene)) < 0.3, "o viajante 3D está onde o 2D diz")
	var npcs := 0
	for a in view.actors:
		npcs += 1 if a.source is NPC else 0
	check(npcs >= 4, "os moradores da aldeia aparecem em 3D (%d)" % npcs)
	check(view.scene.tree_count > 200 and view.scene.grass_total > 3000, "vegetação montada (%d árvores, %d tufos)" % [view.scene.tree_count, view.scene.grass_total])
	await _interface(view, game)
	await _trough(view)
	await _hands(view)
	# câmera
	view.rig.set_first_person(true)
	await wait(20)
	check(CameraRig3D.first_person() and player.facing_locked, "primeira pessoa: o olhar comanda a direção")
	view.rig.set_first_person(false)
	await wait(3)
	check(not player.facing_locked, "terceira pessoa devolve a direção ao movimento")
	# desligar nas opções
	var walk_2d := 0.0
	Graphics3D.enabled = false
	view.refresh_mode()
	walk_2d = player.walk_speed
	check(not view.active and view.map.visible, "desligar o 3D nas opções volta ao mapa 2D na hora")
	check(r.get_viewport().canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST, "a arte 2D volta a ser desenhada sem suavização")
	check(not is_equal_approx(walk_2d, View3D.WALK) and not player.facing_locked and is_zero_approx(player.input_yaw), "passo e controles do 2D são devolvidos")
	Graphics3D.enabled = true
	view.refresh_mode()
	check(view.active, "religar o 3D remonta o cenário")
	# o save não sabe em que versão se está jogando
	var saved := JSON.stringify(GameState.to_dict()) if GameState.has_method("to_dict") else ""
	check(not ("view3d" in saved.to_lower() or "graphics3d" in saved.to_lower()), "nada do 3D vai para o save")
	game.queue_free()
	await wait(3)
	check(View3D.current == null, "sair do jogo desmonta o 3D")
	GameState.new_game()
	Graphics3D.force_headless = false
