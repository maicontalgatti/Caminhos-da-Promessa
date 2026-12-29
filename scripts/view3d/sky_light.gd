class_name SkyLight3D
extends Node3D
## Céu, sol e luz ambiente por fase do dia e tempo que faz. Segue o relógio do
## jogo (WorldClock) e os mesmos quadros-chave da luz do 2D. O sol fica parado
## em cada fase: na passagem, a luz baixa, troca de lugar e volta, e as sombras
## assadas no chão são trocadas com o mesmo peso.

const PHASES := ["morning", "day", "evening", "night"]
## sun = (x leste, z sul, elevação em graus), igual a tools/art3d/bl_region.py.
## O sol é só levemente quente e o céu, frio: o contraste entre os dois é que dá a
## sensação de luz natural, sem tingir a imagem toda de amarelo.
const LOOK := {
	"morning": {"sun": Vector3(0.90, 0.44, 22), "color": Color("FFDDBC"), "energy": 1.55, "sky": Color("93A9CC"), "sky_e": 0.82, "ground": Color("7D6F60"), "ground_e": 0.62, "fog": Color("AEBBC9"), "haze": Color("F0D9BC"), "fog_d": 0.0030, "low": 0.020},
	"day": {"sun": Vector3(-0.42, 0.91, 48), "color": Color("FFF3E2"), "energy": 1.72, "sky": Color("9DB6DC"), "sky_e": 0.80, "ground": Color("8C7C68"), "ground_e": 0.62, "fog": Color("A3B6CA"), "haze": Color("D5DADB"), "fog_d": 0.0023, "low": 0.014},
	"evening": {"sun": Vector3(-0.93, 0.36, 15), "color": Color("FFCFA6"), "energy": 1.75, "sky": Color("93A3CC"), "sky_e": 0.98, "ground": Color("806E62"), "ground_e": 0.78, "fog": Color("A9A3AE"), "haze": Color("F2BE8A"), "fog_d": 0.0031, "low": 0.020},
	"night": {"sun": Vector3(0.35, 0.94, 58), "color": Color("A9BEE8"), "energy": 0.62, "sky": Color("5A6F9C"), "sky_e": 0.86, "ground": Color("3A4050"), "ground_e": 0.75, "fog": Color("232D42"), "haze": Color("36435E"), "fog_d": 0.0046, "low": 0.020},
}
## Tempo: (sol, ambiente, neblina x, véu do céu, vento, umidade, sombra das nuvens).
## Com nuvens soltas o sol brilha nos vãos; chuva, neblina e areia já fecham o céu inteiro.
const WEATHER := {
	"clear": [1.0, 1.0, 1.0, 0.0, 0.18, 0.0, 0.32], "clouds": [0.82, 1.05, 1.3, 0.55, 0.30, 0.0, 0.72],
	"mist": [0.45, 1.05, 7.5, 0.80, 0.08, 0.15, 0.0], "wind": [0.95, 1.0, 1.4, 0.10, 0.95, 0.0, 0.42],
	"rain": [0.22, 0.92, 2.6, 0.94, 0.55, 1.0, 0.0], "dust": [0.55, 0.95, 8.0, 0.85, 1.0, 0.0, 0.0],
}

## Dentro de casa: sem sol nem neblina, só a claridade assada da porta, das janelas e o fogo.
var interior := false
var tent := false
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var phase_weight := Vector4(0, 1, 0, 0)
var night_amount := 0.0
var sun_energy := 1.0
var clouds := Vector4.ZERO
## Cor que uma cena dirigida põe sobre toda a luz (branco = nenhuma).
var grade := Color.WHITE
## Meia largura (m) sem copas entre a câmera e a ação (cenas dirigidas).
var opening := 0.0
var _world := WorldEnvironment.new()
var _w: Array = WEATHER.clear.duplicate()
var _wind_dir := Vector2(0.86, 0.50)
var _texs := {}
var _info := {}
var _progress := -1.0
var _dirty := true


func _ready() -> void:
	name = "SkyLight"
	var sky := Sky.new()
	sky_mat.shader = Materials3D.shader("sky")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR  # a curva está em tone(), nos materiais
	env.fog_enabled = false  # idem para a neblina
	_world.environment = env
	add_child(_world)
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	sun.light_specular = 0.6
	add_child(sun)
	for p in PHASES:
		_texs[p] = Materials3D.texture("sky_%s.jpg" % p)
	var j := load(Materials3D.TEX + "sky_info.json") as JSON
	_info = j.data if j else {}


## Direção até o sol numa fase.
static func sun_dir(phase: String) -> Vector3:
	var s: Vector3 = LOOK[phase].sun
	var h := Vector2(s.x, s.y).normalized() * cos(deg_to_rad(s.z))
	return Vector3(h.x, sin(deg_to_rad(s.z)), h.y)


## Fases vizinhas e mistura para um ponto do dia (0..1), pelos quadros-chave do relógio.
static func blend_at(progress: float) -> Array:
	var keys: Array = WorldClock.TINT_KEYS
	for i in range(1, keys.size()):
		if progress <= float(keys[i][0]):
			var a := String(keys[i - 1][1])
			var b := String(keys[i][1])
			if a == b:
				return [a, b, 0.0]
			return [a, b, smoothstep(0.0, 1.0, (progress - float(keys[i - 1][0])) / (float(keys[i][0]) - float(keys[i - 1][0])))]
	return ["morning", "morning", 0.0]


func set_opening(v: float) -> void:
	if not is_equal_approx(v, opening):
		opening = v
		_dirty = true


func set_grade(c: Color) -> void:
	if not c.is_equal_approx(grade):
		grade = c
		_dirty = true


func update_sky(progress: float, weather: String, delta: float, instant := false) -> void:
	var goal: Array = WEATHER.get(weather, WEATHER.clear)
	var k := 1.0 if instant else clampf(delta / 2.5, 0.0, 1.0)
	for i in goal.size():
		var v := lerpf(_w[i], goal[i], k)
		if absf(v - float(_w[i])) > 0.0005:
			_dirty = true
		_w[i] = v
	if absf(progress - _progress) > 0.0006 or instant:
		_dirty = true
	if not _dirty:
		return
	_dirty = false
	_progress = progress
	if interior:
		_apply_interior()
		return
	var b := blend_at(progress)
	_apply(b[0], b[1], b[2])


func _apply(pa: String, pb: String, t: float) -> void:
	var a: Dictionary = LOOK[pa]
	var b: Dictionary = LOOK[pb]
	# o sol troca de posição no meio da passagem, quando a luz está mais baixa
	var near := pa if t < 0.5 else pb
	var dip := 1.0 - 0.80 * (1.0 - absf(t * 2.0 - 1.0)) if pa != pb else 1.0
	var dir := sun_dir(near)
	sun.look_at_from_position(dir * 40.0, Vector3.ZERO, Vector3.UP)
	sun.light_color = (LOOK[near].color as Color).lerp((a.color as Color).lerp(b.color, t), 0.35)
	sun_energy = float(LOOK[near].energy) * dip * float(_w[0])
	sun.light_energy = sun_energy
	phase_weight = Vector4.ZERO
	phase_weight[PHASES.find(near)] = 1.0
	_global("v3_phase", phase_weight)
	# a tinta do 2D multiplica a cor da tela, onde o desenho já é claro. Na luz, a potência
	# exata (2,2) deixaria a cena preta: 1,3 (0,75 se já é noite, que é escura por si) guarda o tom e ainda se enxerga a cena
	# e metade da cor dela basta: água e pano já são azuis à noite
	var grey_tint := grade.get_luminance()
	var soft := grade.lerp(Color(grey_tint, grey_tint, grey_tint), 0.5)
	var tint := _pow(soft, lerpf(1.3, 0.75, night_amount))
	var veil := _pow(soft, 0.6)
	var c := sun.light_color.srgb_to_linear() * sun_energy * tint
	_global("v3_sun", Vector4(c.r, c.g, c.b, 1.0))
	_global("v3_sun_dir", Vector4(dir.x, dir.y, dir.z, 0.0))
	night_amount = (1.0 - t if pa == "night" else 0.0) + (t if pb == "night" else 0.0)
	if pa == pb:
		night_amount = 1.0 if pa == "night" else 0.0
	# à noite não há sombra de nuvem, e as estrelas da foto ficam paradas
	clouds = Vector4(float(_w[6]) * (1.0 - night_amount), 1.0 - night_amount, opening, 0.0)
	_global("v3_clouds", clouds)
	var amb := float(_w[1])
	# cores em luz linear: os shaders recebem o valor pronto para somar
	var sky_c := (a.sky as Color).srgb_to_linear() * float(a.sky_e)
	var sky_c2 := (b.sky as Color).srgb_to_linear() * float(b.sky_e)
	var gr := (a.ground as Color).srgb_to_linear() * float(a.ground_e)
	var gr2 := (b.ground as Color).srgb_to_linear() * float(b.ground_e)
	# céu encoberto espalha mais luz: o ambiente cresce quando o sol some
	var fill := amb * (1.0 + (1.0 - float(_w[0])) * 0.55)
	_global("v3_amb_sky", _vec(sky_c.lerp(sky_c2, t) * fill * tint))
	_global("v3_amb_ground", _vec(gr.lerp(gr2, t) * amb * tint))
	_global("v3_wind", Vector4(_wind_dir.x, _wind_dir.y, _w[4], _w[5]))
	var fog := (a.fog as Color).lerp(b.fog, t)
	var haze := (a.haze as Color).lerp(b.haze, t)
	if float(_w[3]) > 0.0:
		var grey := Color(0.62, 0.55, 0.42) if float(_w[2]) > 7.9 else Color(0.60, 0.63, 0.66)
		fog = fog.lerp(grey * lerpf(1.0, 0.22, night_amount), float(_w[3]) * 0.65)
		haze = haze.lerp(fog, float(_w[3]) * 0.9)
	fog *= veil
	haze *= veil
	var f := fog.srgb_to_linear()
	var hz := haze.srgb_to_linear()
	_global("v3_fog", Vector4(f.r, f.g, f.b, lerpf(a.fog_d, b.fog_d, t) * float(_w[2])))
	_global("v3_haze", Vector4(hz.r, hz.g, hz.b, lerpf(a.low, b.low, t)))
	sky_mat.set_shader_parameter("sky_a", _texs[pa])
	sky_mat.set_shader_parameter("sky_b", _texs[pb])
	sky_mat.set_shader_parameter("blend", t if pa != pb else 0.0)
	sky_mat.set_shader_parameter("yaw_a", _yaw(pa))
	sky_mat.set_shader_parameter("yaw_b", _yaw(pb))
	sky_mat.set_shader_parameter("veil", Color(fog.r * 0.95, fog.g * 0.97, fog.b, float(_w[3])))
	sky_mat.set_shader_parameter("grade", Vector3(veil.r, veil.g, veil.b))
	_share_sky()


static func _pow(c: Color, e: float) -> Color:
	return Color(pow(c.r, e), pow(c.g, e), pow(c.b, e))


func _apply_interior() -> void:
	sun.visible = false
	sun_energy = 0.0
	night_amount = 0.0
	phase_weight = Vector4(0, 1, 0, 0)
	_global("v3_phase", phase_weight)
	_global("v3_sun", Vector4(0, 0, 0, 1))
	_global("v3_sun_dir", Vector4(0, 1, 0, 0))
	clouds = Vector4.ZERO
	_global("v3_clouds", clouds)
	var k := 0.85 if tent else 1.0
	_global("v3_amb_sky", Vector4(1.02, 0.96, 0.86, 1.0) * k)
	_global("v3_amb_ground", Vector4(0.56, 0.47, 0.37, 1.0) * k)
	_global("v3_wind", Vector4(1, 0, 0, 0))
	_global("v3_fog", Vector4(0.01, 0.008, 0.006, 0))
	_global("v3_haze", Vector4(0.01, 0.008, 0.006, 0))
	for p in ["sky_a", "sky_b"]:
		sky_mat.set_shader_parameter(p, _texs.night)
	sky_mat.set_shader_parameter("blend", 0.0)
	sky_mat.set_shader_parameter("veil", Color(0.055, 0.045, 0.037, 1.0))
	sky_mat.set_shader_parameter("grade", Vector3.ONE)
	_share_sky()


## A água reflete o céu que está no fundo.
func _share_sky() -> void:
	var v := {}
	for k in ["sky_a", "sky_b", "blend", "yaw_a", "yaw_b", "veil", "grade"]:
		v[k] = sky_mat.get_shader_parameter(k)
	Materials3D.set_sky(v)


## Há sombra dinâmica nesta cena?
func casts() -> bool:
	return sun.shadow_enabled and not interior


## Caminho de uma passada (níveis Mínimo e Baixo): sem a luz do motor, só o sol assado.
func set_one_pass(on: bool) -> void:
	sun.visible = not on and not interior


## Gradação leve (contraste e um brilho curto no céu e nas chamas): só nos níveis altos.
func set_post(on: bool) -> void:
	env.glow_enabled = on
	env.glow_intensity = 0.22
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.90


func _vec(c: Color) -> Vector4:
	return Vector4(c.r, c.g, c.b, 1.0)


func _yaw(phase: String) -> float:
	var d := sun_dir(phase)
	return -atan2(d.x, -d.z)


func _global(param: String, v: Variant) -> void:
	RenderingServer.global_shader_parameter_set(param, v)


func wind_strength() -> float:
	return float(_w[4])


## Quanto os feixes de luz entre as copas aparecem: sol baixo e céu aberto.
func shaft_amount() -> float:
	if interior or phase_weight.x + phase_weight.z < 0.5:
		return 0.0
	return clampf(sun_energy / 1.5, 0.0, 1.0) * smoothstep(0.6, 0.95, float(_w[0]))


func wetness() -> float:
	return float(_w[5])
