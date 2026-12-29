class_name PlayMode
extends RefCounted
## Modo de jogo e origem do viajante (data/living/traveler.json), guardados em
## flags ("traveler:mode", "traveler:origin"). O modo muda só a ajuda na tela, o
## ritmo e o acesso às experiências; a origem dá falas e soluções próprias.
## Nenhum dos dois muda o que os relatos bíblicos contam.

const PATH := "res://data/living/traveler.json"
const MODE_FLAG := "traveler:mode"
const ORIGIN_FLAG := "traveler:origin"
const DEFAULT_MODE := "journey"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d: Variant = JsonUtil.read_file(PATH)
		if d is Dictionary:
			_data = d
	return _data


static func modes() -> Array:
	return data().get("modes", [])


static func origins() -> Array:
	return data().get("origins", [])


static func _find(list: Array, id: String) -> Dictionary:
	for e in list:
		if String(e.id) == id:
			return e
	return {}


static func mode() -> String:
	var id := String(GameState.get_flag(MODE_FLAG, DEFAULT_MODE))
	return id if not _find(modes(), id).is_empty() else DEFAULT_MODE


static func mode_def(id: String = "") -> Dictionary:
	return _find(modes(), id if id != "" else mode())


## Origem escolhida; "" em partidas de antes desta opção.
static func origin() -> String:
	return String(GameState.get_flag(ORIGIN_FLAG, ""))


static func origin_def(id: String = "") -> Dictionary:
	return _find(origins(), id if id != "" else origin())


static func set_mode(id: String) -> void:
	if _find(modes(), id).is_empty():
		return
	GameState.set_flag(MODE_FLAG, id)
	if needs_enabled():
		Needs.refill()


## Escolhe a origem; o presente de partida é dado só na primeira vez.
static func set_origin(id: String) -> void:
	var o := _find(origins(), id)
	if o.is_empty():
		return
	GameState.set_flag(ORIGIN_FLAG, id)
	if GameState.get_flag("traveler:gift") == true:
		return
	GameState.set_flag("traveler:gift", true)
	for it in o.get("gift", []):
		Inventory.add(String(it.item), int(it.get("qty", 1)), "reward", true)


static func shows_guide() -> bool:
	return bool(mode_def().get("guide", true))


## "full", "short" (só o objetivo) ou "none".
static func tracker() -> String:
	return String(mode_def().get("tracker", "full"))


static func needs_enabled() -> bool:
	return bool(mode_def().get("needs", false))


## Contemplativo: todas as experiências prontas ficam abertas no Mapa das Escrituras.
static func opens_all() -> bool:
	return bool(mode_def().get("open_map", false))
