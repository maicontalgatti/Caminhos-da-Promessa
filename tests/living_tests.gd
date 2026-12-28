extends RefCounted
## Mundo vivo: relógio e descanso, tempo, modos e origem, laços, conversas
## soltas, árvore de experiências, rotinas nos mapas e pastoreio.
## Chamado por tests/test_runner.gd, que fornece check() e as esperas.

const BARK_LIMIT := 90
const MAP_SPEED := 4

var r: Node


func _init(runner: Node) -> void:
	r = runner


func check(cond: bool, label: String) -> void:
	r.check(cond, label)


func wait(frames: int) -> void:
	await r._wait_physics(frames)


# --- Relógio, descanso e luz ----------------------------------------------------

func test_clock() -> void:
	GameState.new_game()
	check(WorldClock.phase() == "morning" and WorldClock.day_index() == 0, "jogo novo começa na manhã do primeiro dia")
	var play := GameState.play_time
	WorldClock.advance_to("night")
	check(WorldClock.phase() == "night" and GameState.get_flag("day_phase") == "night", "descansar até a noite muda a fase e a flag")
	check(is_equal_approx(GameState.play_time, play), "descansar não conta como tempo de jogo")
	WorldClock.advance_to("morning")
	check(WorldClock.phase() == "morning" and WorldClock.day_index() == 1, "a manhã seguinte é outro dia")
	WorldClock.advance_to("morning")
	check(WorldClock.day_index() == 2, "descansar de manhã até a manhã passa um dia inteiro")
	var worst := 0.0
	var prev := WorldClock.tint(0.0)
	for i in range(1, 481):
		var c := WorldClock.tint(float(i))
		worst = maxf(worst, maxf(absf(c.r - prev.r), maxf(absf(c.g - prev.g), absf(c.b - prev.b))))
		prev = c
	check(worst < 0.03, "a luz muda aos poucos o dia todo (maior salto por segundo: %.3f)" % worst)
	var saved := GameState.to_dict().duplicate(true)
	GameState.new_game()
	GameState.from_dict(saved)
	check(WorldClock.day_index() == 2, "o descanso é lembrado no save")
	GameState.new_game()


# --- Tempo ----------------------------------------------------------------------

func test_weather() -> void:
	GameState.new_game()
	Weather.reload()
	check(Weather.errors.is_empty(), "clima sem erros de dados %s" % [Weather.errors])
	for rid in Weather.climate_regions():
		check(GameData.regions.has(rid), "clima da região %s: região existe" % rid)
	var same := true
	var seen := {}
	for day in range(1, 40):
		for phase in WorldClock.PHASES:
			var w := Weather.at("caravan_road", day, phase)
			seen[w] = true
			same = same and w == Weather.at("caravan_road", day, phase)
			same = same and w in Weather.states()
	check(same, "o tempo de cada dia é sempre o mesmo para quem volta")
	check(seen.size() >= 4, "em 40 dias a estrada tem tempo variado %s" % [seen.keys()])
	check(Weather.at("canaan_village", 0, "morning") == "clear", "a primeira manhã é sempre de céu limpo")
	for rid in GameData.regions:
		if WorldManager.is_interior(rid):
			check(Weather.at(rid, 7, "day") == "clear", "dentro de %s não chove" % rid)
	QuestManager.start_quest("manna_morning", true)
	check(Weather.at("sin_desert", 3, "day") == "clear", "durante a missão do maná o céu fica limpo")
	GameState.new_game()


# --- Modos, origem e necessidades -------------------------------------------------

func test_modes() -> void:
	GameState.new_game()
	check(PlayMode.mode() == "journey" and PlayMode.shows_guide() and not PlayMode.needs_enabled(), "o padrão é a Jornada, com seta e sem fome")
	check(WorldManager.experience_state("galilee_storm") == "locked", "na Jornada, a Galileia começa fechada")
	PlayMode.set_mode("contemplative")
	check(WorldManager.experience_state("galilee_storm") == "available" and PlayMode.tracker() == "none", "no Contemplativo, tudo aberto e sem painel de missão")
	check(WorldManager.start_experience("galilee_storm") == "" and QuestManager.status("galilee_other_boats") == "active", "no Contemplativo, a experiência aberta fora de ordem também conta a história")
	GameState.new_game()
	PlayMode.set_mode("inexistente")
	check(PlayMode.mode() == "journey", "modo desconhecido é ignorado")
	PlayMode.set_mode("pilgrim")
	check(not PlayMode.shows_guide() and PlayMode.needs_enabled() and Needs.level("water") > 0.99, "o Peregrino começa sem seta e com o odre cheio")
	GameState.play_time += Needs.span("water") + 5.0
	check(Needs.level("water") == 0.0 and not Needs.can_run(), "sem água, o viajante não corre")
	check(Needs.level("food") > 0.0, "a comida dura mais que a água")
	check(Needs.drink_at("well_examine") and Needs.can_run(), "beber no poço resolve")
	check(not Needs.drink_at("well_examine"), "quem acabou de beber não bebe de novo")
	Inventory.add("barley_bread", 1, "reward", true)
	Needs.satisfy("food")
	check(Needs.eat("barley_bread") != "", "satisfeito, o viajante guarda o pão")
	GameState.play_time += Needs.span("food") + 5.0
	Needs.satisfy("water")
	check(Needs.eat("barley_bread") == "" and Inventory.count("barley_bread") == 0 and Needs.can_run(), "comer o pão gasta o pão e devolve o fôlego")
	for id in PlayMode.data().get("needs", {}).get("foods", []):
		check(Inventory.exists(String(id)), "comida %s existe" % id)
	for id in PlayMode.data().get("needs", {}).get("water_dialogues", []):
		check(DialogueManager.db.has_dialogue(String(id)), "fonte de água %s existe" % id)
	GameState.new_game()
	for o in PlayMode.origins():
		GameState.new_game()
		PlayMode.set_origin(String(o.id))
		var got := true
		for g in o.gift:
			got = got and Inventory.count(String(g.item)) == int(g.get("qty", 1))
		check(got and Conditions.check({"origin": o.id}), "origem %s: presente e condição" % o.id)
		var bag := Inventory.bag_entries().size()
		PlayMode.set_origin(String(o.id))
		check(Inventory.bag_entries().size() == bag, "origem %s: o presente vem uma vez só" % o.id)
	GameState.new_game()


## Cada origem tem pelo menos uma saída própria em mais de uma história.
func test_origin_solutions() -> void:
	for o in PlayMode.origins():
		var used := {}
		for did in DialogueManager.db.dialogues:
			for nid in DialogueManager.db.dialogues[did].nodes:
				for ch in DialogueManager.db.dialogues[did].nodes[nid].get("choices", []):
					if String(o.id) in ConditionSchema.referenced(ch.get("if"), ["origin"]):
						used[did] = true
		check(used.size() >= 3, "origem %s: falas próprias em %d conversas" % [o.id, used.size()])


# --- Laços e conversas soltas ------------------------------------------------------

func test_bonds() -> void:
	GameState.new_game()
	for id in Bonds.all():
		var c := GameData.get_character(id)
		check(String(c.get("classification", "")) == "plausible_fiction", "laço com %s: personagem fictício" % id)
		var errs := PackedStringArray()
		for m in Bonds.bond(id).moments:
			errs.append_array(ConditionSchema.validate(m.get("if"), "laço " + id))
			if String(m.get("text", "")) == "":
				errs.append("momento sem texto")
		check(errs.is_empty(), "laço com %s: condições válidas %s" % [id, errs])
		check(Bonds.level(id) == 0, "laço com %s: começa do zero" % id)
	GameState.set_flag("malik_song", true)
	check(Bonds.level("malik") == 1 and Conditions.check({"bond": "malik"}) and not Conditions.check({"bond": "malik", "count": 2}), "um momento vivido aproxima do Malik")
	check(JournalContent.bond_text("malik").contains("cinco notas"), "o diário lembra o momento")
	check(JournalContent.bond_text("sheep") == "", "quem não tem laço não mostra a seção")
	GameState.new_game()


func test_barks() -> void:
	LivingWorld.reload_barks()
	check(LivingWorld.bark_errors.is_empty() and LivingWorld.barks().size() >= 40, "conversas soltas carregadas (%d)" % LivingWorld.barks().size())
	var ids := {}
	var errs := PackedStringArray()
	for b in LivingWorld.barks():
		if ids.has(b.id):
			errs.append("id repetido: %s" % b.id)
		ids[b.id] = true
		errs.append_array(ConditionSchema.validate(b.get("if"), String(b.id)) if b.has("if") else PackedStringArray())
		for l in b.lines:
			var c := GameData.get_character(String(l.who))
			if String(c.get("classification", "")) != "plausible_fiction":
				errs.append("%s: %s não é personagem fictício" % [b.id, l.who])
			if String(l.text).length() > BARK_LIMIT:
				errs.append("%s: fala longa demais para o balão" % b.id)
	check(errs.is_empty(), "conversas soltas válidas, só entre fictícios %s" % [errs])


# --- Árvore de experiências ----------------------------------------------------------

func test_tree() -> void:
	GameState.new_game()
	var cells := {}
	for xid in WorldManager.experience_order:
		var t: Array = WorldManager.experience(xid).get("tree", [])
		check(t.size() == 2 and int(t[0]) < ScriptureMap.COLUMNS and int(t[1]) < ScriptureMap.ROWS, "%s: lugar no mapa em árvore" % xid)
		check(not cells.has(str(t)), "%s: não divide o lugar com outra" % xid)
		cells[str(t)] = xid
		var parent := WorldManager.experience_parent(xid)
		if parent != "":
			check(int(WorldManager.experience(parent).tree[0]) < int(t[0]), "%s: vem depois de %s" % [xid, parent])
	check(WorldManager.experience_parent("isaac_wells") == "", "Os poços de Isaque são a raiz")
	# Seguindo só o que está aberto, tudo acaba abrindo.
	for round_ in WorldManager.experience_order.size():
		for xid in WorldManager.experience_order:
			if WorldManager.experience_state(xid) in ["available", "active"]:
				QuestManager.complete_quest(String(WorldManager.experience(xid).completed_by))
	var closed := WorldManager.experience_order.filter(func(x): return WorldManager.experience_state(x) != "completed")
	check(closed.is_empty(), "todas as experiências se abrem seguindo a árvore %s" % [closed])
	GameState.new_game()
	QuestManager.complete_quest("canaan_wells")
	var open := WorldManager.experience_order.filter(func(x): return WorldManager.experience_state(x) in ["available", "active"])
	check("joseph_dothan" in open and "ruth_bethlehem" in open, "depois dos poços há dois caminhos %s" % [open])
	GameState.new_game()


# --- Rotinas e pastoreio nos mapas -------------------------------------------------------

func _open_map(rid: String) -> GameMap:
	GameState.current_region = rid
	var map: GameMap = load(String(GameData.regions[rid].map_scene)).instantiate()
	r.add_child(map)
	await wait(4)
	var guard := 0
	while not map.living.nav.ready and guard < 60:
		guard += 1
		await wait(1)
	return map


## Toda parada de rotina tem caminho a partir do lugar de origem, e quem dá
## missão não some.
func test_routines() -> void:
	for rid in GameData.regions:
		var any := false
		for n in GameData.regions[rid].get("npcs", []):
			any = any or n.has("schedule")
		if not any and rid != "canaan_village":
			continue
		GameState.new_game()
		var map := await _open_map(rid)
		check(map.living.nav.ready, "%s: grade de caminhos pronta" % rid)
		for node in r.get_tree().get_nodes_in_group("npc"):
			var npc := node as NPC
			if npc == null or not map.is_ancestor_of(npc):
				continue
			var sched: Dictionary = npc.schedule if not npc.schedule.is_empty() else npc.data.get("schedule", {})
			for key in sched:
				if not (sched[key] is Dictionary):
					continue
				check(key in WorldClock.PHASES or key == "rain", "%s/%s: fase \"%s\" existe" % [rid, npc.character_id, key])
				check(sched[key].get("do", "") != "hidden", "%s/%s: continua ao alcance em \"%s\"" % [rid, npc.character_id, key])
				var at: Array = sched[key].get("at", [])
				if at.size() != 2:
					continue
				var to := Vector2(float(at[0]), float(at[1]))
				check(map.living.nav.is_free(to), "%s/%s: parada de \"%s\" livre" % [rid, npc.character_id, key])
				var way := map.living.nav.path(npc.home, to)
				check(not way.is_empty() and way[-1].distance_to(to) < 12.0, "%s/%s: há caminho até a parada de \"%s\"" % [rid, npc.character_id, key])
		map.queue_free()
		await wait(2)
	GameState.new_game()


## Um morador anda de verdade até a parada quando a fase muda.
func test_walk_to_stop() -> void:
	GameState.new_game()
	var map := await _open_map("canaan_village")
	var yaron: NPC = null
	for n in r.get_tree().get_nodes_in_group("npc"):
		if map.is_ancestor_of(n) and n.character_id == "yaron":
			yaron = n
	_speed(MAP_SPEED)
	var from := yaron.global_position
	GameState.play_time = WorldClock.DAY_LENGTH * 0.62
	WorldClock.sync_flag()
	await wait(30)
	check(yaron.is_on_route() or yaron.global_position.distance_to(from) > 4.0, "ao entardecer, Yaron sai da banca")
	var guard := 0
	while yaron.is_on_route() and guard < 1800:
		guard += 10
		await wait(10)
	check(yaron.global_position.distance_to(Vector2(226, 440)) < 14.0, "Yaron chega andando ao fogo (%s)" % yaron.global_position)
	_speed(1)
	map.queue_free()
	await wait(2)
	GameState.new_game()


func _speed(times: int) -> void:
	Engine.time_scale = float(times)
	Engine.physics_ticks_per_second = 60 * times
	Engine.max_physics_steps_per_frame = 8 * times


## Um pastor de teste conduz cada rebanho até o cercado, no mapa real, chegando
## por trás das ovelhas na velocidade da caminhada.
func test_herding() -> void:
	for spec in [["hill_path", "hp_lost", ["hp_sheep_lost"], []], ["bethlehem_hills", "bh_flock", [], ["david_keeper"]]]:
		GameState.new_game()
		for f in spec[2]:
			GameState.set_flag(f, true)
		for q in spec[3]:
			QuestManager.start_quest(q, true)
			while QuestManager.current_objective(q).id != "gather_flock":
				QuestManager.advance_objective(q)
		var map := await _open_map(spec[0])
		var shepherd := r.get_tree().get_first_node_in_group("player") as Player
		shepherd.set_physics_process(false)
		var herd: Herd = null
		for h in r.get_tree().get_nodes_in_group("herd"):
			if map.is_ancestor_of(h) and String(h.def.id) == spec[1]:
				herd = h
		check(herd != null and herd.sheep.size() == herd.def.spots.size(), "%s: ovelhas soltas no mapa" % spec[1])
		_speed(MAP_SPEED * 2)
		var frames := 0
		while not herd.is_done() and frames < 60 * 150:
			frames += 1
			_drive(shepherd, herd, map.living.nav)
			if frames % 300 == 0 and OS.has_environment("HERD_TRACE"):
				print(frames / 60, " pastor ", shepherd.global_position.round(), " ovelhas ", herd.sheep.map(func(s): return [s.global_position.round(), s.penned]))
			await r.get_tree().physics_frame
		_speed(1)
		check(herd.is_done(), "%s: dá para reunir o rebanho andando (%d s, %d de %d)" % [spec[1], frames / 60, herd.penned(), herd.sheep.size()])
		map.queue_free()
		await wait(2)
	GameState.new_game()


func _drive(shepherd: Node2D, herd: Herd, nav: MapNav) -> void:
	var target: HerdSheep = null
	for s in herd.sheep:
		if not s.penned and (target == null or s.global_position.distance_to(shepherd.global_position) < target.global_position.distance_to(shepherd.global_position) - 24.0):
			target = s
	if target == null:
		return
	var way := nav.path(target.global_position, herd.fold.get_center())
	var next := herd.fold.get_center()
	for p in way:
		if p.distance_to(target.global_position) > 20.0:
			next = p
			break
	var behind := target.global_position - target.global_position.direction_to(next) * 26.0
	# Do lado errado da ovelha: dá a volta por fora do alcance dela.
	var goal := behind
	var here := shepherd.global_position - target.global_position
	var side := here.angle_to(behind - target.global_position)
	if absf(side) > 0.9:
		goal = target.global_position + here.normalized().rotated(signf(side) * 0.6) * 44.0
	shepherd.global_position = shepherd.global_position.move_toward(goal, 80.0 / 60.0)
