class_name Weather
extends RefCounted
## Tempo que faz em cada região (data/living/weather.json). Sorteio
## determinístico por clima, dia e fase do dia, então não precisa de campo no
## save. "weather": [{if, state}] na região impõe um estado (primeira regra que
## vale). Interiores e regiões sem clima ficam em "clear".

const PATH := "res://data/living/weather.json"
const FLAG := "weather"
const CLEAR := "clear"

static var _states: Dictionary = {}
static var _climates: Dictionary = {}
static var _regions: Dictionary = {}
static var errors := PackedStringArray()


static func reload() -> void:
	_states = {}
	_climates = {}
	_regions = {}
	errors = PackedStringArray()
	var data: Variant = JsonUtil.read_file(PATH, errors)
	if not (data is Dictionary):
		return
	for s in data.get("weather", []):
		_states[String(s.id)] = s
	for c in data.get("climates", []):
		_climates[String(c.id)] = c.get("weights", {})
		for phase in c.get("weights", {}):
			if phase != "default" and not (phase in WorldClock.PHASES):
				errors.append("clima %s: fase desconhecida \"%s\"" % [c.id, phase])
			for st in c.weights[phase]:
				if not _states.has(st):
					errors.append("clima %s: estado desconhecido \"%s\"" % [c.id, st])
	for r in data.get("regions", []):
		_regions[String(r.id)] = String(r.get("climate", ""))
		if not _climates.has(_regions[String(r.id)]):
			errors.append("região %s: clima desconhecido \"%s\"" % [r.id, r.get("climate")])


static func _ensure() -> void:
	if _states.is_empty():
		reload()


static func states() -> Array:
	_ensure()
	return _states.keys()


static func climate_regions() -> Array:
	_ensure()
	return _regions.keys()


static func state(id: String) -> Dictionary:
	_ensure()
	return _states.get(id, {})


static func label(id: String = "") -> String:
	return String(state(current() if id == "" else id).get("label", ""))


## Tempo na região atual.
static func current() -> String:
	return at(WorldManager.current_region_id(), WorldClock.day_index(), WorldClock.phase())


static func at(region_id: String, day: int, phase: String) -> String:
	_ensure()
	for rule in WorldManager.region(region_id).get("weather", []):
		if rule is Dictionary and Conditions.check(rule.get("if")):
			return String(rule.get("state", CLEAR))
	if not _regions.has(region_id) or WorldManager.is_interior(region_id):
		return CLEAR
	# O primeiro dia só muda ao entardecer: quem chega aprende o lugar antes.
	if day <= 0 and phase != "evening":
		return CLEAR
	var weights: Dictionary = _climates[_regions[region_id]]
	var w: Dictionary = weights.get(phase, weights.get("default", {}))
	var total := 0
	for st in w:
		total += int(w[st])
	if total <= 0:
		return CLEAR
	# posmod: hash() pode passar de 2^31 e o resto precisa ser positivo.
	var roll := posmod(hash("%s|%d|%s" % [_regions[region_id], day, phase]), total)
	for st in w:
		roll -= int(w[st])
		if roll < 0:
			return st
	return CLEAR


## Ritmo da caminhada com o tempo atual (usado pelo modo Peregrino). Lê a flag,
## não o sorteio: é consultado a cada quadro.
static func pace() -> float:
	return float(state(String(GameState.get_flag(FLAG, CLEAR))).get("pace", 1.0))


## Mantém a flag "weather" (condições de NPCs e objetos são reavaliadas quando ela muda).
static func sync_flag() -> String:
	var now := current()
	if String(GameState.get_flag(FLAG, "")) != now:
		GameState.set_flag(FLAG, now)
		var disc := String(state(now).get("unlock", ""))
		if disc != "" and GameState.in_game:
			Discoveries.unlock(disc)
	return now
