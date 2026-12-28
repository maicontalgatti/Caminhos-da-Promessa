class_name Actor3D
extends Node3D
## Corpo 3D de um personagem ou animal do mapa 2D: segue a posição e a direção do
## nó de origem, escolhe a animação pela velocidade real e avisa quando um pé toca
## o chão. Não decide nada: quem anda é o nó 2D.

signal stepped

const DIR := "res://assets/3d/people/"
const PX := 16.0
## Pele, túnica, manto, pano de cabeça, faixa, cabelo, couro, detalhe, olho, íris, lábio, madeira.
const LOOKS := {
	"traveler": ["B08564", "8A6F4E", "6E5138", "D8C8A2", "2F4F7C", "3B2618", "5C3A20", "7E3B2A", "E8E2D6", "2A1A10", "8A4A3A", "6B4A2C"],
	"adina": ["A67A5C", "66758F", "5C6A84", "A9694A", "B08F2E", "2A1C14", "5C3A20", "7E3B2A", "E8E2D6", "2A1A10", "8E4C3E", "6B4A2C"],
	"ezer": ["96694C", "AE9870", "6E5138", "8A6440", "6C4632", "C9C0AE", "5C3A20", "5A3A24", "E8E2D6", "2A1A10", "7E4638", "6B4A2C"],
	"yaron": ["A27656", "8E4136", "4A3A30", "DCCDAA", "C29A3C", "2A1C14", "5C3A20", "2F4F7C", "E8E2D6", "2A1A10", "8A4A3A", "6B4A2C"],
	"ari": ["B58A68", "7F8650", "6E5138", "D8C8A2", "A4683F", "3B2618", "5C3A20", "7E3B2A", "E8E2D6", "2A1A10", "8A4A3A", "6B4A2C"],
	"malik": ["A9744F", "B5874A", "6E5138", "DDD0AC", "35588C", "2A1C14", "5C3A20", "7E4F35", "E8E2D6", "2A1A10", "84483A", "6B4A2C"],
	"ozi": ["A36C48", "5B6E88", "4A3A30", "DCCFA6", "B8942E", "2A1C14", "74481F", "A03A32", "E8E2D6", "2A1A10", "824638", "6B4A2C"],
	"rafi": ["93603F", "8F7B5C", "6E5138", "D6CBB6", "5A3B24", "CFC6B4", "5C3A20", "5A3B24", "E8E2D6", "2A1A10", "7C4436", "6B4A2C"],
	"talia": ["AE7E5C", "98573E", "7A4632", "CFB184", "75853C", "2A1C14", "5C3A20", "75853C", "E8E2D6", "2A1A10", "8E4C3E", "6B4A2C"],
	"oren": ["A5714F", "6C7E48", "4F5D36", "87582E", "B07052", "2A1C14", "5C3A20", "2E2118", "E8E2D6", "2A1A10", "84483A", "6B4A2C"],
	"naama": ["AC7C5A", "78885A", "5E6B45", "D9CAA3", "5E3C26", "2A1C14", "5C3A20", "9A5A36", "E8E2D6", "2A1A10", "8E4C3E", "6B4A2C"],
	"lavi": ["99643F", "A35A38", "6E5138", "50688A", "DCCFB2", "2A1C14", "5C3A20", "A8772E", "E8E2D6", "2A1A10", "7E4436", "6B4A2C"],
	"keren": ["A8795A", "6A5674", "8A7858", "CDC5B1", "93804E", "BDB5A6", "5C3A20", "6A5674", "E8E2D6", "2A1A10", "86503F", "6B4A2C"],
	"sheep": ["4A3A2E", "D8CDB6", "C9BDA6", "8A3A2C", "000000", "4A3A2E", "2A211B", "3A2C24", "E8E2D6", "120C08", "000000", "000000"],
	"goat": ["2A221E", "2E2622", "2E2622", "8A3A2C", "000000", "2A221E", "1E1814", "2A211C", "E8E2D6", "1A1008", "000000", "000000"],
	"donkey": ["8A7A6A", "83756A", "D9CFC0", "7E3B2A", "000000", "3A302A", "2A231E", "B7A48A", "E8E2D6", "120C08", "000000", "000000"],
}
## Personagem do jogo -> modelo. Quem não está aqui não tem corpo 3D próprio.
const MODELS := {"adina": "adina", "ezer": "ezer", "yaron": "yaron", "ari": "ari", "malik": "malik", "ozi": "ozi", "rafi": "rafi", "talia": "talia", "oren": "oren", "naama": "naama", "lavi": "lavi", "keren": "keren", "hp_donkey": "donkey", "sheep": "sheep", "ram": "sheep", "goat": "goat", "donkey": "donkey"}
const SKINS := ["C99F80", "B08564", "875E44", "5C4032"]
const RUN_AT := 3.1

## Nó 2D acompanhado (Player, NPC, HerdSheep ou GearCompanion).
var source: Node2D
var model := ""
var animal := false
var speed := 0.0
var facing_yaw := 0.0
var mesh: MeshInstance3D
var skeleton: Skeleton3D
var material: ShaderMaterial
var scene: RegionScene3D
## Alvo do olhar (posição 3D dos olhos) e quanto a cabeça já virou.
var look_at_point := Vector3.INF
var talking := false
var _anim: AnimationPlayer
var _stride := {"walk": 1.4, "run": 2.6}
var _phase := 0.0
var _state := ""
var _action_left := 0.0
var _prev := Vector2.ZERO
var _cur := Vector2.ZERO
var _speed_raw := 0.0
var _skip := 0.0
var _frame := 0
var _head := -1
var _neck := -1
var _look := Vector2.ZERO
var _colors: Array[Color] = []
var _variant := 0.0


static func model_for(character: String) -> String:
	return String(MODELS.get(character, ""))


func setup(id: String, node: Node2D, region: RegionScene3D) -> void:
	model = id
	source = node
	scene = region
	animal = id in ["sheep", "goat", "donkey"]
	name = "Actor_" + id.to_pascal_case()
	var root: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
	add_child(root)
	_anim = root.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = root.find_children("*", "Skeleton3D", true, false)[0]
	mesh = root.find_children("*", "MeshInstance3D", true, false)[0]
	material = Materials3D.actor()
	mesh.material_override = material
	# a folga cobre braços e panos em movimento (o AABB é o da pose de repouso)
	mesh.extra_cull_margin = 0.6
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for a in _anim.get_animation_list():
		_anim.get_animation(a).loop_mode = Animation.LOOP_NONE if a in ["interact", "gather", "pour", "give", "drink"] else Animation.LOOP_LINEAR
	for b in skeleton.get_bone_count():
		var bn := skeleton.get_bone_name(b).to_lower()
		if bn == "head":
			_head = b
		elif bn == "neck":
			_neck = b
		elif bn.begins_with("thigh") or bn.begins_with("upf"):
			var leg := skeleton.get_bone_global_rest(b).origin.y
			_stride = {"walk": leg * 1.25, "run": leg * 2.0} if animal else {"walk": (leg - 0.08) * 1.62, "run": (leg - 0.08) * 3.0}
	_colors.assign((LOOKS.get(id, LOOKS.traveler) as Array).map(func(h: String) -> Color: return Color(h)))
	_push_colors()
	_variant = fposmod(node.get_instance_id() * 0.6180339, 1.0) if node else 0.0
	if animal:
		var k := lerpf(0.90, 1.08, _variant)
		root.scale = Vector3.ONE * k
		_stride.walk *= k
		_stride.run *= k
	_cur = node.global_position if node else Vector2.ZERO
	_prev = _cur
	facing_yaw = _target_yaw()
	rotation.y = facing_yaw
	_play("idle", 0.0)
	_anim.seek(_variant * _anim.current_animation_length)
	_place(_cur)


## Passo em andamento (0..1), para o balanço da câmera em primeira pessoa.
func gait_phase() -> float:
	return _phase


## Meio das duas mãos, no mundo: onde fica o que se carrega.
func hands() -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for b in skeleton.get_bone_count():
		if skeleton.get_bone_name(b).to_lower().begins_with("hand"):
			sum += skeleton.global_transform * skeleton.get_bone_global_pose(b).origin
			n += 1
	return sum / n if n > 0 else top()


func set_part(index: int, color: Color) -> void:
	_colors[index] = color
	_push_colors()


func part_color(index: int) -> Color:
	return _colors[index]


func _push_colors() -> void:
	material.set_shader_parameter("part_color", Materials3D.linear(_colors))


func _source_facing() -> Vector2:
	if source is Player:
		return (source as Player).facing
	if source is NPC:
		return (source as NPC).facing
	var f: Variant = source.get("_facing")
	return f if f is Vector2 else Vector2.DOWN


func _target_yaw() -> float:
	var f := _source_facing() if is_instance_valid(source) else Vector2.DOWN
	return atan2(f.x, f.y) if f.length_squared() > 0.0001 else facing_yaw


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(source):
		return
	_prev = _cur
	_cur = source.global_position
	# teleporte (rotina, entrada, debug): sem arrastar o corpo pelo mapa
	if _prev.distance_to(_cur) > 40.0:
		_prev = _cur
		_speed_raw = 0.0
		return
	_speed_raw = _prev.distance_to(_cur) / PX * Engine.physics_ticks_per_second


func snap() -> void:
	_cur = source.global_position
	_prev = _cur
	facing_yaw = _target_yaw()
	_place(_cur)


func _place(p: Vector2) -> void:
	var x := p.x / PX
	var z := p.y / PX
	position = Vector3(x, scene.height_at(x, z) if scene else 0.0, z)


## Atualiza posição e animação. `detail` cai com a distância: 1 = todo quadro,
## n = um quadro a cada n, 0 = só a posição.
func tick(delta: float, detail: int) -> void:
	if not is_instance_valid(source):
		return
	_place(_prev.lerp(_cur, Engine.get_physics_interpolation_fraction()))
	speed = lerpf(speed, _speed_raw, 1.0 - exp(-delta * 14.0))
	facing_yaw = _target_yaw()
	var turn := 1.0 - exp(-delta * (9.0 if speed > 0.4 else 5.5))
	rotation.y = lerp_angle(rotation.y, facing_yaw, turn)
	_skip += delta
	_frame += 1
	if detail <= 0 or (_frame + int(_variant * 8.0)) % detail != 0:
		return
	var dt := _skip
	_skip = 0.0
	_animate(dt)


func _animate(dt: float) -> void:
	_action_left = maxf(_action_left - dt, 0.0)
	var moving := speed > 0.25
	if moving:
		_action_left = 0.0
	if _action_left <= 0.0:
		if moving:
			_play("run" if speed > (RUN_AT if _state != "run" else RUN_AT * 0.85) * (0.55 if animal else 1.0) else "walk", 0.18)
		elif talking and not animal:
			_play("talk", 0.35)
		elif animal and fposmod(Time.get_ticks_msec() / 1000.0 * 0.043 + _variant, 1.0) < 0.62:
			_play("graze", 0.9)
		else:
			_play("idle", 0.28)
	var rate := 1.0
	if moving and _state in ["walk", "run"]:
		var len := _anim.current_animation_length
		rate = clampf(speed / float(_stride[_state]) * len, 0.35, 2.4)
		var before := _phase
		_phase = fposmod(_phase + dt * rate / len, 1.0)
		if int(before * 2.0) != int(_phase * 2.0):
			stepped.emit()
	_anim.advance(dt * rate)
	_turn_head(dt)


func _play(anim: String, blend: float) -> void:
	if _state == anim or not _anim.has_animation(anim):
		return
	var gait := _state in ["walk", "run"] and anim in ["walk", "run"]
	_state = anim
	_anim.play(anim, blend)
	if gait:
		_anim.seek(_phase * _anim.current_animation_length)
	elif anim in ["walk", "run"]:
		_phase = 0.0


## Toca um gesto. `hold` = em laço até release() (ou até andar). false = não há o gesto.
func action(anim: String, hold := false) -> bool:
	if animal or not _anim.has_animation(anim):
		return false
	_state = ""
	_play(anim, 0.45 if hold else 0.15)
	_action_left = INF if hold else _anim.get_animation(anim).length - 0.2
	return true


func action_length() -> float:
	return _anim.get_animation(_state).length if _anim.has_animation(_state) else 0.0


func release() -> void:
	_action_left = 0.0


## Mão "l" ou "r", no mundo (o punho).
func hand(side: String) -> Vector3:
	var i := skeleton.find_bone("hand." + side.to_upper())
	if i < 0:
		i = skeleton.find_bone("hand_" + side.to_upper())
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin if i >= 0 else top()


## A cabeça acompanha quem está por perto, sem passar do que um pescoço vira.
func _turn_head(dt: float) -> void:
	var want := Vector2.ZERO
	if look_at_point.is_finite() and _head >= 0 and _state in ["idle", "talk", "walk"]:
		var eye := position + Vector3(0, 1.55 if not animal else 0.8, 0)
		var to := look_at_point - eye
		var yaw := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
		if absf(yaw) < 1.75 and to.length() < 5.0:
			want = Vector2(clampf(yaw, -1.0, 1.0), clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.4, 0.4))
	_look = _look.lerp(want, 1.0 - exp(-dt * 4.0))
	if _look.length_squared() < 0.0004:
		return
	for part in [[_neck, 0.4], [_head, 0.6]]:
		if part[0] < 0:
			continue
		var g := skeleton.get_bone_global_pose(part[0])
		var rot := Basis(Vector3.UP, _look.x * part[1]) * Basis(Vector3.RIGHT, _look.y * part[1])
		g.basis = rot * g.basis
		var parent := skeleton.get_bone_parent(part[0])
		var local := skeleton.get_bone_global_pose(parent).affine_inverse() * g if parent >= 0 else g
		skeleton.set_bone_pose_rotation(part[0], local.basis.get_rotation_quaternion())


## Altura do topo da cabeça, para avisos e balões.
func top() -> Vector3:
	return position + Vector3(0, mesh.get_aabb().size.y * mesh.get_parent_node_3d().get_parent_node_3d().scale.y + 0.12, 0)


# --- Viajante: tom de pele e peças da feira -------------------------------------

func apply_traveler_look() -> void:
	_colors.assign((LOOKS.traveler as Array).map(func(h: String) -> Color: return Color(h)))
	_colors[0] = Color(SKINS[TravelerLook.skin_index()])
	match Market.equipped("clothing"):
		"travel_cloak": _colors[1] = Color("5E4A38")
		"shepherd_mantle": _colors[1] = Color("3A302A")
		"blue_tunic": _colors[1] = Color("3E5474")
		"linen_tunic": _colors[1] = Color("C4B796")
	match Market.equipped("head"):
		"head_band": _colors[7] = Color("8E2F26")
		"dyed_headcloth": _colors[3] = Color("7C4A5C")
		"long_headcloth": _colors[3] = Color("E2D9C2")
	_push_colors()
