class_name Hands3D
extends Node3D
## O que o viajante faz com as mãos: escolhe o gesto para cada interação, põe nas mãos
## o que ele segura (cântaro, corda, água, o item colhido) e, em primeira pessoa, mostra
## os braços e leva o olhar até eles. Só encena: quem decide é o jogo 2D.
## O cocho tem encenação própria (trough3d.gd).

## Começo do texto da interação -> gesto. Sem correspondência: "interact" (tocar).
const VERBS := {"Beber": "drink", "Sentar": "warm", "Descansar": "warm", "Olhar o fogo": "warm", "Olhar o chão": "interact",
	"Olhar": "look", "Observar": "look", "Moer": "grind", "Ceifar": "reap", "Assar": "work", "Bater": "work"}
## Diálogos em que o texto não diz o que as mãos fazem.
const BY_DIALOGUE := {"oven_examine": "work", "ezer_wheel": "work", "adina_loom": "work"}
## Gestos que continuam enquanto a conversa está aberta.
const HELD := ["draw", "warm", "grind", "work", "reap", "look"]
const WELL := "well_examine"
## Poço (well() em tools/art3d/bl_props.py), a partir do ponto do objeto no mapa.
const BEAM := Vector3(-0.20, 1.70, -0.30)
const JAR_DOWN := -0.75
const JAR_UP := 0.98
const HAUL := 3.2
const JAR_SCALE := 0.82

var view: View3D
var kind := ""
var _well := Vector3.INF
var _jar_y := JAR_UP
var _jar_to := JAR_UP
var _raised := false
var _time := 0.0
var _length := 0.0
var _jar := MeshInstance3D.new()
var _item := MeshInstance3D.new()
var _water := MeshInstance3D.new()
var _rope: Array[MeshInstance3D] = []
var _arms: MeshInstance3D
var _gift := false


func setup(v: View3D) -> void:
	view = v
	_jar.mesh = v._prop_meshes.jar
	_item.scale = Vector3.ONE * 0.62
	var disc := CylinderMesh.new()
	disc.top_radius = 0.042
	disc.bottom_radius = 0.030
	disc.height = 0.012
	disc.radial_segments = 10
	disc.rings = 0
	_water.mesh = disc
	var wet := ShaderMaterial.new()
	wet.shader = Materials3D.shader("water")
	wet.set_shader_parameter("level", 0.6)
	_water.material_override = wet
	for i in 2:
		var r := MeshInstance3D.new()
		r.mesh = _rope_mesh()
		_rope.append(r)
	for m: MeshInstance3D in [_jar, _item, _water] + _rope:
		m.visible = false
		add_child(m)
	_arms = arms_of(v.traveler)
	Inventory.moved.connect(_on_moved)
	DialogueManager.dialogue_ended.connect(_on_talk_ended)


## Corda de um metro para baixo, a ser esticada; usa a palha da cena, pela cor.
static func _rope_mesh() -> Mesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.011
	c.bottom_radius = 0.011
	c.height = 1.0
	c.radial_segments = 5
	c.rings = 0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("6E5A3A")
	c.material = m
	return c


## Só os braços do corpo, com o mesmo esqueleto: é o que se vê em primeira pessoa.
static func arms_of(a: Actor3D) -> MeshInstance3D:
	var keep := {}
	for i in a.mesh.skin.get_bind_count():
		var n := String(a.mesh.skin.get_bind_name(i))
		if n == "":
			n = a.skeleton.get_bone_name(a.mesh.skin.get_bind_bone(i))
		n = n.to_lower()
		if n.begins_with("arm") or n.begins_with("forearm") or n.begins_with("hand"):
			keep[i] = true
	var out := ArrayMesh.new()
	for s in a.mesh.mesh.get_surface_count():
		var arr := a.mesh.mesh.surface_get_arrays(s)
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var count: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var per := bones.size() / count
		var arm := PackedByteArray()
		arm.resize(count)
		for v in count:
			var w := 0.0
			for k in per:
				if keep.has(bones[v * per + k]):
					w += weights[v * per + k]
			arm[v] = 1 if w > 0.6 else 0
		var kept := PackedInt32Array()
		for t in range(0, index.size(), 3):
			if arm[index[t]] and arm[index[t + 1]] and arm[index[t + 2]]:
				kept.append_array([index[t], index[t + 1], index[t + 2]])
		if kept.is_empty():
			continue
		arr[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, a.mesh.mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	var mi := MeshInstance3D.new()
	mi.name = "Arms"
	mi.mesh = out
	mi.skin = a.mesh.skin
	mi.material_override = a.material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	mi.visible = false
	a.mesh.get_parent().add_child(mi)
	mi.skeleton = mi.get_path_to(a.skeleton)
	return mi


static func gesture_for(it: Interactable) -> String:
	if it.kind == Interactable.Kind.COLLECT:
		return "gather"
	if it.kind == Interactable.Kind.TALK:
		return ""
	if BY_DIALOGUE.has(it.dialogue_id):
		return BY_DIALOGUE[it.dialogue_id]
	var text := it.get_prompt()
	for v: String in VERBS:
		if text.begins_with(v):
			return VERBS[v]
	return "interact"


## Chamado quando o viajante interage, antes de a conversa abrir.
func on_interact(it: Interactable) -> void:
	var g := gesture_for(it)
	if g == "":
		return
	var at := View3D.to_3d(it.global_position, view.scene)
	if it.dialogue_id == WELL:
		var body := it.get_parent() as Node2D
		_well = View3D.to_3d(body.global_position, view.scene)
		if Inventory.count("clay_jar") > 0 and QuestManager.status("canaan_wells") == "active" and GameState.get_flag("wells_trough_full") != true:
			g = "draw"
	if g == "gather" and it.get_parent() is Pickup:
		_item.mesh = view._prop_meshes.get(String(View3D.ITEM_MESH.get((it.get_parent() as Pickup).item_id, "")))
		at = View3D.to_3d((it.get_parent() as Node2D).global_position, view.scene)
	else:
		_item.mesh = null
	play(g, at)


func play(g: String, at := Vector3.INF) -> void:
	stop()
	if not view.traveler.action(g, g in HELD):
		return
	kind = g
	_time = 0.0
	_length = view.traveler.action_length()
	if at.is_finite():
		var to := at - view.traveler.position
		if Vector2(to.x, to.z).length() > 0.15:
			view.player.face(Vector2(to.x, to.z))
	if g == "draw":
		_raised = false
		_jar_y = JAR_UP
		_jar_to = JAR_DOWN


func stop() -> void:
	if kind == "":
		return
	kind = ""
	_gift = false
	view.traveler.release()
	for m: MeshInstance3D in [_jar, _item, _water] + _rope:
		m.visible = false


func active() -> bool:
	return kind != "" or (view.trough != null and view.trough.pouring())


## Entregar e receber: o objeto passa de mão em mão com quem conversa.
func _on_moved(id: String, delta: int, source: String) -> void:
	if not view.active:
		return
	if kind == "draw" and id == "clay_jar_full" and delta > 0:
		_jar_to = JAR_UP
		_raised = true
		return
	var partner := view._partner()
	if partner == null or partner.animal or not source in ["deliver", "dialogue"]:
		return
	if delta > 0 and _gift:
		return
	var mesh_id := "jar" if id in ["clay_jar", "clay_jar_full"] else String(View3D.ITEM_MESH.get(id, ""))
	play("give", partner.position)
	_item.mesh = view._prop_meshes.get(mesh_id if mesh_id != "" else "sack")
	_gift = true
	partner.action("give")


func _on_talk_ended(_id: String) -> void:
	# a corda termina de subir mesmo que a leitura tenha sido rápida
	if kind in HELD and not (kind == "draw" and _raised and _jar_y < JAR_UP - 0.02):
		stop()


func _process(delta: float) -> void:
	if view == null or not view.active or not is_instance_valid(view.traveler):
		return
	if kind != "":
		_time += delta
		var over := _time >= _length and not kind in HELD
		if over or view.traveler.speed > 0.25 or (kind == "draw" and _raised and _jar_y >= JAR_UP - 0.005 and not DialogueManager.is_active()):
			stop()
		else:
			_hold(delta)
	var inside := view.rig.first_amount() > 0.55
	# a mão em pala taparia a vista de quem olha por ela
	_arms.visible = inside and active() and kind != "look"
	var at := view.traveler.hands()
	if kind == "draw":
		# olha para a boca do poço, de onde o cântaro sobe
		at = at.lerp(_well + Vector3(0, 0.95, BEAM.z), 0.6)
	view.rig.watch(_eyes() if active() else Vector3.INF, at, kind == "look")


## Altura dos olhos no corpo animado: agachar baixa a vista junto.
func _eyes() -> Vector3:
	var t := view.traveler
	return t.skeleton.global_transform * t.skeleton.get_bone_global_pose(t._head).origin + Vector3(0, 0.10, 0)


func _hold(delta: float) -> void:
	var t := view.traveler
	var fwd := t.global_basis.z.normalized()
	match kind:
		"draw":
			_jar_y = move_toward(_jar_y, _jar_to, delta * (JAR_UP - JAR_DOWN) / HAUL)
			var beam := _well + BEAM
			var foot := Vector3(beam.x, _well.y + _jar_y, beam.z)
			_jar.visible = true
			_jar.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * JAR_SCALE), foot - Vector3(0, 0.55 * JAR_SCALE, 0))
			var hold := t.hand("l") if t.hand("l").y > t.hand("r").y else t.hand("r")
			_stretch(_rope[0], beam, foot)
			_stretch(_rope[1], beam, hold + Vector3(0, -0.35, 0))
		"gather":
			var k := _time / _length
			_item.visible = _item.mesh != null and k > 0.34 and k < 0.72
			_item.global_position = t.hand("r") + fwd * 0.07 + Vector3(0, -0.05, 0)
		"give":
			var k := _time / _length
			_item.visible = _item.mesh != null and k > 0.12 and k < 0.72
			_item.global_position = t.hands() + fwd * 0.09 + Vector3(0, 0.02, 0)
		"drink":
			var k := _time / _length
			_water.visible = k > 0.30 and k < 0.66
			_water.global_position = t.hands() + fwd * 0.05 + Vector3(0, 0.015, 0)


static func _stretch(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var len := maxf(d.length(), 0.01)
	var y := d / len
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	m.global_transform = Transform3D(Basis(x, y * len, x.cross(y)), (a + b) * 0.5)
	m.visible = true
