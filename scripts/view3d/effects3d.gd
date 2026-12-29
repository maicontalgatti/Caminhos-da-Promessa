class_name Effects3D
extends Node3D
## Tempo e pequena vida em 3D: chuva, areia, folhas, fumaça, fogo, vaga-lumes,
## aves, borboletas, pegadas e a sombra de contato dos personagens. Cada tipo é
## um MultiMesh só (uma chamada de desenho). O que existe e onde vem do 2D
## (AmbientLife, Weather); aqui só se desenha.

const PX := 16.0
const PRINTS := 40
const RAIN := 800
## Fagulhas por fogueira, poeira de passo ao mesmo tempo, gotas batendo no chão e bancos de bruma.
const SPARKS := 12
const KICKS := 40
const DROPS := 150
const BANKS := 16
const KICK_LIFE := 1.4
const DROP_LIFE := 0.42
## Feixes de luz: árvores que os têm ao mesmo tempo e quantos em cada uma.
const SHAFT_TREES := 14
const SHAFTS := 3
## Codornizes por bando.
const COVEY := 16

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
var _spark: MultiMesh
var _kick: MultiMesh
var _ring: MultiMesh
var _splash: MultiMesh
var _steam: MultiMesh
var _bank: MultiMesh
var _kick_i := 0
var _kicks: Array[Dictionary] = []
var _drops: Array[Dictionary] = []
var _banks: Array[Dictionary] = []
var _mist := 0.0
## Chão molhado (0..1): o passo não levanta pó.
var _wet := 0.0
var _halo: MultiMesh
var _column: MultiMesh
var _streak: MultiMesh
var _quails: MultiMesh
var _glowing := false
## Feixes ligados (só do nível Médio para cima).
var shafts := true
var windows: Array[Vector3] = []
var _shaft: MultiMesh
var _shaft_mat: ShaderMaterial
var _shaft_left := 0.0
var _shaft_at: Array = []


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
	_spark = _cards("Sparks", 5, SPARKS * 4)
	_kick = _cards("Kicks", 4, KICKS)
	_ring = _cards("Rings", 6, DROPS)
	_splash = _cards("Splashes", 7, DROPS)
	_steam = _cards("Steam", 8, 32)
	_bank = _cards("ValleyMist", 9, BANKS)
	var ray := QuadMesh.new()
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = Materials3D.shader("shaft")
	_shaft_mat.set_shader_parameter("noise", Materials3D.texture("macro.png"))
	_shaft_mat.set_shader_parameter("indoor", 1.0 if region.interior else 0.0)
	ray.material = _shaft_mat
	_shaft = _multi("Shafts", ray, SHAFT_TREES * SHAFTS)
	_halo = _cards("Halos", 10, 72)
	_column = _cards("Pillar", 11, 64)
	_streak = _cards("Streaks", 12, 6)
	_quails = _flyers("Quails", _bird_mesh(), COVEY * 6)
	_find_banks()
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
	elif mode == 6:
		mesh = PlaneMesh.new()
		(mesh as PlaneMesh).size = Vector2(0.34, 0.34)
	elif mode == 12:
		mesh = QuadMesh.new()
		(mesh as QuadMesh).size = Vector2(1.0, 0.05)
	elif mode == 9:
		mesh = QuadMesh.new()
		(mesh as QuadMesh).size = Vector2(1.0, 0.11)
	else:
		mesh = QuadMesh.new()
		if mode == 1 or mode == 7:
			(mesh as QuadMesh).center_offset = Vector3(0, 0.5, 0)
	var m := ShaderMaterial.new()
	m.shader = Materials3D.shader("puff")
	m.set_shader_parameter("mode", mode)
	# clarão e coluna de cena vêm depois da água, que também é transparente
	m.render_priority = 2 if mode >= 10 else 0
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
## `pot` = panela sobre o fogo, que solta vapor.
func add_fire(at: Vector3, steady := false, pot := false) -> void:
	fires.append({"at": at, "steady": steady, "pot": pot})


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


## Pé batendo em terra solta. `force` 0..1 conforme o passo e o peso.
func kick(at: Vector3, force: float) -> void:
	if _wet > 0.25 or force <= 0.05:
		return
	if _kicks.size() < KICKS:
		_kicks.append({})
	_kick_i = (_kick_i + 1) % KICKS if _kicks.size() == KICKS else _kicks.size() - 1
	_kicks[_kick_i] = {"at": Vector3(at.x, scene.height_at(at.x, at.z) + 0.05, at.z), "t": _time, "f": clampf(force, 0.0, 1.0)}


## Partes baixas do terreno, afastadas entre si: é onde a bruma da manhã se deita.
func _find_banks() -> void:
	if scene.interior:
		return
	var spots: Array[Vector3] = []
	var x := scene.rect.position.x + 4.0
	while x < scene.rect.end.x - 3.0:
		var z := scene.rect.position.y + 4.0
		while z < scene.rect.end.y - 3.0:
			spots.append(Vector3(x, maxf(scene.height_at(x, z), scene.water_level), z))
			z += 3.0
		x += 3.0
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	for p in spots.slice(0, maxi(spots.size() / 3, 1)):
		if _banks.size() >= BANKS:
			break
		if _banks.all(func(o: Dictionary) -> bool: return Vector2(o.at.x - p.x, o.at.z - p.z).length() > 10.0):
			_banks.append({"at": p, "seed": fposmod(p.x * 0.37 + p.z * 0.71, 1.0)})


func update(delta: float, weather: String, night: float, wind: float, actors: Array[Actor3D], shadows_on: bool, progress := 0.35, wet := 0.0, eye := Vector3.INF) -> void:
	_time += delta
	_wet = wet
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
	_update_kicks(wind)
	_update_drops(eye)
	_update_mist(delta, progress, weather, wind)
	_update_life(weather)
	_update_prints()
	_update_blobs(actors, shadows_on)


func _update_fires(night: float, wind: float, weather: String) -> void:
	var smoke := 0
	var flames := 0
	var n_fire := 0
	var sparks := 0
	var steam := 0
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
		var bits := int(round(SPARKS * lerpf(0.35, 1.0, dark) * density * (0.3 if wet else 1.0)))
		for i in bits:
			if sparks >= _spark.instance_count:
				break
			# cada fagulha tem seu ritmo e muda de caminho a cada subida
			var life_k := _time * (0.42 + 0.13 * fposmod(i * 0.37, 1.0)) + i * 0.618
			var k := fposmod(life_k, 1.0)
			var turn := floorf(life_k) * 2.4 + i * 1.7
			var out := 0.06 + 0.34 * k
			var p := at + Vector3(cos(turn) * out + sin(_time * 5.0 + i) * 0.05 * k + wind * k * 1.1, 0.30 + k * (1.2 + 0.7 * fposmod(turn, 1.0)), sin(turn) * out + wind * k * 0.5)
			_spark.set_instance_transform(sparks, Transform3D(Basis(), p))
			_spark.set_instance_custom_data(sparks, Color(k, (1.0 - k * k) * lerpf(0.55, 1.0, dark) * (0.6 + 0.4 * sin(_time * 21.0 + i * 3.0)), 0.046 * (1.0 - 0.5 * k), 0))
			sparks += 1
		if f.get("pot", false):
			steam = _steams(steam, at + Vector3(0, 0.62, 0), 5, 0.16, wind)
		smoke = _puffs(smoke, at + Vector3(0, 0.45, 0), 6, 0.20 if wet else 0.13, wind)
	for o in _ovens:
		if night < 0.6:
			smoke = _puffs(smoke, o + Vector3(0, 1.0, 0), 6, 0.12, wind)
			steam = _steams(steam, o + Vector3(0, 0.45, 0.75), 3, 0.09, wind)
	_smoke.visible_instance_count = smoke
	_flame.visible_instance_count = flames
	_spark.visible_instance_count = sparks
	_steam.visible_instance_count = steam


## Vapor de panela e de boca de forno: branco, baixo e ligeiro.
func _steams(from: int, at: Vector3, count: int, strength: float, wind: float) -> int:
	for i in count:
		if from >= _steam.instance_count:
			return from
		var k := fposmod(_time * 0.42 + float(i) / count, 1.0)
		var sway := Vector3(sin(_time * 1.3 + i * 2.0), 0, cos(_time * 1.1 + i)) * 0.05 * k
		_steam.set_instance_transform(from, Transform3D(Basis(), at + sway + Vector3(k * k * (0.10 + wind * 0.9), k * 0.75, k * k * wind * 0.4)))
		_steam.set_instance_custom_data(from, Color(k, strength * sin(k * PI) * (1.0 - k * 0.5), 0.14 + k * 0.42, i * 0.31))
		from += 1
	return from


## Clarões, coluna e codornizes de uma cena dirigida. Um deles, o mais forte, ilumina o chão
## no lugar da segunda fogueira (v3_fire1, com a cor em v3_glow).
func update_stage(glows: Array[Dictionary], pillars: Array[Dictionary], coveys: Array[SceneActor]) -> void:
	var halos := 0
	var cards := 0
	var light := Vector4.ZERO
	var tone := Vector4(1.0, 0.42, 0.12, 49.0)
	var best := 0.0
	for g in glows:
		var many: bool = g.points.size() > 1
		for i: int in g.points.size():
			if halos >= _halo.instance_count:
				break
			var blink := 0.78 + 0.22 * sin(_time * (1.1 + 0.13 * (i % 7)) + i * 2.3) if many else 1.0
			var size: float = g.radius * (2.6 if many else 1.5)
			if size > 0.02:
				_halo.set_instance_transform(halos, Transform3D(Basis(), g.points[i] + Vector3(0, 0.0 if many else 0.8 + g.radius * 0.12, 0)))
				_halo.set_instance_custom_data(halos, Color(g.warm, g.strength * blink * (0.95 if many else 0.34), size, 0))
				halos += 1
		var power: float = g.strength * minf(g.radius, 8.0)
		if not many and power > best:
			best = power
			var c := Color(1.0, 0.95, 0.82).lerp(Color(1.0, 0.42, 0.12), g.warm)
			var reach := maxf(g.radius * 1.9, 3.0)
			tone = Vector4(c.r, c.g, c.b, reach * reach)
			light = Vector4(g.at.x, g.at.y + 1.0 + g.radius * 0.25, g.at.z, g.strength * lerpf(2.2, 4.2, clampf(g.radius / 7.5, 0.0, 1.0)))
	for p in pillars:
		var steps := 26
		for layer in 2:
			if (layer == 0 and not p.cloud) or (layer == 1 and p.fire <= 0.0):
				continue
			for i in steps:
				if cards >= _column.instance_count:
					break
				# sobe devagar e volta ao pé, então a coluna está sempre em movimento
				var k := fposmod((i + 0.5) / steps + _time * 0.022, 1.0)
				var sway: Vector3 = Vector3(sin(i * 2.4 + _time * 0.11), 0, cos(i * 2.4 + _time * 0.09)) * p.width * (0.34 if layer == 0 else 0.20)
				var size: float = p.width * (1.75 + 0.75 * sin(i * 1.7)) * lerpf(0.85, 1.25, k) * (1.0 if layer == 0 else 0.72)
				var ends := smoothstep(0.0, 0.05, k) * (1.0 - smoothstep(0.82, 1.0, k))
				_column.set_instance_transform(cards, Transform3D(Basis(), p.at + sway + Vector3(0, k * p.height + size * 0.2, 0)))
				_column.set_instance_custom_data(cards, Color(p.fire * (0.35 if layer == 0 else 1.0), p.strength * ends * (0.55 if layer == 0 else 0.30), size, i * 0.29))
				cards += 1
		var power: float = p.strength * p.fire * 9.0
		if power > best:
			best = power
			tone = Vector4(1.0, 0.46, 0.15, 324.0)
			light = Vector4(p.at.x, p.at.y + 2.6, p.at.z, p.strength * p.fire * (4.6 + 0.4 * sin(_time * 7.0)))
	var streaks := 0
	if Graphics3D.lens:
		for g in glows:
			# luz pequena ou de muitos pontos não risca a lente
			if g.points.size() == 1 and g.radius > 2.5 and streaks < _streak.instance_count:
				_streak.set_instance_transform(streaks, Transform3D(Basis(), g.at + Vector3(0, 1.2, 0)))
				_streak.set_instance_custom_data(streaks, Color(g.warm, g.strength * 0.55, minf(g.radius * 3.0, 22.0), 0))
				streaks += 1
		for p in pillars:
			if p.fire > 0.0 and streaks < _streak.instance_count:
				_streak.set_instance_transform(streaks, Transform3D(Basis(), p.at + Vector3(0, p.height * 0.45, 0)))
				_streak.set_instance_custom_data(streaks, Color(1.0, p.strength * lerpf(0.5, 1.0, p.fire) * 0.60, 24.0, 0))
				streaks += 1
	_streak.visible_instance_count = streaks
	_halo.visible_instance_count = halos
	_column.visible_instance_count = cards
	if best > 0.0:
		_glowing = true
		RenderingServer.global_shader_parameter_set("v3_glow", tone)
		RenderingServer.global_shader_parameter_set("v3_fire1", light)
	elif _glowing:
		_glowing = false
		RenderingServer.global_shader_parameter_set("v3_glow", tone)
		if fires.size() < 2:
			RenderingServer.global_shader_parameter_set("v3_fire1", Vector4.ZERO)
	var n := 0
	for a in coveys:
		var fly := a._velocity.length() > 2.0
		var yaw := atan2(a.facing.x, a.facing.y)
		for i in COVEY:
			if n >= _quails.instance_count:
				break
			var off := Vector2(fposmod(i * 1.71 + 0.4, 5.2) - 2.6, fposmod(i * 1.13, 3.6) - 1.8)
			var x := a.position.x / PX + off.x
			var z := a.position.y / PX + off.y
			var up := 1.3 + 0.35 * (i % 4) + 0.12 * sin(_time * 5.0 + i) if fly else 0.0
			var turn := yaw + (0.0 if fly else i * 2.4 + floorf(_time * 0.3 + i * 0.37) * 1.3)
			var basis := Basis(Vector3.UP, turn)
			if not fly and sin(_time * 3.0 + i * 2.1) > 0.6:
				basis = basis * Basis(Vector3.RIGHT, 0.6)
			_quails.set_instance_transform(n, Transform3D(basis.scaled(Vector3(1.25, 1.15, 1.0) * 1.1), Vector3(x, scene.height_at(x, z) + up, z)))
			var tint := 0.8 + 0.3 * fposmod(i * 0.37, 1.0)
			_quails.set_instance_custom_data(n, Color(0.20 * tint, 0.13 * tint, 0.075 * tint, 46.0 if fly else 0.0))
			n += 1
	_quails.visible_instance_count = n


## Feixes de sol entre as copas (`amount` vem de SkyLight3D.shaft_amount) e pela janela.
func update_shafts(delta: float, amount: float, sun: Vector3, eye: Vector3, progress: float) -> void:
	var n := 0
	if shafts and scene.interior:
		var day := 1.0 - smoothstep(0.68, 0.78, progress)
		for w in windows:
			for i in 2:
				if day <= 0.01 or n >= _shaft.instance_count:
					break
				# do vão da janela para o chão do cômodo
				var up := Vector3(-0.16 + 0.10 * i, 0.80, -0.62).normalized()
				var reach := (w.y + 0.1) / up.y
				_shaft.set_instance_transform(n, Transform3D(Basis(Vector3.RIGHT, up, Vector3.BACK), w - up * reach))
				_shaft.set_instance_custom_data(n, Color(0.95 - 0.25 * i, reach, 0.42 * day, 0.31 + i * 0.27))
				n += 1
	elif shafts and amount > 0.01:
		_shaft_left -= delta
		if _shaft_left <= 0.0:
			_shaft_left = 0.6
			_shaft_at = scene.trees_near(eye, 30.0, SHAFT_TREES)
		for t: Array in _shaft_at:
			for i in SHAFTS:
				var a: float = float(t[2]) * 1.9 + i * 2.1
				# passa pela copa e desce do lado da sombra
				var top: Vector3 = t[0] + Vector3(cos(a) * 1.3, 2.9, sin(a) * 1.3) * float(t[1])
				var reach := minf(7.0, 2.7 * float(t[1]) / maxf(sun.y, 0.2))
				_shaft.set_instance_transform(n, Transform3D(Basis(Vector3.RIGHT, sun, Vector3.BACK), top - sun * reach))
				_shaft.set_instance_custom_data(n, Color(1.1 + 0.9 * fposmod(a, 1.0), reach + 0.8, 0.40 * amount, fposmod(a * 0.37, 1.0)))
				n += 1
	_shaft.visible_instance_count = n


func _update_kicks(wind: float) -> void:
	var n := 0
	for d in _kicks:
		var k: float = (_time - float(d.t)) / KICK_LIFE
		if k >= 1.0:
			continue
		var grow := 1.0 - (1.0 - k) * (1.0 - k)
		var size := (0.26 + grow * 0.95) * (0.6 + 0.5 * float(d.f))
		# a carta fica quase toda acima do chão, senão ele a corta em linha reta
		_kick.set_instance_transform(n, Transform3D(Basis(), d.at + Vector3(k * wind * 0.9, size * 0.36, k * wind * 0.4)))
		_kick.set_instance_custom_data(n, Color(k, 0.80 * float(d.f) * (1.0 - k) * (1.0 - k), size, fposmod(float(d.t), 1.0)))
		n += 1
	_kick.visible_instance_count = n


## Gotas batendo perto da câmera: anel deitado (na água, maior e mais claro) e coroa.
func _update_drops(eye: Vector3) -> void:
	var level: float = _levels.rain
	var rings := 0
	var crowns := 0
	if level > 0.01 and eye.is_finite() and not scene.interior:
		var want := int(DROPS * level * lerpf(0.45, 1.0, density))
		while _drops.size() < want:
			_drops.append({"t": -randf() * DROP_LIFE, "at": Vector3.INF, "sea": false})
		for i in want:
			var d := _drops[i]
			var k: float = (_time - float(d.t)) / DROP_LIFE
			if k >= 1.0 or not (d.at as Vector3).is_finite():
				k = fposmod(k, 1.0)
				d.t = _time - k * DROP_LIFE
				# mais juntas perto, onde dá para ver
				var r := 0.6 + 9.0 * randf()
				var a := randf() * TAU
				var x := eye.x + cos(a) * r
				var z := eye.z + sin(a) * r
				var y := scene.height_at(x, z)
				d.sea = y < scene.water_level
				d.at = Vector3(x, maxf(y, scene.water_level) + 0.02, z)
			_ring.set_instance_transform(rings, Transform3D(Basis.from_scale(Vector3.ONE * (1.9 if d.sea else 1.0)), d.at))
			_ring.set_instance_custom_data(rings, Color(k, (0.70 if d.sea else 0.45) * (1.0 - k), 1, 0))
			rings += 1
			_splash.set_instance_transform(crowns, Transform3D(Basis(), d.at))
			_splash.set_instance_custom_data(crowns, Color(k, 0.50 * (1.0 - k * 0.6), 0.15, 0))
			crowns += 1
	_ring.visible_instance_count = rings
	_splash.visible_instance_count = crowns


## Bruma baixa: só no começo da manhã, sem chuva, areia nem vento forte.
func _update_mist(delta: float, progress: float, weather: String, wind: float) -> void:
	var want := (1.0 - smoothstep(0.09, 0.19, progress)) * (0.0 if weather in ["rain", "dust", "wind"] else 1.0)
	_mist = want if _time <= delta * 1.5 else move_toward(_mist, want, delta / 4.0)
	var n := 0
	if _mist > 0.01:
		for i in int(ceil(_banks.size() * lerpf(0.5, 1.0, density))):
			var b := _banks[i]
			var s: float = 24.0 + 10.0 * b.seed
			var drift := Vector3(sin(_time * 0.05 + b.seed * 9.0) * 1.8 + wind, 0, cos(_time * 0.04 + b.seed * 5.0) * 0.8)
			_bank.set_instance_transform(n, Transform3D(Basis(), b.at + drift + Vector3(0, s * 0.040, 0)))
			_bank.set_instance_custom_data(n, Color(0, 0.42 * _mist, s, b.seed))
			n += 1
	_bank.visible_instance_count = n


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
