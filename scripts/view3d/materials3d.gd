class_name Materials3D
extends RefCounted
## Materiais compartilhados da versão 3D: poucos e reaproveitados por tudo (um
## array de texturas, um atlas de folhagem), para o cenário caber em poucas
## chamadas de desenho. A qualidade das texturas é trocada aqui.

const TEX := "res://assets/3d/textures/"
const SHADERS := "res://scripts/view3d/shaders/"
## Índices iguais aos de tools/art3d/bl_common.py (PAL). Alfa = força do tingimento.
const PALETTE: Array[Color] = [
	Color(1, 1, 1, 0.0), Color("B9A988", 0.80), Color("7C3D2E", 0.88), Color("384860", 0.86),
	Color("3B312A", 0.90), Color("0E0B09", 0.97), Color("5B4330", 0.75), Color("B08D62", 0.70),
	Color("4C4F2A", 0.92), Color("41283A", 0.92), Color("C08E3E", 0.88), Color("7E7A73", 0.90),
	Color("97332A", 0.95), Color("D9C594", 0.85), Color("5E6B45", 0.85), Color("33504E", 0.95)]

static var _cache: Dictionary = {}
static var texture_size := "1k"
## Caminho de uma passada só (sol assado, neblina e curva tonal no próprio material).
static var fast := false
## Plantas pela passada única mesmo com sombra dinâmica (nível Médio): elas projetam
## sombra, mas não a recebem, e a copa não é desenhada duas vezes.
static var light_plants := false
## O mesmo só para o capim (nível Alto): ele já usa a sombra assada do cenário e perde
## apenas a sombra de quem passa por cima.
static var light_grass := false


static func shader(name: String) -> Shader:
	return load(SHADERS + name + ".gdshader")


static func texture(name: String) -> Resource:
	return load(TEX + name)


## Qualidade: 0 = 512 px por material, 1 = 1024 px.
static func set_quality(level: int, normal_maps: bool, one_pass := false, plants_one_pass := false, grass_one_pass := false) -> void:
	texture_size = "1k" if level > 0 else "512"
	fast = one_pass
	light_plants = one_pass or plants_one_pass
	light_grass = light_plants or grass_one_pass
	_normals = normal_maps and not one_pass
	for k: String in _cache:
		if k == "water":
			continue
		_cache[k].shader = _pick(_cache[k].get_meta("shader"))
		if k in ["surface", "wood", "static", "terrain"]:
			_bind(_cache[k])
		elif k in ["foliage", "grass"]:
			_cache[k].set_shader_parameter("atlas", _atlas())
	for m in _extra:
		var mat: ShaderMaterial = m.get_ref()
		if mat:
			mat.shader = _pick("actor")
			_bind(mat)


## Variante do shader para a qualidade atual.
static func _pick(shader_name: String) -> Shader:
	var one := light_grass if shader_name == "grass" else (light_plants if shader_name == "foliage" else fast)
	return shader(shader_name + "_fast" if one and shader_name != "impostor" else shader_name)


static func _atlas() -> Texture2D:
	return texture("foliage.png" if texture_size == "1k" else "foliage_512.png")


static var _normals := true
static var _extra: Array[WeakRef] = []


static func _bind(m: ShaderMaterial) -> void:
	m.set_shader_parameter("albedo_tex", texture("surface_albedo_%s.jpg" % texture_size))
	m.set_shader_parameter("normal_tex", texture("surface_nrm_%s.jpg" % texture_size))
	m.set_shader_parameter("wear_tex", texture("wear.png"))
	m.set_shader_parameter("normal_amount", 1.0 if _normals else 0.0)
	m.set_shader_parameter("use_normal", _normals or fast)


static func _make(key: String, shader_name: String) -> ShaderMaterial:
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = _pick(shader_name)
	m.set_meta("shader", shader_name)
	m.resource_name = key
	_cache[key] = m
	return m


## Cores para um uniform vec4[]: convertidas para luz linear, com o alfa intacto.
static func linear(colors: Array) -> PackedVector4Array:
	var out := PackedVector4Array()
	for c: Color in colors:
		var l := c.srgb_to_linear()
		out.append(Vector4(l.r, l.g, l.b, c.a))
	return out


static func surface() -> ShaderMaterial:
	if not _cache.has("surface"):
		var m := _make("surface", "surface")
		m.set_shader_parameter("palette", linear(PALETTE))
		_bind(m)
	return _cache.surface


## Troncos e galhos: igual a surface(), mas a árvore que tapa o viajante recolhe.
static func wood() -> ShaderMaterial:
	if not _cache.has("wood"):
		var m := _make("wood", "surface")
		m.set_shader_parameter("palette", linear(PALETTE))
		m.set_shader_parameter("plant", true)
		_bind(m)
	return _cache.wood


## Cenário fixo: igual a surface(), com o sol das quatro fases assado por vértice.
static func scenery() -> ShaderMaterial:
	if not _cache.has("static"):
		var m := _make("static", "surface")
		m.set_shader_parameter("palette", linear(PALETTE))
		m.set_shader_parameter("baked_sun", true)
		_bind(m)
	return _cache.static


static func terrain() -> ShaderMaterial:
	if not _cache.has("terrain"):
		# desenhado depois dos objetos: o chão que eles tapam não é calculado
		_make("terrain", "terrain").render_priority = 5
		_bind(_cache.terrain)
	return _cache.terrain


## O céu que a água reflete: SkyLight3D manda os mesmos valores que dá ao céu.
static var _sky := {}
static var _mirrors: Array[WeakRef] = []


static func set_sky(values: Dictionary) -> void:
	_sky = values
	_mirrors = _mirrors.filter(func(r: WeakRef) -> bool: return r.get_ref() != null)
	for r in _mirrors:
		for k: String in values:
			(r.get_ref() as ShaderMaterial).set_shader_parameter(k, values[k])


static func _mirror(m: ShaderMaterial) -> ShaderMaterial:
	_mirrors.append(weakref(m))
	for k: String in _sky:
		m.set_shader_parameter(k, _sky[k])
	return m


## Água pequena: bebedouro, nascente, tanque e a que cai do cântaro.
static func small_water() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader("water")
	return _mirror(m)


## Água aberta (ribeiro, lago, mar, canal): malha "water" do terreno, com a profundidade na cor.
static func water() -> ShaderMaterial:
	if not _cache.has("water"):
		var m := ShaderMaterial.new()
		m.shader = shader("open_water")
		m.set_meta("shader", "")
		m.resource_name = "water"
		_cache["water"] = _mirror(m)
	return _cache.water


static func foliage() -> ShaderMaterial:
	if not _cache.has("foliage"):
		_make("foliage", "foliage").set_shader_parameter("atlas", _atlas())
	return _cache.foliage


static func impostor() -> ShaderMaterial:
	if not _cache.has("impostor"):
		_make("impostor", "impostor").set_shader_parameter("atlas", texture("impostors.png"))
	return _cache.impostor


static func grass() -> ShaderMaterial:
	if not _cache.has("grass"):
		_make("grass", "grass").set_shader_parameter("atlas", _atlas())
	return _cache.grass


## Material próprio de um personagem (cores de pele e roupa por instância).
static func actor() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _pick("actor")
	_bind(m)
	_extra = _extra.filter(func(r: WeakRef) -> bool: return r.get_ref() != null)
	_extra.append(weakref(m))
	return m


## Liga cada superfície do modelo importado ao material de mesmo nome.
static func apply(mesh: Mesh, baked := false, plant := false) -> void:
	for i in mesh.get_surface_count():
		var src := mesh.surface_get_material(i)
		match src.resource_name if src else "":
			"foliage": mesh.surface_set_material(i, foliage())
			"terrain": mesh.surface_set_material(i, terrain())
			"water": mesh.surface_set_material(i, water())
			_: mesh.surface_set_material(i, scenery() if baked else (wood() if plant else surface()))


static func clear() -> void:
	_cache.clear()
	_extra.clear()
