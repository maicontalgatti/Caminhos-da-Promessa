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
	"hapu": ["8A5A3C", "E4DCC8", "6E5138", "D8C8A2", "B8734D", "1E1612", "8A744E", "B8734D", "E8E2D6", "1E120A", "6E3C30", "6B4A2C"],
	"shai": ["B4835C", "D8CAA8", "B8946A", "D8C8A2", "5A3D27", "2B1D14", "6D4420", "795437", "E8E2D6", "2A1A10", "8A4A3A", "6B4A2C"],
	"camel": ["B08E62", "BFA073", "CDBE9C", "7E3B2A", "000000", "8A6A48", "4A3A2C", "8A6E4C", "E8E2D6", "120C08", "000000", "000000"],
	"dog": ["C8A272", "CDAA78", "E0C79C", "7E3B2A", "000000", "B8946A", "4A3A2E", "2E2420", "E8E2D6", "120C08", "000000", "000000"],
	"cattle": ["B08A62", "BC9A74", "8B5A2B", "7E3B2A", "000000", "5A4632", "4A4034", "B89A84", "E8E2D6", "120C08", "000000", "000000"],
	"cat": ["C9A871", "CBAA74", "E2CDA2", "7E3B2A", "000000", "9C7A46", "3A2C22", "A8705E", "E8E2D6", "4A5A1C", "000000", "000000"],
	"goose": ["C8782E", "9A8F7E", "E2DCD0", "7E3B2A", "000000", "5E554A", "B8662A", "C8782E", "E8E2D6", "120C08", "000000", "000000"],
}
## Bichos: não conversam por gestos, pastam e têm sombra comprida.
const BEASTS := ["sheep", "goat", "donkey", "dog", "cattle", "cat", "goose", "camel"]
## Quem usa o corpo de outro com roupa própria: modelo, pele, túnica, manto, pano de cabeça, faixa, cabelo
## (as cores são as do sprite 2D, tools/art_gen). O resto vem do modelo.
const CAST := {
	"hadar": ["ezer", "93603F", "6D5A40", "8B5A2B", "CFC4AC", "3D2A1A", "D8D0C0"],
	"gadi": ["hapu", "B4835C", "CFC3A6", "6E5138", "D8C8A2", "7A8B3A", "3A2618"],
	"bf_ilan": ["oren", "A5714F", "DCCFB2", "6E5138", "E6DBC2", "6D4420", "5A3820"],
	"bf_tova": ["keren", "AE8060", "8A6A4A", "D8CCB0", "DCD0B4", "5A3D27", "D8D0C0"],
	"bf_tova_home": ["keren", "AE8060", "8A6A4A", "D8CCB0", "DCD0B4", "5A3D27", "D8D0C0"],
	"bf_reaper": ["malik", "9C6843", "DED4BC", "6E5138", "CFC3AA", "A08A5E", "2B1D14"],
	"liora": ["talia", "AE7E5C", "7A5F7A", "7A4632", "D8CBB0", "A08A5E", "2A1C14"],
	"bn_tamir": ["ezer", "9C6843", "5E4228", "CFC7B2", "D0BF98", "3D2A1A", "5A5048"],
	"bn_tamir_asleep": ["ezer", "9C6843", "5E4228", "CFC7B2", "D0BF98", "3D2A1A", "5A5048"],
	"bn_shai": ["shai", "B4835C", "DDD0B2", "B8946A", "D8C8A2", "5A3D27", "2B1D14"],
	"bn_rep_shepherd_a": ["lavi", "A5714F", "7A5634", "4A3420", "D8CCB0", "3D302A", "5A3820"],
	"bn_rep_shepherd_b": ["shai", "93603F", "8A8A84", "D8CCB0", "D8C8A2", "3D302A", "1E1612"],
	"bn_rep_shepherd_c": ["yaron", "B4835C", "D8CCB0", "9E5A46", "8B5A2B", "5A3D27", "8A6238"],
	"eitan": ["oren", "93603F", "5F7F8A", "6E5138", "D0BF98", "D8CCB4", "4A4038"],
	"dalia": ["naama", "AE7852", "9E4A3A", "5E6B45", "DED2B6", "D8CCB0", "2B1D14"],
	"tovi": ["ari", "BE8659", "D0BF98", "6E5138", "D8C8A2", "4A8BA0", "2B1D14"],
	"sea_tzvi": ["ezer", "A5714F", "CFC3A6", "5A3D27", "D0BF98", "795437", "DDD6C8"],
	"sea_shira": ["adina", "B4835C", "D0BF98", "6A5038", "AE9060", "8E5E36", "2E1D12"],
	"sea_beni": ["ari", "BE8659", "D8CCB0", "6E5138", "D8C8A2", "A08A5E", "2B1D14"],
	"sea_dror": ["ozi", "AE7852", "7A5634", "D8CCB0", "96928C", "3D302A", "2B1D14"],
	"sea_nava": ["keren", "9C6843", "8A96A0", "6D4420", "8C8A86", "5A3D27", "D0C8B8"],
	"sea_meret": ["naama", "93603F", "E2DAC6", "CFC3A6", "1E1612", "3F8F8A", "1E1612"],
	"egypt_ipi": ["hapu", "9A6440", "E2DBC8", "6E5138", "D8C8A2", "C8BCA2", "DCD5C6"],
	"egypt_meryt": ["naama", "6E4630", "E4DECC", "CFC3A6", "1E1612", "C8B890", "1E1612"],
	"egypt_senbi": ["hapu", "7E5034", "DBD1B8", "6E5138", "D8C8A2", "C2B48E", "1E1612"],
	"nefer": ["adina", "7E5034", "DBD1B8", "9A7E54", "241A14", "3F7F8A", "1E1612"],
	"teti": ["talia", "6E4630", "D6CBB2", "8B5A2B", "E2DBC8", "8B5A2B", "120C0A"],
	"mirit": ["adina", "B4835C", "9E7A5A", "6A5038", "8A96A0", "5A3D27", "2E1D12"],
	"noam": ["ari", "BE8659", "BCA271", "6E5138", "D8C8A2", "795437", "3A2618"],
	"crowd_0": ["lavi", "A5714F", "C0B088", "6E5138", "8E7A5A", "795437", "2B1D14"],
	"crowd_1": ["talia", "B4835C", "9E7A5A", "7A4632", "CFC3A6", "5A3D27", "2E1D12"],
	"crowd_2": ["ari", "9C6843", "D8CCB0", "6E5138", "D8C8A2", "A08A5E", "2B1D14"],
	"crowd_3": ["rafi", "906040", "6E6A60", "6E5138", "D0BF98", "3D302A", "D0C8B8"],
}
## Personagem do jogo -> modelo. Quem não está aqui não tem corpo 3D próprio.
const MODELS := {"adina": "adina", "ezer": "ezer", "yaron": "yaron", "ari": "ari", "malik": "malik", "ozi": "ozi", "rafi": "rafi", "talia": "talia", "oren": "oren", "naama": "naama", "lavi": "lavi", "keren": "keren", "hp_donkey": "donkey", "sheep": "sheep", "ram": "sheep", "goat": "goat", "donkey": "donkey", "bn_sheep": "sheep", "sin_goat": "goat", "egypt_donkey": "donkey", "gr_donkey": "donkey",
	"bn_dog": "dog", "egypt_cattle": "cattle", "egypt_cat": "cat", "egypt_goose": "goose", "hapu": "hapu"}
## O mesmo morador em outro momento da história.
const SAME := {"sin_shira": "sea_shira", "sin_beni": "sea_beni", "sin_beni_dawn": "sea_beni", "sin_tzvi": "sea_tzvi", "sin_nava": "sea_nava"}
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
var _staff: MeshInstance3D
## Posição pedida pela cena dirigida ("stand" = nenhuma).
var _pose := "stand"
var _variant := 0.0


static func model_for(character: String) -> String:
	var who := String(SAME.get(character, character))
	return String(CAST[who][0]) if CAST.has(who) else String(MODELS.get(who, ""))


## Cores do corpo de um personagem: as do modelo, com a roupa própria de quem tem.
static func colors_for(character: String, model_id: String) -> Array:
	var c: Array = (LOOKS.get(model_id, LOOKS.traveler) as Array).duplicate()
	var who := String(SAME.get(character, character))
	if CAST.has(who):
		for i in 6:
			c[i] = CAST[who][i + 1]
	return c


func setup(id: String, node: Node2D, region: RegionScene3D, character := "") -> void:
	model = id
	source = node
	scene = region
	animal = id in BEASTS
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
			_stride = {"walk": leg * 1.25, "run": leg * 2.0} if animal else {"walk": (leg - 0.08) * 1.50, "run": (leg - 0.08) * 3.0}
	_colors.assign(colors_for(character, id).map(func(h: String) -> Color: return Color(h)))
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


## Corpo um pouco menor ou maior que o do modelo (jovens nas cenas).
func resize(k: float) -> void:
	(get_child(0) as Node3D).scale *= k
	_stride.walk *= k
	_stride.run *= k


## Vulto das cenas dirigidas: a mesma cor escura no corpo inteiro, sem traço de rosto.
func darken() -> void:
	var c := Color("3A2E26")
	for i in _colors.size():
		_colors[i] = c
	# só o pano varia um pouco, para a forma da roupa aparecer
	_colors[1] = c.lightened(0.05 * _variant)
	_colors[2] = c.darkened(0.16)
	_push_colors()


## Mesh nulo tira o cajado (peça desequipada na feira).
func give_staff(m: Mesh) -> void:
	if m == null and _staff != null:
		_staff.queue_free()
		_staff = null
	if m == null or _staff != null or animal:
		return
	_staff = MeshInstance3D.new()
	_staff.name = "Staff"
	_staff.mesh = m
	_staff.top_level = true
	add_child(_staff)
	_hold_staff()


## O cajado fica em pé e acompanha a mão direita, com a ponta no chão.
func _hold_staff() -> void:
	# as mãos ocupadas num gesto não seguram a vara; em primeira pessoa ela sumiria do corpo
	_staff.visible = _action_left <= 0.0 and mesh.visible and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var h := hand("r")
	var out := Vector3(-cos(rotation.y), 0, sin(rotation.y)) * 0.05
	var ahead := Vector3(sin(rotation.y), 0, cos(rotation.y))
	var foot := Vector3(h.x, position.y, h.z) + out + ahead * 0.05
	var up := (Vector3(h.x, maxf(h.y, position.y + 0.3), h.z) + out - foot).normalized()
	_staff.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), foot)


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
	if source is SceneActor or source is Stage3D.Member:
		return source.get("facing")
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
	if source is SceneActor or source is Stage3D.Member:
		_pose = String(source.get("pose"))
	var moving := speed > 0.25
	if moving:
		_action_left = 0.0
	if _action_left <= 0.0:
		if moving:
			_play("run" if speed > (RUN_AT if _state != "run" else RUN_AT * 0.85) * (0.55 if animal else 1.0) else "walk", 0.18)
		elif _pose != "stand" and not animal:
			_play(_pose, 0.45)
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
	if _staff:
		_hold_staff()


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
