class_name Graphics3D
extends RefCounted
## Opções gráficas da versão 3D, gravadas em user://graphics3d.cfg (separadas das
## preferências do 2D, para um arquivo antigo continuar valendo). Um preset
## preenche todas as opções; mudar uma delas deixa o preset como "custom".

const PATH := "user://graphics3d.cfg"
const PRESETS := ["potato", "low", "medium", "high", "ultra"]
const PRESET_LABELS := {"potato": "Mínimo", "low": "Baixo", "medium": "Médio", "high": "Alto", "ultra": "Ultra", "custom": "Personalizado"}
## Valores de cada preset. Alvos medidos em docs/3d/OPTIMIZATION_REPORT.md. Reduzir a
## escala 3D exige um quadro intermediário, que na GPU integrada custa mais do que
## economiza até 1080p: por isso só o Mínimo a usa.
const VALUES := {
	"potato": {"render_scale": 0.75, "textures": 0, "shadows": 0, "distance": 0, "vegetation": 0.15, "aa": 0, "post": 0},
	"low": {"render_scale": 1.0, "textures": 0, "shadows": 0, "distance": 1, "vegetation": 0.5, "aa": 0, "post": 0},
	"medium": {"render_scale": 1.0, "textures": 1, "shadows": 1, "distance": 2, "vegetation": 0.75, "aa": 0, "post": 0},
	"high": {"render_scale": 1.0, "textures": 1, "shadows": 2, "distance": 3, "vegetation": 1.0, "aa": 1, "post": 1},
	"ultra": {"render_scale": 1.0, "textures": 1, "shadows": 3, "distance": 4, "vegetation": 1.0, "aa": 2, "post": 1},
}
const SHADOW_SIZE := [0, 1024, 2048, 4096]
const SHADOW_DIST := [0.0, 24.0, 32.0, 44.0]
## (árvore detalhada, árvore média, vegetação ao longe, capim)
const DISTANCE := [
	[6.0, 15.0, 110.0, 11.0], [8.0, 19.0, 170.0, 16.0], [11.0, 26.0, 230.0, 22.0],
	[14.0, 32.0, 280.0, 28.0], [20.0, 44.0, 320.0, 36.0]]
## As serras do fundo chegam a 590 m em todos os níveis: são só silhuetas.
const FAR_PLANE := 640.0
const FPS_LIMITS := [0, 30, 60, 120, 144]
const RESOLUTIONS := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]

static var path := PATH
static var enabled := true
static var preset := "medium"
static var render_scale := 1.0
static var textures := 1
static var shadows := 1
static var distance := 2
static var vegetation := 0.7
static var aa := 0
static var post := 0
static var fps_limit := 60
static var vsync := true
static var resolution := Vector2i.ZERO
static var tuned := false
## Câmera: primeira pessoa e velocidade do mouse (1 = normal).
static var first_person := false
static var mouse_speed := 1.0
const MOUSE_RANGE := Vector2(0.1, 4.0)
## Tamanho da interface no 3D: a tela de referência é maior que a do 2D (480x270), e
## painéis, textos e caixas de conversa ocupam menos espaço.
static var ui_size := 1
## Faixas de cinema e risco de luz nas cenas dirigidas.
static var lens := true
const UI_BASE := [Vector2i(768, 432), Vector2i(640, 360), Vector2i(480, 270)]
const UI_LABELS := ["Pequena", "Média", "Grande"]
static var _loaded := false
## Testes ligam o 3D mesmo sem janela.
static var force_headless := false


static func load_config() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		set_preset("medium")
		return
	enabled = bool(cfg.get_value("view", "enabled", true))
	set_preset(String(cfg.get_value("quality", "preset", "medium")))
	for k: String in VALUES.medium:
		if cfg.has_section_key("quality", k):
			_set_value(k, cfg.get_value("quality", k))
	preset = matching_preset()
	fps_limit = int(cfg.get_value("video", "fps_limit", 60))
	if not fps_limit in FPS_LIMITS:
		fps_limit = 60
	vsync = bool(cfg.get_value("video", "vsync", true))
	resolution = cfg.get_value("video", "resolution", Vector2i.ZERO)
	tuned = bool(cfg.get_value("quality", "tuned", false))
	first_person = bool(cfg.get_value("camera", "first_person", false))
	set_mouse_speed(float(cfg.get_value("camera", "mouse_speed", 1.0)))
	lens = bool(cfg.get_value("view", "lens", true))
	ui_size = clampi(int(cfg.get_value("view", "ui_size", 1)), 0, UI_BASE.size() - 1)


static func save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("view", "enabled", enabled)
	cfg.set_value("quality", "preset", preset)
	cfg.set_value("quality", "tuned", tuned)
	for k: String in VALUES.medium:
		cfg.set_value("quality", k, value(k))
	cfg.set_value("camera", "first_person", first_person)
	cfg.set_value("camera", "mouse_speed", mouse_speed)
	cfg.set_value("view", "ui_size", ui_size)
	cfg.set_value("view", "lens", lens)
	cfg.set_value("video", "fps_limit", fps_limit)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "resolution", resolution)
	cfg.save(path)


static func reset() -> void:
	_loaded = false
	enabled = true
	fps_limit = 60
	vsync = true
	resolution = Vector2i.ZERO
	tuned = false
	first_person = false
	mouse_speed = 1.0
	ui_size = 1
	lens = true
	set_preset("medium")


static func set_mouse_speed(v: float) -> void:
	mouse_speed = clampf(snappedf(v, 0.05), MOUSE_RANGE.x, MOUSE_RANGE.y)


static func ui_base() -> Vector2i:
	return UI_BASE[ui_size]


## A versão 3D só roda com janela; sem ela (testes, servidor) vale o mapa 2D.
static func active() -> bool:
	load_config()
	return enabled and (force_headless or DisplayServer.get_name() != "headless")


static func value(key: String) -> Variant:
	match key:
		"render_scale": return render_scale
		"textures": return textures
		"shadows": return shadows
		"distance": return distance
		"vegetation": return vegetation
		"aa": return aa
		"post": return post
	return null


static func _set_value(key: String, v: Variant) -> void:
	match key:
		"render_scale": render_scale = clampf(float(v), 0.5, 1.0)
		"textures": textures = clampi(int(v), 0, 1)
		"shadows": shadows = clampi(int(v), 0, SHADOW_SIZE.size() - 1)
		"distance": distance = clampi(int(v), 0, DISTANCE.size() - 1)
		"vegetation": vegetation = clampf(float(v), 0.0, 1.0)
		"aa": aa = clampi(int(v), 0, 2)
		"post": post = clampi(int(v), 0, 1)


static func set_value(key: String, v: Variant) -> void:
	_set_value(key, v)
	preset = matching_preset()


static func set_preset(id: String) -> void:
	preset = id if VALUES.has(id) else "medium"
	for k: String in VALUES[preset]:
		_set_value(k, VALUES[preset][k])


static func matching_preset() -> String:
	for id: String in PRESETS:
		var same := true
		for k: String in VALUES[id]:
			if not is_equal_approx(float(value(k)), float(VALUES[id][k])):
				same = false
				break
		if same:
			return id
	return "custom"


## Limite de quadros, sincronia vertical e tamanho da janela (valem também nos menus).
static func apply_video() -> void:
	load_config()
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = fps_limit
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if resolution != Vector2i.ZERO and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var size := resolution.min(screen.size)
		if DisplayServer.window_get_size() != size:
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


## Aplica a qualidade ao viewport e ao cenário montado.
static func apply_quality(vp: Viewport, scene: RegionScene3D, sky: SkyLight3D) -> void:
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = render_scale
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][aa]
	vp.mesh_lod_threshold = [3.0, 2.0, 1.4, 1.0, 0.7][distance]
	vp.positional_shadow_atlas_size = 0
	Materials3D.set_quality(textures, textures > 0, one_pass(), shadows <= 1, shadows <= 2)
	if sky:
		sky.set_one_pass(one_pass())
		sky.sun.shadow_enabled = shadows > 0
		if shadows > 0:
			RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[shadows], true)
			sky.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if shadows > 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
			sky.sun.directional_shadow_max_distance = SHADOW_DIST[shadows]
			sky.sun.directional_shadow_split_1 = 0.30
		sky.set_post(post > 0)
	if scene:
		var d: Array = DISTANCE[distance]
		scene.lod0_dist = d[0]
		scene.lod1_dist = d[1]
		scene.tree_dist = d[2]
		scene.grass_dist = d[3]
		scene.grass_density = vegetation
		scene.shadows_on = shadows > 0
		scene.apply_distance()


static func far_plane() -> float:
	return FAR_PLANE


## Sem sombra dinâmica nem efeitos de imagem, tudo sai numa passada só, com o sol assado.
static func one_pass() -> bool:
	return shadows == 0 and post == 0
