class_name Stage3D
extends RefCounted
## Cena dirigida vista em 3D. Quem toca a cena é o SceneDirector (passos, legendas,
## pular, on_end); aqui só se lê o que ele criou no mapa 2D: figurantes, câmera,
## efeitos e cor da luz. As silhuetas do 2D continuam vultos escuros, sem rosto.

const PX := 16.0
## Pessoas de estatura comum que se alternam nas silhuetas sem corpo definido.
const ADULTS := ["oren", "malik", "lavi", "yaron"]
## Silhuetas com corpo certo: nome no fim do sprite -> modelo.
const BODY := {"bf_ruth": "talia", "bf_servant": "naama"}
## Tipo do SceneActor -> corpos: [modelo ("" = um dos adultos), x, z (m), tamanho, cajado].
const CAST := {
	"family": [["", -0.45, 0.0, 1.0, false], ["naama", 0.45, 0.1, 1.0, false], ["ari", 0.0, 0.55, 1.0, false]],
	"flock": [["sheep", -0.95, 0.0, 1.0, false], ["sheep", 0.0, -0.75, 1.0, false], ["sheep", 0.9, 0.1, 1.0, false], ["sheep", -0.3, 0.95, 1.0, false], ["sheep", 1.2, 1.05, 1.0, false]],
	"camel": [["camel", 0.0, 0.0, 1.0, false]],
	"donkey": [["donkey", 0.0, 0.0, 1.0, false]],
	"sheep": [["sheep", 0.0, 0.0, 1.0, false]],
	"goat": [["goat", 0.0, 0.0, 1.0, false]],
	"child": [["ari", 0.0, 0.0, 1.0, false]],
	"youth": [["shai", 0.0, 0.0, 0.92, false]],
	"elder": [["ezer", 0.0, 0.0, 1.0, true]],
	"staff": [["", 0.0, 0.0, 1.0, true]],
	"merchant": [["ozi", 0.0, 0.0, 1.0, true]],
	"person": [["", 0.0, 0.0, 1.0, false]],
}


## Um dos corpos de um figurante que vale por vários (família, rebanho).
class Member extends Node2D:
	var lead: SceneActor
	var facing: Vector2:
		get: return lead.facing if is_instance_valid(lead) else Vector2.DOWN
	var pose: String:
		get: return lead.pose if is_instance_valid(lead) else "stand"


var director: SceneDirector
var map: GameMap
var _base := Color.WHITE
## Nó 2D -> {model, scale, staff, dark, who}
var bodies := {}


func begin(d: SceneDirector, m: GameMap) -> void:
	director = d
	map = m
	_base = m.ensure_lighting().color
	# CanvasLayer não herda o "visible" do mapa: o clarão 2D apareceria por cima do 3D
	if is_instance_valid(d._glow_layer):
		d._glow_layer.visible = false


## Corpos para os figurantes que ainda não têm. true = entrou alguém novo.
func refresh() -> bool:
	var fresh := false
	for k: Variant in bodies.keys():
		if not is_instance_valid(k) or (k as Node).is_queued_for_deletion():
			bodies.erase(k)
	for a: Variant in director._actors.values():
		if is_instance_valid(a) and not (a as Node).is_queued_for_deletion() and not (a as Node).has_meta("staged"):
			(a as Node).set_meta("staged", true)
			_dress(a as SceneActor)
			fresh = true
	return fresh


func _dress(a: SceneActor) -> void:
	if not a.is_silhouette():
		bodies[a] = {"model": Actor3D.model_for(a.sprite_id), "who": a.sprite_id, "scale": 1.0, "staff": false, "dark": false}
		return
	var list: Array = CAST.get(a.kind, [])
	for i in list.size():
		var c: Array = list[i]
		var node: Node2D = a
		if list.size() > 1:
			var m := Member.new()
			m.lead = a
			m.position = Vector2(c[1], c[2]) * PX
			a.add_child(m)
			node = m
		var body := String(c[0])
		if body == "":
			body = ADULTS[posmod(hash(a.actor_id), ADULTS.size())]
		for k: String in BODY:
			if a.sprite_id.ends_with(k):
				body = BODY[k]
		bodies[node] = {"model": body, "who": "", "scale": float(c[3]), "staff": bool(c[4]) or a.sprite_id.contains("staff"), "dark": true}


func _live(effect: String) -> Array[SceneFx]:
	var out: Array[SceneFx] = []
	for f: Variant in director._effects.values():
		if is_instance_valid(f) and (f as SceneFx).effect == effect and not (f as SceneFx).is_queued_for_deletion():
			out.append(f)
	return out


## Tempo que a cena pede ("" = o do jogo).
func weather() -> String:
	for w: String in ["rain", "wind"]:
		if not _live(w).is_empty():
			return w
	return ""


## Força da tempestade no mar (0..1), já animada pela cena.
func storm() -> float:
	var s := 0.0
	for f in _live("waves"):
		s = maxf(s, SceneFx.sea)
	return clampf(s, 0.0, 1.0)


## Nuvens baixas de poeira: [{at: Vector2 (m), radius (m), count}].
func dust() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in _live("dust"):
		out.append({"at": f.position / PX, "radius": float(f.params.get("radius", 40.0)) / PX, "count": int({"low": 10, "medium": 18, "high": 28}.get(String(f.params.get("density", "low")), 10))})
	return out


## Quanto a cor de um clarão puxa para o fogo (0 = branco da glória, 1 = brasa).
static func warmth(c: Color) -> float:
	return clampf((c.r - c.b) * 1.35 - 0.12, 0.0, 1.0)


## Clarões da cena: {at (m), radius (m), strength, warm, points}. Na luz, y do nó 2D é subida
## ("rise"), e não ida para o norte. "height" (m) nos params põe os pontos no alto.
func glows(scene: RegionScene3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in _live("light_glow"):
		if f._points.is_empty() or f.strength <= 0.004:
			continue
		var high := float(f.params.get("height", 0.0))
		var up := high - f.position.y / PX
		var center := Vector2.ZERO
		for q in f._points:
			center += q / f._points.size()
		var pts := PackedVector3Array()
		var mid := Vector3.ZERO
		for q in f._points:
			var p := Vector3(q.x / PX, 0.0, q.y / PX)
			p.y = maxf(scene.height_at(p.x, p.z), scene.water_level) + up
			if high > 0.0:
				# luzes no céu: o que no desenho 2D é "mais acima" aqui é altura, não distância
				p.z = lerpf(center.y / PX, p.z, 0.25)
				p.y = maxf(scene.height_at(center.x / PX, center.y / PX), scene.water_level) + up + (center.y - q.y) / PX
			pts.append(p)
			mid += p
		out.append({"at": mid / pts.size(), "radius": f.glow_radius / PX, "strength": f.strength, "warm": warmth(SceneFx._color(f.params, SceneFx.WARM)), "points": pts})
	return out


## Coluna de nuvem ou de fogo: {at, height, width (m), strength, cloud, fire}.
func pillars(scene: RegionScene3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in _live("pillar"):
		var p := Vector3(f.position.x / PX, 0.0, f.position.y / PX)
		p.y = maxf(scene.height_at(p.x, p.z), scene.water_level)
		var form := String(f.params.get("form", "cloud"))
		out.append({"at": p, "height": float(f.params.get("height", 96.0)) / PX * 1.9, "width": float(f.params.get("width", 28.0)) / PX, "strength": f.strength,
			"cloud": form != "fire", "fire": 0.0 if form == "cloud" else (1.0 if form == "fire" else 0.55)})
	return out


## 0..1: quanto a cena tem de alto para mostrar perto de `at` (m): coluna ou luzes no céu.
func tall(at: Vector3, glows_now: Array[Dictionary], pillars_now: Array[Dictionary]) -> float:
	var up := 0.0
	for p in pillars_now:
		up = maxf(up, p.strength * smoothstep(26.0, 16.0, Vector2(p.at.x - at.x, p.at.z - at.z).length()))
	for g in glows_now:
		if g.points.size() > 1 and g.at.y - at.y > 3.0:
			up = maxf(up, minf(g.strength * 1.25, 1.0))
	return up


## Para que lado (m) a câmera se desloca a fim de a coluna caber no quadro.
func lean(at: Vector3, pillars_now: Array[Dictionary]) -> float:
	for p in pillars_now:
		if p.strength > 0.3 and absf(p.at.x - at.x) < 16.0 and absf(p.at.z - at.z) < 22.0:
			return clampf((p.at.x - at.x) * 0.45, -5.0, 5.0)
	return 0.0


func walls() -> SceneFx:
	var got := _live("water_walls")
	return got[0] if not got.is_empty() else null


## Figurantes que não são gente nem bicho de andar: barcos e bandos de codornizes.
func of_kind(kind: String) -> Array[SceneActor]:
	var out: Array[SceneActor] = []
	for a: Variant in director._actors.values():
		if is_instance_valid(a) and (a as SceneActor).kind == kind and not (a as Node).is_queued_for_deletion():
			out.append(a)
	return out


## Cor que o passo "tint" pôs no mapa, em relação à do começo da cena.
func grade() -> Color:
	if not map.lighting_locked:
		return Color.WHITE
	var c := map.ensure_lighting().color
	return Color(clampf(c.r / maxf(_base.r, 0.05), 0.0, 2.0), clampf(c.g / maxf(_base.g, 0.05), 0.0, 2.0), clampf(c.b / maxf(_base.b, 0.05), 0.0, 2.0))


## Aproximação pedida pela cena (1 = a normal); 0 = a câmera está com o viajante.
func zoom(player: Player) -> float:
	var cam := director._cam
	if not is_instance_valid(cam) or cam.is_queued_for_deletion():
		return 0.0
	return cam.zoom.x / maxf(player.camera.zoom.x, 0.01)
