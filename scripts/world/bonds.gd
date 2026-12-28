class_name Bonds
extends RefCounted
## Laços com moradores fictícios (data/living/bonds.json). Cada laço é uma
## lista de momentos vividos, com a condição que mostra que aconteceram; o
## nível é quantos já valem. Tudo sai do que o save já guarda (missões,
## escolhas, eventos), então não há pontos a acumular nem campo novo.

const PATH := "res://data/living/bonds.json"

static var _bonds: Dictionary = {}
static var _order: Array[String] = []


static func all() -> Array[String]:
	if _bonds.is_empty():
		var d: Variant = JsonUtil.read_file(PATH)
		if d is Dictionary:
			for b in d.get("bonds", []):
				_bonds[String(b.id)] = b
				_order.append(String(b.id))
	return _order


static func bond(id: String) -> Dictionary:
	all()
	return _bonds.get(id, {})


## Momentos já vividos com o personagem, na ordem dos dados.
static func moments(id: String) -> Array:
	var out: Array = []
	for m in bond(id).get("moments", []):
		if Conditions.check(m.get("if")):
			out.append(m)
	return out


static func level(id: String) -> int:
	return moments(id).size()


static func total(id: String) -> int:
	return bond(id).get("moments", []).size()
