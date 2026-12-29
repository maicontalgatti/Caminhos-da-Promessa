class_name Effects3D
extends Node3D
## Tempo e pequena vida em 3D: chuva, areia, folhas, fumaça, fogo, vaga-lumes,
## aves, borboletas, pegadas e a sombra de contato dos personagens. Cada tipo é
## um MultiMesh só (uma chamada de desenho). O que existe e onde vem do 2D
## (AmbientLife, Weather); aqui só se desenha.

const PX := 16.0
const PRINTS := 40
const RAIN := 800

var scene: RegionScene3D
var life: AmbientLife
var density := 1.0
var flying := 0
## Fogueiras acesas: {at: Vector3}
var fires: Array[Dictionary] = []
## Poeira baixa que uma cena dirigida pede (Stage3D.dust).
var scene_dust: Array[Dictionary] = []
var _rain: MultiMeshInstance3D
var _dust: MultiMeshInstance3D
var _leaves: MultiMeshInstance3D
var _smoke: MultiMesh
var _flame: MultiMesh
var _soil: MultiMesh
var _glow: MultiMesh
var _birds: MultiMesh
var _flies: MultiMesh
var _prints: MultiMesh
var _blobs: MultiMesh
var _blob_mat := ShaderMaterial.new()
var _print_i := 0
var _print_t := PackedFloat32Array()
var _print_xf: Array[Transform3D] = []
var _levels := {"rain": 0.0, "dust": 0.0, "wind": 0.0}
var _time := 0.0
var _left := false
var _ovens: Array[Vector3] = []


func setup(region: RegionScene3D, ambient: AmbientLife) -> void:
	scene = region
	life = ambient
	name = "Effects"
	_rain = _volume("Rain", RAIN, Vector3(-1.4, -9.0, 0.4), Vector3(18, 11, 18), Vector2(0.014, 0.60), Color(0.86, 0.90, 0.96, 0.46))
	_dust = _volume("Dust", 260, Vector3(7.5, -0.15, 3.2), Vector3(22, 6, 22), Vector2(0.010, 0.55), Color(0.86, 0.72, 0.48, 0.22))
	_leaves = _volume("Leaves", 36, Vector3(3.6, -0.55, 1.9), Vector3(20, 6, 20), Vector2(0.05, 0.085), Color.WHITE, true)
	_smoke = _cards("Smoke", 0, 48)
	_soil = _cards("Soil", 4, 64)
	_flame = _cards("Flame", 1, 12)
	_glow = _cards("Fireflies", 2, 24)
	_prints = _cards("Prints", 3, PRINTS)
	_print_t.resize(PRINTS)
	_print_t.fill(-1000.0)
	_print_xf.resize(PRINTS)
	_birds = _flyers("Birds", _bird_mesh(), 40)
	_flies = _flyers("Butterflies", _butterfly_mesh(), 24)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_blob_mat.shader = Materials3D.shader("blob")
	plane.material = _blob_mat
	_blobs = _multi("Blobs", plane, 40, false)


func _multi(label: String, mesh: Mesh, count: int, custom := true) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.name = label
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-60, -30, -60), Vector3(180, 90, 180))
	add_child(n)
	return mm


func _volume(label: String, count: int, vel: Vector3, volume: Vector3, size: Vector2, color: Color, leaf := false) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = Materials3D.shader("precip")
	m.set_shader_parameter("velocity", vel)
	m.set_shader_parameter("volume", volume)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("leaf", 1.0 if leaf else 0.0)
	m.set_shader_parameter("level", 0.0)
	q.material = m
	var mm := _multi(label, q, count)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(label)
	for i in count:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), (i + 0.5) / count))
	mm.visible_instance_count = count
	var n := get_child(get_child_count() - 1) as MultiMeshInstance3D
	n.visible = false
	return n


func _cards(label: String, mode: int, count: int) -> MultiMesh:
	var mesh: PrimitiveMesh
	if mode == 3:
		mesh = PlaneMesh.new()
		(mesh as PlaneMesh).size = Vector2(0.13, 0.27)
	else:
		mesh = QuadMesh.new()
		if mode == 1:
			(mesh as QuadMesh).center_offset = Vector3(0, 0.5, 0)
	var m := ShaderMaterial.new()
	m.shader = Materials3D.shader("puff")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("noise", Materials3D.texture("macro.png"))
	if mode == 3:
		m.render_priority = -1
	mesh.material = m
	return _multi(label, mesh, count)


func _flyers(label: String, mesh: ArrayMesh, count: int) -> MultiMesh:
	var m := ShaderMaterial.new()
	m.shader = Materials3D.shader("flyer")
	mesh.surface_set_material(0, m)
	return _multi(label, mesh, count)


static func _build(tris: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		for i in 3:
			st.set_color(t[3])
			st.add_vertex(t[i])
	st.generate_normals()
	return st.commit()


## Ave do tamanho de um pombo: corpo em fuso, cabeça, bico, cauda em leque e asas.
static func _bird_mesh() -> ArrayMesh:
	var tris := []
	var rings := [[-0.105, 0.004, 0.060], [-0.07, 0.030, 0.058], [-0.01, 0.044, 0.050], [0.05, 0.034, 0.062], [0.085, 0.021, 0.082], [0.115, 0.022, 0.094], [0.135, 0.008, 0.090], [0.158, 0.001, 0.086]]
	for i in rings.size() - 1:
		for k in 6:
			var p := []
			for q in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = q[1] * TAU / 6.0
				var r: Array = rings[q[0]]
				p.append(Vector3(cos(a) * r[1], r[2] + sin(a) * r[1] * 0.95, r[0]))
			var c := Color(0, 0.8 if i > 3 else (0.0 if k < 3 else -0.3), 0)
			tris.append([p[0], p[2], p[1], c])
			tris.append([p[0], p[3], p[2], c])
	for s in [-1.0, 1.0]:
		var w := Color(1, 0.6, 0)
		var b := Color(0, 0.5, 0)
		var a1 := Vector3(s * 0.03, 0.066, 0.045)
		var a2 := Vector3(s * 0.03, 0.062, -0.045)
		var t1 := Vector3(s * 0.12, 0.070, 0.035)
		var t2 := Vector3(s * 0.21, 0.066, -0.045)
		var t3 := Vector3(s * 0.11, 0.062, -0.060)
		tris.append([a1, t1, t3, w])
		tris.append([a1, t3, a2, b])
		tris.append([t1, t2, t3, w])
	tris.append([Vector3(-0.012, 0.060, -0.09), Vector3(0.012, 0.060, -0.09), Vector3(0.034, 0.055, -0.175), Color(0, 0.9, 0)])
	tris.append([Vector3(-0.012, 0.060, -0.09), Vector3(0.034, 0.055, -0.175), Vector3(-0.034, 0.055, -0.175), Color(0, 0.9, 0)])
	return _build(tris)


static func _butterfly_mesh() -> ArrayMesh:
	var tris := []
	for s in [-1.0, 1.0]:
		var c := Color(1, 0, 0)
		tris.append([Vector3(0, 0, 0.012), Vector3(s * 0.030, 0, 0.030), Vector3(s * 0.034, 0, 0.004), c])
		tris.append([Vector3(0, 0, 0.012), Vector3(s * 0.034, 0, 0.004), Vector3(0, 0, -0.004), c])
		tris.append([Vector3(0, 0, -0.002), Vector3(s * 0.024, 0, -0.006), Vector3(s * 0.016, 0, -0.026), c])
	tris.append([Vector3(-0.002, 0, 0.018), Vector3(0.002, 0, 0.018), Vector3(0, 0, -0.018), Color(0, 1, 0)])
	return _build(tris)


## `steady` = acesa também de dia (lareira de casa): clarão constante, sem depender da noite.
func add_fire(at: Vector3, steady := false) -> void:
	fires.append({"at": at, "steady": steady})


func remove_fire(at: Vector3) -> void:
	fires = fires.filter(func(f: Dictionary) -> bool: return not (f.at as Vector3).is_equal_approx(at))
	if fires.size() < 2:
		for i in range(fires.size(), 2):
			RenderingServer.global_shader_parameter_set("v3_fire%d" % i, Vector4.ZERO)


func add_oven(at: Vector3) -> void:
	_ovens.append(at)


func footprint(at: Vector3, yaw: float) -> void:
	_left = not _left
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * (0.09 if _left else -0.09)
	var p := at + side
	p.y = scene.height_at(p.x, p.z) + 0.012
	var nx := scene.height_at(p.x - 0.2, p.z) - scene.height_at(p.x + 0.2, p.z)
	var nz := scene.height_at(p.x, p.z - 0.2) - scene.height_at(p.x, p.z + 0.2)
	var up := Vector3(nx, 0.4, nz).normalized()
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var r := up.cross(f).normalized()
	_print_xf[_print_i] = Transform3D(Basis(r, up, r.cross(up)), p)
	_print_t[_print_i] = _time
	_print_i = (_print_i + 1) % PRINTS


func update(delta: float, weather: String, night: float, wind: float, actors: Array[Actor3D], shadows_on: bool) -> void:
	_time += delta
	for k: String in _levels:
		var on := weather == k or (k == "wind" and weather == "dust")
		_levels[k] = move_toward(_levels[k], 1.0 if on else 0.0, delta / 3.0)
	for pair in [[_rain, "rain"], [_dust, "dust"], [_leaves, "wind"]]:
		var n: MultiMeshInstance3D = pair[0]
		var lv: float = _levels[pair[1]]
		n.visible = lv > 0.01
		if n.visible:
			((n.multimesh.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("level", lv * lerpf(0.45, 1.0, density))
	_update_fires(night, wind, weather)
	_update_soil(wind)
	_update_life(weather)
	_update_prints()
	_update_blobs(actors, shadows_on)


func _update_fires(night: float, wind: float, weather: String) -> void:
	var smoke := 0
	var flames := 0
	var n_fire := 0
	var wet := weather == "rain"
	for f in fires:
		var at: Vector3 = f.at
		var dark := maxf(night, 0.8 if f.get("steady", false) else 0.0)
		var lit := clampf(0.35 + dark, 0.0, 1.0) * (0.55 if wet else 1.0)
		var glow := dark * (1.9 + 0.35 * sin(_time * 9.0) + 0.25 * sin(_time * 23.0 + 1.0)) if dark > 0.15 else 0.0
		if n_fire < 2:
			# os materiais somam o clarão das duas primeiras fogueiras: nenhuma luz dinâmica a mais
			RenderingServer.global_shader_parameter_set("v3_fire%d" % n_fire, Vector4(at.x, at.y + 0.75, at.z, glow))
			n_fire += 1
		for i in 3:
			if flames >= _flame.instance_count:
				break
			var a := i * 2.1 + 0.4
			_flame.set_instance_transform(flames, Transform3D(Basis(), at + Vector3(cos(a) * 0.09, 0.10, sin(a) * 0.09)))
			_flame.set_instance_custom_data(flames, Color(0, 0.92 * minf(lit * 1.6, 1.0), (0.34 + 0.22 * lit) * (1.0 - i * 0.16), i * 0.37))
			flames += 1
		smoke = _puffs(smoke, at + Vector3(0, 0.45, 0), 6, 0.20 if wet else 0.13, wind)
	for o in _ovens:
		if night < 0.6:
			smoke = _puffs(smoke, o + Vector3(0, 1.0, 0), 6, 0.12, wind)
	_smoke.visible_instance_count = smoke
	_flame.visible_instance_count = flames


## Pó que sobe do chão, abre e some.
func _update_soil(wind: float) -> void:
	var n := 0
	for d in scene_dust:
		for i: int in d.count:
			if n >= _soil.instance_count:
				break
			var k := fposmod(_time * 0.24 + float(i) * 0.618, 1.0)
			var a := float(i) * 2.399
			var r: float = d.radius * sqrt((i + 0.5) / float(d.count))
			var at := Vector3(d.at.x + cos(a) * r + k * (0.5 + wind * 2.0), 0.0, d.at.y + sin(a) * r * 0.6 + k * 0.3)
			at.y = scene.height_at(at.x, at.z) + 0.25 + k * 0.9
			_soil.set_instance_transform(n, Transform3D(Basis(), at))
			_soil.set_instance_custom_data(n, Color(k, 0.34 * sin(k * PI), 0.8 + k * 1.6, i * 0.23))
			n += 1
	_soil.visible_instance_count = n


func _puffs(from: int, at: Vector3, count: int, strength: float, wind: float) -> int:
	for i in count:
		if from >= _smoke.instance_count:
			return from
		var k := fposmod(_time * 0.17 + float(i) / count, 1.0)
		var drift := Vector3(0.86, 0, 0.5) * k * k * (0.5 + wind * 3.6)
		var wob := Vector3(sin(_time * 0.7 + i * 2.0), 0, cos(_time * 0.9 + i)) * 0.10 * k
		_smoke.set_instance_transform(from, Transform3D(Basis(), at + Vector3(0, k * 2.5, 0) + drift + wob))
		_smoke.set_instance_custom_data(from, Color(k, strength * sin(k * PI) * (1.0 - k * 0.4), 0.28 + k * 1.0, i * 0.23))
		from += 1
	return from


func _update_life(weather: String) -> void:
	var birds := 0
	var flies := 0
	var glow := 0
	flying = 0
	if life != null and is_instance_valid(life) and not (weather in ["rain", "dust"]):
		var phase := WorldClock.phase()
		if phase != "night":
			for b: Dictionary in life._birds:
				if birds >= _birds.instance_count:
					break
				if float(b.back) > 0.0:
					continue
				var x: float = b.pos.x / PX
				var z: float = b.pos.y / PX
				var up: float = b.alt / PX * 2.4
				var fly := up > 0.0
				var v: Vector2 = b.vel
				var yaw := atan2(v.x, v.y) if fly else float(b.phase) * 9.0 + floorf(_time * 0.23 + float(b.phase)) * 1.7
				var basis := Basis(Vector3.UP, yaw)
				if fly:
					basis = basis * Basis(Vector3.RIGHT, -0.32)
					flying += 1
				elif sin(_time * 3.0 + float(b.phase) * 3.0) > 0.72:
					basis = basis * Basis(Vector3.RIGHT, 0.62)
				var s := 1.05 + 0.25 * fposmod(float(b.phase) * 3.7, 1.0)
				_birds.set_instance_transform(birds, Transform3D(basis.scaled(Vector3.ONE * s), Vector3(x, scene.height_at(x, z) + up, z)))
				var tone := lerpf(0.75, 1.25, fposmod(float(b.phase) * 1.9, 1.0))
				_birds.set_instance_custom_data(birds, Color(0.20 * tone, 0.165 * tone, 0.135 * tone, 34.0 if fly else 0.0))
				birds += 1
		for g: Dictionary in life._bugs:
			var p: Vector2 = life._bug_pos(g)
			var x := p.x / PX
			var z := p.y / PX
			if phase == "night":
				var on := maxf(sin(_time * 1.3 + float(g.phase)), 0.0)
				if on > 0.1 and glow < _glow.instance_count:
					_glow.set_instance_transform(glow, Transform3D(Basis(), Vector3(x, scene.height_at(x, z) + 0.7 + 0.4 * sin(_time * 0.8 + float(g.phase)), z)))
					_glow.set_instance_custom_data(glow, Color(0, on * 0.9, 0.11, 0))
					glow += 1
			elif phase != "evening" and flies < _flies.instance_count:
				var ahead: Vector2 = life._bug_pos({"home": g.home, "phase": float(g.phase) + 0.06}) - p
				var c := (g.color as Color).srgb_to_linear()
				_flies.set_instance_transform(flies, Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.y)), Vector3(x, scene.height_at(x, z) + 0.55 + 0.3 * sin(_time * 1.9 + float(g.phase) * 2.0), z)))
				_flies.set_instance_custom_data(flies, Color(c.r, c.g, c.b, 21.0))
				flies += 1
	_birds.visible_instance_count = birds
	_flies.visible_instance_count = flies
	_glow.visible_instance_count = glow


func _update_prints() -> void:
	var n := 0
	for i in PRINTS:
		var age := _time - _print_t[i]
		if age > 14.0:
			continue
		_prints.set_instance_transform(n, _print_xf[i])
		_prints.set_instance_custom_data(n, Color(0, 1.0 - smoothstep(6.0, 14.0, age), 1, 0))
		n += 1
	_prints.visible_instance_count = n


## Sem sombra dinâmica a mancha é a sombra inteira; com ela, só o contato dos pés.
func _update_blobs(actors: Array[Actor3D], shadows_on: bool) -> void:
	_blob_mat.set_shader_parameter("strength", 0.30 if shadows_on else 0.50)
	var n := 0
	for a in actors:
		if n >= _blobs.instance_count or not a.visible:
			continue
		var s := Vector3(0.62, 1.0, 1.25) if a.animal else Vector3(0.72, 1.0, 0.72)
		if a.model == "donkey" or a.model == "cattle":
			s = Vector3(0.95, 1.0, 2.0)
		elif a.model == "camel":
			s = Vector3(1.25, 1.0, 2.5)
		elif a.model == "dog":
			s = Vector3(0.40, 1.0, 0.85)
		elif a.model == "cat" or a.model == "goose":
			s = Vector3(0.28, 1.0, 0.45)
		elif a.model == "ari":
			s *= 0.72
		s *= 1.0 if shadows_on else 1.25
		_blobs.set_instance_transform(n, Transform3D(Basis(Vector3.UP, a.rotation.y).scaled_local(s), a.position + Vector3(0, 0.02, 0)))
		n += 1
	_blobs.visible_instance_count = n
