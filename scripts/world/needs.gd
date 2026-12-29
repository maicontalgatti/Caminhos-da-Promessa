class_name Needs
extends RefCounted
## Água e comida do modo Peregrino. Guarda só o momento do último gole e da
## última refeição ("needs:water", "needs:food"); o nível sai do tempo passado.
## Chegar a zero nunca machuca nem encerra o jogo: o viajante só deixa de correr.

const KINDS := ["water", "food"]
const LABELS := {"water": "Água", "food": "Comida"}


static func _def() -> Dictionary:
	return PlayMode.data().get("needs", {})


static func flag(kind: String) -> String:
	return "needs:" + kind


static func span(kind: String) -> float:
	var s := float(_def().get(kind + "_span", 600.0))
	if kind == "water" and Inventory.count(String(_def().get("skin_item", ""))) > 0:
		s *= float(_def().get("skin_factor", 1.0))
	return s


static func level(kind: String) -> float:
	if not PlayMode.needs_enabled():
		return 1.0
	return clampf(1.0 - (WorldClock.now() - float(GameState.get_flag(flag(kind), 0.0))) / span(kind), 0.0, 1.0)


static func satisfy(kind: String) -> void:
	GameState.set_flag(flag(kind), WorldClock.now())


static func refill() -> void:
	for k in KINDS:
		satisfy(k)


static func can_run() -> bool:
	return level("water") > 0.0 and level("food") > 0.0


static func is_food(item_id: String) -> bool:
	return item_id in _def().get("foods", [])


static func is_water_dialogue(dialogue_id: String) -> bool:
	return dialogue_id in _def().get("water_dialogues", [])


## Beber numa fonte ou poço examinado. true se fez diferença.
static func drink_at(dialogue_id: String) -> bool:
	if not PlayMode.needs_enabled() or not is_water_dialogue(dialogue_id) or level("water") > 0.9:
		return false
	satisfy("water")
	return true


## Comer um item da bolsa. "" se comeu; senão o motivo.
static func eat(item_id: String) -> String:
	if not PlayMode.needs_enabled() or not is_food(item_id):
		return "Isto não se come."
	if level("food") > 0.9:
		return "Você ainda está satisfeito."
	if not Inventory.remove(item_id, 1, "eat"):
		return "Não há mais."
	satisfy("food")
	return ""
