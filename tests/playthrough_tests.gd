extends RefCounted
## Jogador automático: percorre missões usando só o que está visível nas
## regiões (falas, exames, coletas, ofícios, cenas), tentando as escolhas
## possíveis até o objetivo avançar. Prova que uma missão tem fim sem mexer nela
## por dentro. Chamado por tests/test_runner.gd, que fornece check().

const MAX_STEPS := 60
const MAX_PATHS := 90

var r: Node
var _actions: Array = []
var _trace := PackedStringArray()


func _init(runner: Node) -> void:
	r = runner


func check(cond: bool, label: String) -> void:
	r.check(cond, label)


func _snapshot() -> Dictionary:
	return GameState.to_dict().duplicate(true)


func _collect(action: Dictionary) -> void:
	_actions.append(action)


## Toca um diálogo seguindo `picks`; devolve quantas escolhas havia no primeiro
## ponto sem decisão (0 = chegou ao fim).
func _run(dialogue: String, picks: Array) -> int:
	_actions.clear()
	if not DialogueManager.start(dialogue):
		return 0
	var i := 0
	var guard := 0
	while DialogueManager.is_active() and guard < 200:
		guard += 1
		var n := DialogueManager.current_choices().size()
		if n == 0:
			DialogueManager.advance()
		elif i < picks.size():
			DialogueManager.choose(int(picks[i]))
			i += 1
		else:
			# Fecha sem efeito (o estado será restaurado por quem chamou).
			DialogueManager.active_id = ""
			DialogueManager._choices = []
			DialogueManager._pending_actions = []
			return n
	return 0


## Executa o que o jogo faria com as ações pedidas pelo diálogo.
func _perform() -> void:
	for a in _actions.duplicate():
		if a.has("presentation"):
			QuestManager.record_event("presentation_finished", String(a.presentation))
		elif a.has("craft") and Craft.can_start(String(a.craft)) == "":
			Craft.complete(String(a.craft))
		elif a.has("rest"):
			WorldClock.advance_to(String(a.rest))
		elif a.has("scene"):
			var sid := String(a.scene)
			if not QuestManager.has_event("scene_finished", sid):
				var end: Dictionary = r.get_meta("scenes").get_scene(sid).get("on_end", {})
				for f in end.get("set_flags", []):
					GameState.set_flag(String(f), true)
				if end.has("phase"):
					WorldClock.advance_to(String(end.phase))
				QuestManager.record_event("scene_finished", sid)
	QuestManager.evaluate()


func _progress(quest: String) -> String:
	return "%s|%s" % [QuestManager.status(quest), QuestManager.current_objective(quest).get("id", "")]


## Marcas novas no estado, sem contar as que toda conversa deixa.
func _news(before: Dictionary) -> int:
	var n := 0
	for f in GameState.flags:
		if not before.flags.has(f) and not String(f).begins_with("ev:dialogue_finished") and not String(f).begins_with("given:"):
			n += 1
	return n


## Interações visíveis agora: {tipo, id, diálogo}, alvos do objetivo primeiro.
func _interactions(quest: String, regions: Array) -> Array:
	var wanted := {}
	for t in QuestManager.current_objective(quest).get("targets", []):
		wanted[String(t.id)] = true
	var first: Array = []
	var rest: Array = []
	for rid in regions:
		var reg := WorldManager.region(rid)
		for kind in ["npcs", "examinables"]:
			for d in reg.get(kind, []):
				if not Conditions.check(d.get("visible_if")):
					continue
				var dlg := String(d.get("dialogue", GameData.get_character(String(d.get("character", d.id))).get("dialogue_id", "")))
				if dlg != "" and DialogueManager.db.has_dialogue(dlg):
					(first if wanted.has(String(d.id)) or wanted.has(String(d.get("character", ""))) else rest).append([rid, dlg])
	return first + rest


func _pick_up(regions: Array) -> void:
	for rid in regions:
		for p in WorldManager.region(rid).get("pickups", []):
			if WorldManager.is_picked(rid, String(p.id)) or not Conditions.check(p.get("visible_if")):
				continue
			if Inventory.count(String(p.item)) >= 4:
				continue
			if Inventory.add(String(p.item), int(p.get("qty", 1)), "pickup") > 0:
				WorldManager.mark_picked(rid, String(p.id))
				QuestManager.record_event("item_collected", String(p.item))
		for h in WorldManager.region(rid).get("herds", []):
			if Conditions.check(h.get("if")) and not GameState.get_flag(Herd.flag(String(h.id))):
				GameState.set_flag(Herd.flag(String(h.id)), true)
	QuestManager.evaluate()


## Tenta todos os caminhos de uma conversa. Guarda o primeiro que avança a
## missão; sem nenhum, o que deixa mais marcas novas em `best`.
func _try(quest: String, dialogue: String, before: Dictionary, best: Dictionary) -> bool:
	var goal := _progress(quest)
	var stack: Array = [[]]
	var tries := 0
	while not stack.is_empty() and tries < MAX_PATHS:
		tries += 1
		var picks: Array = stack.pop_back()
		GameState.from_dict(before.duplicate(true))
		var open := _run(dialogue, picks)
		if open > 0:
			if picks.size() < 7:
				for k in range(open - 1, -1, -1):
					stack.append(picks + [k])
			continue
		_perform()
		if _progress(quest) != goal:
			_trace.append("%s%s" % [dialogue, picks])
			return true
		var news := _news(before)
		if news > int(best.get("news", 0)):
			best.news = news
			best.label = "%s%s" % [dialogue, picks]
			best.state = _snapshot()
	return false


## `extra`: conversas fora dos dados da região (os moradores da aldeia estão na
## cena do mapa). "" se a missão terminou; senão, onde parou e por onde andou.
func play(quest: String, regions: Array, extra: Array = []) -> String:
	_trace.clear()
	DialogueManager.action_requested.connect(_collect)
	var out := "sem fim em %d passos" % MAX_STEPS
	for step in MAX_STEPS:
		if QuestManager.status(quest) == "completed":
			out = ""
			break
		var at := _progress(quest)
		_pick_up(regions)
		if _progress(quest) != at:
			_trace.append("coleta")
			continue
		var before := _snapshot()
		var best := {}
		var moved := false
		for it in extra + _interactions(quest, regions):
			GameState.current_region = it[0]
			if _try(quest, it[1], before, best):
				moved = true
				break
		if moved:
			continue
		if best.has("state"):
			GameState.from_dict(best.state)
			_trace.append(best.label)
			continue
		GameState.from_dict(before)
		out = "parado em \"%s\"" % QuestManager.current_objective(quest).get("id", QuestManager.status(quest))
		break
	DialogueManager.action_requested.disconnect(_collect)
	return out if out == "" else "%s; caminho: %s" % [out, ", ".join(_trace)]


## Estado com as missões dadas concluídas e a experiência iniciada.
func _begin(done: Array, xid := "", origin := "") -> void:
	GameState.new_game()
	if origin != "":
		PlayMode.set_origin(origin)
	for q in done:
		QuestManager.complete_quest(q)
	if "canaan_wells" in done:
		GameState.set_flag(Conditions.choice_flag("wells_reward"), "accepted")
	if xid != "":
		check(WorldManager.start_experience(xid) == "", "%s inicia pelo mapa" % xid)


const CASES := [
	["ridge_spring", [], "", ["hill_path"]],
	["ezer_hands", ["canaan_wells"], "", ["canaan_village", "canaan_ezer_house"]],
	["adina_loom", ["canaan_wells"], "", ["canaan_village", "canaan_adina_house"]],
	["ari_pebble", ["canaan_wells"], "", ["canaan_village", "hill_path"]],
	["joseph_famine_years", ["canaan_wells", "joseph_dothan_road", "joseph_caravan_watch", "joseph_potiphar_house"], "joseph_famine", ["egypt_granaries"]],
	["granary_bread", ["canaan_wells", "joseph_dothan_road", "joseph_caravan_watch", "joseph_potiphar_house"], "joseph_famine", ["egypt_granaries"]],
	["manna_morning", ["canaan_wells", "joseph_dothan_road", "joseph_caravan_watch", "joseph_potiphar_house", "exodus_sea_crossing"], "manna", ["sin_desert"]],
	["sin_shade", ["canaan_wells", "joseph_dothan_road", "joseph_caravan_watch", "joseph_potiphar_house", "exodus_sea_crossing"], "manna", ["sin_desert"]],
	["david_keeper", ["canaan_wells", "ruth_gleaning"], "david_shepherd", ["bethlehem_hills"]],
	["galilee_other_boats", ["canaan_wells", "ruth_gleaning", "david_keeper", "shepherds_night"], "galilee_storm", ["galilee_shore"]],
]


func test_new_quests_have_an_end() -> void:
	var db := SceneDatabase.new()
	db.load_dir()
	r.set_meta("scenes", db)
	for c in CASES:
		_begin(c[1], c[2])
		var village: Array = []
		if "canaan_village" in c[3]:
			village = [["canaan_village", "adina_talk"], ["canaan_village", "ezer_talk"], ["canaan_village", "ari_talk"]]
		var res := play(c[0], c[3], village)
		check(res == "", "missão %s tem fim jogando só pelo mapa%s" % [c[0], "" if res == "" else ": " + res])
	r.remove_meta("scenes")
	GameState.new_game()
