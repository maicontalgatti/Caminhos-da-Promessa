class_name RegionScene3D
extends Node3D
## Cenário 3D fixo de uma região, montado a partir de assets/3d/<pasta>/: malhas
## por célula, terreno, alturas e vegetação por MultiMesh com três níveis de
## detalhe escolhidos por distância. Não tem regra de jogo nem colisão: quem
## decide por onde se anda continua sendo o mapa 2D.

const NATURE := "res://assets/3d/nature/nature.glb"
const SPECIES := ["olive_a", "olive_b", "oak_a", "oak_b", "bush_a", "bush_b", "bush_c", "bush_d"]
const TREES := 4
## Lado (m) da foto de cada tipo no atlas de vegetação distante (bl_plants.py).
const PHOTO_TREE := 5.4
const PHOTO_BUSH := 1.6
## Instâncias detalhadas por espécie, no máximo.
const NEAR_MAX := [48, 110]
const GRASS_CELL := 8.0
## Células do atlas usadas pelas três cartas de cada tufo.
const GRASS_CARDS := {"grass": [0, 1, 7], "grass_dry": [2, 3, 2], "poppy": [4, 0, 4], "yellow": [5, 0, 5], "white": [6, 1, 6],
	"barley": [2, 3, 2], "stubble": [3, 2, 3], "crop": [0, 1, 0]}

var rect := Rect2(-10, -10, 80, 60)
var layout_hash := ""
## Cômodo de casa ou tenda: chão plano, sem terreno, vegetação nem sol.
var interior := false
var tent := false
var tree_count := 0
var grass_total := 0
## Ajustes de qualidade (Graphics3D).
var lod0_dist := 13.0
var lod1_dist := 30.0
var tree_dist := 190.0
var grass_density := 1.0
## Altura da água aberta da região (INF negativo = não há).
var water_level := -INF
var grass_dist := 26.0
var shadows_on := true

var _h := PackedFloat32Array()
var _hw := 0
var _hh := 0
var _step := 0.5
var _tree_pos := PackedVector3Array()
var _tree_xf: Array[Transform3D] = []
var _tree_sp := PackedInt32Array()
var _lods: Array = []
var _far: MultiMesh
var _hill: MultiMesh
var _hill_dist := PackedFloat32Array()
var _grass: Array[Dictionary] = []
var _last_eye := Vector3.INF
var _last_dir := Vector3.ZERO
var _sun := PackedByteArray()
var _sun_size := Vector2i.ZERO
var _sun_tex: Texture2D


static func exists_for(folder: String) -> bool:
	return ResourceLoader.exists("res://assets/3d/%s/%s.json" % [folder, folder]) and ResourceLoader.exists("res://assets/3d/%s/%s_static.glb" % [folder, folder])


func build(folder: String) -> bool:
	var base := "res://assets/3d/%s/" % folder
	var res := load(base + folder + ".json") as JSON
	if res == null or not (res.data is Dictionary):
		return false
	var data: Dictionary = res.data
	layout_hash = String(data.layout_hash)
	var r: Array = data.rect
	rect = Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
	interior = data.get("interior", false)
	tent = data.get("tent", false)
	if interior:
		_add_static(base + folder + "_static.glb", "Static", false)
		return true
	_read_heights(data.height)
	water_level = float(data.get("water", -INF))
	_add_static(base + "terrain.glb", "Terrain", false)
	_add_static(base + folder + "_static.glb", "Static", true)
	if ResourceLoader.exists(base + folder + "_town.glb"):
		# casario distante: só se vê, não tem colisão nem sombra própria em tempo real
		_add_static(base + folder + "_town.glb", "Town", false)
	var tm := Materials3D.terrain()
	var ctl := load(base + "control.png")
	var cr := Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y)
	tm.set_shader_parameter("control_tex", ctl)
	_sun_tex = load(base + "sun_mask.png")
	tm.set_shader_parameter("sun_mask", _sun_tex)
	tm.set_shader_parameter("control_rect", cr)
	tm.set_shader_parameter("ground_tex", load(base + "ground.png"))
	tm.set_shader_parameter("relief_tex", load(base + "relief.png"))
	var hills := Vector3(data.hills[0], data.hills[1], data.hills[2])
	for k in ["hills", "hills_n", "hills_sun"]:
		tm.set_shader_parameter("hills_tex" if k == "hills" else k, load(base + k + ".png"))
	tm.set_shader_parameter("hills_rect", hills)
	Materials3D.impostor().set_shader_parameter("hills_sun", load(base + "hills_sun.png"))
	Materials3D.impostor().set_shader_parameter("hills_rect", hills)
	var gm := Materials3D.grass()
	gm.set_shader_parameter("control_tex", ctl)
	gm.set_shader_parameter("ground_tex", load(base + "ground.png"))
	for m in [gm, Materials3D.surface(), Materials3D.wood(), Materials3D.scenery()]:
		m.set_shader_parameter("sun_mask", _sun_tex)
		m.set_shader_parameter("control_rect", cr)
	_build_plants(data.trees + data.bushes, data.shrubs)
	_build_grass(data.grass, float(data.get("unit", 800.0)))
	return true


# --- Terreno ------------------------------------------------------------------

func _read_heights(d: Dictionary) -> void:
	_hw = int(d.w)
	_hh = int(d.h)
	_step = float(d.step)
	var raw := Marshalls.base64_to_raw(String(d.data))
	_h.resize(_hw * _hh)
	var lo := float(d.min)
	var k := (float(d.max) - lo) / 65535.0
	for i in _h.size():
		_h[i] = lo + raw.decode_u16(i * 2) * k


## Altura do chão em metros (x leste, z sul).
func height_at(x: float, z: float) -> float:
	if _hw == 0:
		return 0.0
	var u := clampf((x - rect.position.x) / _step, 0.0, _hw - 1.001)
	var v := clampf((z - rect.position.y) / _step, 0.0, _hh - 1.001)
	var i := int(u)
	var j := int(v)
	var a := lerpf(_h[j * _hw + i], _h[j * _hw + i + 1], u - i)
	var b := lerpf(_h[(j + 1) * _hw + i], _h[(j + 1) * _hw + i + 1], u - i)
	return lerpf(a, b, v - j)


## Quanto de sol chega a um ponto, pela sombra assada (usado sem sombra dinâmica).
func sun_at(x: float, z: float, weight: Vector4) -> float:
	if interior:
		return 1.0
	if _sun.is_empty():
		var img := _sun_tex.get_image()
		if img == null:
			return 1.0
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_sun_size = Vector2i(400, 300)
		img.clear_mipmaps()
		img.resize(_sun_size.x, _sun_size.y, Image.INTERPOLATE_BILINEAR)
		_sun = img.get_data()
	var u := int((x - rect.position.x) / rect.size.x * _sun_size.x)
	var v := int((z - rect.position.y) / rect.size.y * _sun_size.y)
	if u < 0 or v < 0 or u >= _sun_size.x or v >= _sun_size.y:
		return 1.0
	var i := (v * _sun_size.x + u) * 4
	return (_sun[i] * weight.x + _sun[i + 1] * weight.y + _sun[i + 2] * weight.z + _sun[i + 3] * weight.w) / 255.0


func _add_static(path: String, label: String, shadows: bool) -> void:
	var root: Node3D = (load(path) as PackedScene).instantiate()
	root.name = label
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		Materials3D.apply(mi.mesh, shadows)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(root)


# --- Árvores ------------------------------------------------------------------

static func nature_meshes() -> Dictionary:
	var out := {}
	var root: Node = (load(NATURE) as PackedScene).instantiate()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (n as MeshInstance3D).mesh
		Materials3D.apply(mesh, false, true)
		out[String(n.name)] = mesh
	root.free()
	return out


func _multi(mesh: Mesh, label: String, custom := false, shadows := true) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	var n := MultiMeshInstance3D.new()
	n.name = label
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return mm


func _build_plants(list: Array, shrubs: Array) -> void:
	var meshes := nature_meshes()
	# quem está nas colinas nunca fica perto da câmera: é sempre foto, num lote fixo
	var reach := rect.grow(-2.0)
	var hill := []
	for t in list + shrubs:
		var sp := SPECIES.find(String(t[0]))
		var s := float(t[5])
		var xf := Transform3D(Basis(Vector3.UP, float(t[4])).scaled(Vector3.ONE * s), Vector3(t[1], t[2], t[3]))
		tree_count += 1 if sp < TREES else 0
		if not reach.has_point(Vector2(xf.origin.x, xf.origin.z)):
			hill.append([Vector2(xf.origin.x, xf.origin.z).distance_to(rect.get_center()), sp, xf])
			continue
		_tree_xf.append(xf)
		_tree_pos.append(xf.origin)
		_tree_sp.append(sp)
	for lod in 2:
		var row: Array[MultiMesh] = []
		for sp in SPECIES:
			var mm := _multi(meshes["%s_%d" % [sp, lod]], "%s_%s_%d" % ["Bush" if sp.begins_with("bush") else "Tree", sp, lod])
			mm.instance_count = NEAR_MAX[lod]
			mm.visible_instance_count = 0
			row.append(mm)
		_lods.append(row)
	var quad := QuadMesh.new()
	quad.size = Vector2(PHOTO_TREE, PHOTO_TREE)
	quad.center_offset = Vector3(0, PHOTO_TREE * 0.47, 0)
	quad.material = Materials3D.impostor()
	_far = _multi(quad, "Tree_far", true, false)
	_far.instance_count = _tree_pos.size()
	_far.visible_instance_count = 0
	_far.custom_aabb = AABB(Vector3(-170, -20, -180), Vector3(400, 130, 390))
	hill.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	_hill = _multi(quad, "Tree_hills", true, false)
	_hill.instance_count = hill.size()
	for i in hill.size():
		_hill_dist.append(hill[i][0])
		_photo(_hill, i, hill[i][2], hill[i][1], i)
	apply_distance()


## Árvores (não arbustos) mais perto de um ponto: [pé, tamanho, número].
func trees_near(at: Vector3, reach: float, most: int) -> Array:
	var got := []
	for i in _tree_pos.size():
		if _tree_sp[i] < TREES:
			var d := at.distance_squared_to(_tree_pos[i])
			if d < reach * reach:
				got.append([d, i])
	got.sort()
	return got.slice(0, most).map(func(g: Array) -> Array: return [_tree_pos[g[1]], _tree_xf[g[1]].basis.y.length(), g[1]])


## Põe a planta como foto: duas vistas por espécie, escolhidas pela posição.
func _photo(mm: MultiMesh, slot: int, xf: Transform3D, sp: int, seed_value: int) -> void:
	var bush := sp >= TREES
	mm.set_instance_transform(slot, xf.scaled_local(Vector3.ONE * (PHOTO_BUSH / PHOTO_TREE)) if bush else xf)
	mm.set_instance_custom_data(slot, Color(sp % TREES, fposmod(seed_value * 0.377, 1.0), (2 if bush else 0) + seed_value % 2, 0))


## Escolhe o nível de detalhe de cada árvore. Só refaz quando a câmera muda.
func update_view(cam: Camera3D, force := false) -> void:
	if interior:
		return
	var eye := cam.global_position
	var dir := -cam.global_transform.basis.z
	if not force and eye.distance_squared_to(_last_eye) < 0.36 and dir.dot(_last_dir) > 0.997:
		return
	_last_eye = eye
	_last_dir = dir
	var planes := cam.get_frustum()
	var n0 := PackedInt32Array()
	n0.resize(SPECIES.size())
	var n1 := n0.duplicate()
	var nf := 0
	var close := PackedVector2Array()
	var d0 := lod0_dist * lod0_dist
	var d1 := lod1_dist * lod1_dist
	var df := tree_dist * tree_dist
	var keep := 196.0 if shadows_on else 9.0
	for i in _tree_pos.size():
		var p := _tree_pos[i]
		var d := eye.distance_squared_to(p)
		if d > df:
			continue
		# copa fora do quadro não é desenhada; com sombra dinâmica, as próximas ficam
		if d > keep:
			var c := p + Vector3(0, 2.2, 0)
			var out := false
			for pl in planes:
				if pl.distance_to(c) > 4.5:
					out = true
					break
			if out:
				continue
		if d < d1:
			close.append(Vector2(d, i))
		else:
			_photo(_far, nf, _tree_xf[i], _tree_sp[i], i)
			nf += 1
	# da mais próxima para a mais distante: a copa da frente poupa as que ela tapa
	close.sort()
	for c in close:
		var i := int(c.y)
		var sp := _tree_sp[i]
		if c.x < d0 and n0[sp] < NEAR_MAX[0]:
			(_lods[0][sp] as MultiMesh).set_instance_transform(n0[sp], _tree_xf[i])
			n0[sp] += 1
		elif n1[sp] < NEAR_MAX[1]:
			(_lods[1][sp] as MultiMesh).set_instance_transform(n1[sp], _tree_xf[i])
			n1[sp] += 1
	for sp in SPECIES.size():
		(_lods[0][sp] as MultiMesh).visible_instance_count = n0[sp]
		(_lods[1][sp] as MultiMesh).visible_instance_count = n1[sp]
	_far.visible_instance_count = nf
	for g in _grass:
		(g.node as Node3D).visible = Vector2(eye.x, eye.z).distance_to(g.center) < grass_dist + GRASS_CELL * 0.7


# --- Capim --------------------------------------------------------------------

func _tuft_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	# três cartas em triângulo, cada uma tombada para fora
	for i in 3:
		var a := i * TAU / 3.0 + 0.2
		var r := Vector3(cos(a), 0, sin(a))
		var o := Vector3(-r.z, 0, r.x)
		var k := v.size()
		for q in [[-0.50, 0.0], [0.50, 0.0], [0.50, 0.47], [-0.50, 0.47]]:
			v.append(r * q[0] + o * (0.05 + 0.20 * signf(q[1])) + Vector3(0, q[1], 0))
			uv.append(Vector2(0.0 if q[0] < 0 else 1.0, 1.0 if q[1] <= 0.0 else 0.0))
			uv2.append(Vector2(i, 0))
		idx.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, Materials3D.grass())
	return m


func _build_grass(kinds: Dictionary, unit: float) -> void:
	var cells := {}
	for k in kinds:
		var raw := Marshalls.base64_to_raw(String(kinds[k]))
		var cards: Array = GRASS_CARDS[k]
		for i in raw.size() / 8:
			var x := raw.decode_u16(i * 8) / unit + rect.position.x
			var z := raw.decode_u16(i * 8 + 2) / unit + rect.position.y
			var yaw := raw.decode_u16(i * 8 + 4) / 65535.0 * TAU
			var s := raw.decode_u16(i * 8 + 6) / 20000.0
			var key := Vector2i(int(floor(x / GRASS_CELL)), int(floor(z / GRASS_CELL)))
			cells.get_or_add(key, []).append([Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), Vector3(x, height_at(x, z) - 0.05, z)), Color(cards[0], cards[1], cards[2], fposmod(i * 0.618, 1.0))])
	var mesh := _tuft_mesh()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for key in cells:
		var list: Array = cells[key]
		# ordem embaralhada: cortar o fim da lista reduz a densidade por igual
		for i in range(list.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t: Variant = list[i]
			list[i] = list[j]
			list[j] = t
		var mm := _multi(mesh, "Grass_%d_%d" % [key.x, key.y], true, false)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_custom_data(i, list[i][1])
		grass_total += list.size()
		_grass.append({"node": get_child(get_child_count() - 1), "mm": mm, "total": list.size(), "center": (Vector2(key) + Vector2(0.5, 0.5)) * GRASS_CELL})
	apply_grass()


## Aplica as distâncias e a densidade da qualidade escolhida.
func apply_distance() -> void:
	apply_grass()
	if _hill:
		_hill.visible_instance_count = _hill_dist.bsearch(tree_dist)


func apply_grass() -> void:
	for g in _grass:
		(g.mm as MultiMesh).visible_instance_count = int(g.total * clampf(grass_density, 0.0, 1.0))
	Materials3D.grass().set_shader_parameter("fade_end", grass_dist)
	_last_eye = Vector3.INF
