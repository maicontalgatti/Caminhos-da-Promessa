class_name Trough3D
extends MeshInstance3D
## Bebedouro do curral: o nível da água acompanha as viagens da missão dos poços e,
## a cada cântaro, o viajante despeja e a água sobe à vista de quem joga.

## Flags gravadas pela conversa do bebedouro, uma por cântaro.
const FLAGS := ["wells_trough_1", "wells_trough_2", "wells_trough_full"]
const LEVELS := [0.0, 0.36, 0.70, 1.0]
const FLOOR := 0.168
const FULL := 0.345
## Meia largura e meia profundidade da cuba, no fundo e na borda.
const LOW := Vector2(0.66, 0.205)
const HIGH := Vector2(0.71, 0.235)
const LENGTH := 3.0
const JAR_SIZE := 0.86
const JAR_HALF := 0.29

var level := 0.0
var _goal := 0.0
var _from := 0.0
var _time := -1.0
var _who: Actor3D
var _water := MeshInstance3D.new()
var _stream := MeshInstance3D.new()
var _jar := MeshInstance3D.new()
var _stir := 0.0
var _drop := Vector2.ZERO


static func wanted() -> float:
	if QuestManager.status("canaan_wells") == "completed":
		return 1.0
	for i in range(FLAGS.size() - 1, -1, -1):
		if GameState.get_flag(FLAGS[i]) == true:
			return LEVELS[i + 1]
	return 0.0


func setup(stone: Mesh, jar: Mesh) -> void:
	mesh = stone
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	_water.mesh = plane
	_water.material_override = _material(0)
	add_child(_water)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.020
	tube.bottom_radius = 0.020
	tube.height = 1.0
	tube.radial_segments = 6
	tube.rings = 10
	tube.cap_top = false
	tube.cap_bottom = false
	_stream.mesh = tube
	_stream.material_override = _material(1)
	_stream.extra_cull_margin = 2.0
	_stream.top_level = true
	add_child(_stream)
	_jar.mesh = jar
	_jar.top_level = true
	add_child(_jar)
	for m in [_water, _stream]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.visible = false
	_jar.visible = false
	level = wanted()
	_goal = level
	_show()


func _material(mode: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Materials3D.shader("water")
	m.set_shader_parameter("mode", mode)
	return m


## Leva a água ao nível que a missão registra: despejando, se `who` está aqui, ou direto.
func refresh(who: Actor3D) -> void:
	var w := wanted()
	if is_equal_approx(w, _goal):
		return
	_goal = w
	if w > level and who != null and who.position.distance_to(global_position) < 3.0:
		_who = who
		_from = level
		_time = 0.0
		var p := to_local(who.position)
		_drop = Vector2(clampf(p.x, -0.48, 0.48), clampf(p.z, -0.05, 0.05))
		if who.source is Player:
			var to := _target() - who.position
			(who.source as Player).face(Vector2(to.x, to.z))
		who.action.call_deferred("pour")
	else:
		_time = -1.0
		level = w
		_finish()


func pouring() -> bool:
	return _time >= 0.0


func _process(delta: float) -> void:
	if _time >= 0.0:
		_time += delta
		var flow := smoothstep(0.95, 1.10, _time) * (1.0 - smoothstep(2.15, 2.35, _time))
		level = lerpf(_from, _goal, smoothstep(1.02, 2.35, _time))
		_stir = maxf(_stir, flow)
		_place_jar(_time)
		_place_stream()
		if _time >= LENGTH or not is_instance_valid(_who):
			_time = -1.0
			level = _goal
			_finish()
	if _stir > 0.0:
		_stir = maxf(_stir - delta * 0.45, 0.0)
	_show()


func _finish() -> void:
	_who = null
	_jar.visible = false
	_stream.visible = false
	_show()


func _show() -> void:
	_water.visible = level > 0.01
	var s := LOW.lerp(HIGH, level)
	_water.position.y = lerpf(FLOOR, FULL, level)
	_water.scale = Vector3(s.x, 1.0, s.y)
	var m := _water.material_override as ShaderMaterial
	m.set_shader_parameter("level", level)
	m.set_shader_parameter("stir", _stir)
	# a malha é um quadrado de 2 m esticado: o shader mede em metros
	m.set_shader_parameter("drop", _drop)
	m.set_shader_parameter("stretch", s)


## Ponto da cuba onde a água cai, no mundo.
func _target() -> Vector3:
	return to_global(Vector3(_drop.x, lerpf(FLOOR, FULL, level), _drop.y))


func _tilt(t: float) -> float:
	return deg_to_rad(104.0) * smoothstep(0.55, 1.05, t) * (1.0 - smoothstep(2.25, 2.60, t))


## O cântaro sobe entre as mãos, vira sobre a borda e volta.
func _place_jar(t: float) -> void:
	var to := _target()
	var dir := to - _who.position
	dir.y = 0.0
	dir = dir.normalized()
	var side := Vector3.UP.cross(dir).normalized()
	# entre as palmas, com a barriga do jarro à frente dos punhos
	var at := _who.hands() + dir * 0.09
	var b := Basis(side, _tilt(t)).scaled(Vector3.ONE * JAR_SIZE)
	_jar.global_transform = Transform3D(b, at - b * Vector3(0, JAR_HALF, 0))
	_jar.visible = t > 0.22 and t < 2.80


func _place_stream() -> void:
	var m := _stream.material_override as ShaderMaterial
	var lip := _jar.global_transform * Vector3(0, JAR_HALF * 1.96, 0)
	m.set_shader_parameter("from", lip)
	m.set_shader_parameter("to", _target())
	m.set_shader_parameter("head", smoothstep(0.92, 1.10, _time))
	m.set_shader_parameter("tail", smoothstep(2.12, 2.32, _time))
	_stream.visible = _time > 0.92 and _time < 2.32
	_stream.global_position = _target()
