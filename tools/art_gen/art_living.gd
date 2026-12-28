extends RefCounted
## Arte PROVISÓRIA dos caminhos novos (trilha da serra, celeiros do Egito,
## deserto de Sim, colinas de Belém e margem da Galileia) e dos interiores da
## aldeia. Chamado por generate_art.gd (`-- --living-only` gera só isto); não
## altera nenhum PNG anterior: tem semente própria e só escreve nomes novos.
##
## Restrições de época em docs/art_bible.md: barco de tábuas com uma vela e
## remos, rede de linho com pesos de pedra, casa de basalto baixa na Galileia,
## nada de moedas, vidro ou ferro nas épocas antigas. O maná é só um orvalho
## claro no chão: não brilha e não se coleta.

const PC = preload("res://tools/art_gen/pixel_canvas.gd")
const INK := Color("#2b1d14")
const ENV := "res://assets/environments/"
const CHARS := "res://assets/characters/"
const ITEMS := "res://assets/items/"

## Mesmo formato de art_lands.PROPS (lido por build_regions.gd e build_interior.gd).
const PROPS := {
	# Trilha da serra
	"cairn": {"origin": Vector2(10, 21), "col": Rect2(-8, -5, 16, 5)},
	"spring_rocks": {"origin": Vector2(24, 30), "col": Rect2(-22, -16, 44, 14)},
	"lookout_rock": {"origin": Vector2(28, 26), "col": Rect2(-26, -12, 52, 11)},
	"camp_mats": {"origin": Vector2(17, 13)},
	# Celeiros do Egito
	"mudbrick_house": {"origin": Vector2(40, 59), "col": Rect2(-38, -24, 76, 22)},
	"prison_house": {"origin": Vector2(44, 63), "col": Rect2(-42, -26, 84, 24)},
	"sack_pile": {"origin": Vector2(18, 22), "col": Rect2(-16, -7, 32, 7)},
	"empty_baskets": {"origin": Vector2(14, 13), "col": Rect2(-11, -4, 22, 4)},
	# Deserto de Sim
	"manna_patch": {"origin": Vector2(16, 8)},
	"omer_vessels": {"origin": Vector2(12, 15), "col": Rect2(-9, -4, 18, 4)},
	# Colinas de Belém
	"sling_stones": {"origin": Vector2(9, 9)},
	"clay_shard": {"origin": Vector2(8, 9)},
	"beast_tracks": {"origin": Vector2(16, 9)},
	"brush_gap": {"origin": Vector2(16, 14), "col": Rect2(-14, -5, 28, 5)},
	# Margem da Galileia
	"boat_beached": {"origin": Vector2(38, 32), "col": Rect2(-33, -13, 66, 11)},
	"boat_moored": {"origin": Vector2(38, 46), "col": Rect2(-33, -13, 66, 11)},
	"boat_far": {"origin": Vector2(14, 20)},
	"net_rack": {"origin": Vector2(24, 34), "col": Rect2(-22, -4, 44, 4)},
	"net_heap": {"origin": Vector2(12, 11), "col": Rect2(-9, -4, 18, 4)},
	"fish_basket": {"origin": Vector2(9, 13), "col": Rect2(-6, -4, 12, 4)},
	"basalt_house": {"origin": Vector2(38, 53), "col": Rect2(-36, -22, 72, 20)},
	"mooring_stone": {"origin": Vector2(7, 11), "col": Rect2(-5, -4, 10, 4)},
	"basalt_wall_h": {"origin": Vector2(8, 23), "col": Rect2(-8, -8, 16, 8)},
	"basalt_wall_v": {"origin": Vector2(8, 23), "col": Rect2(-4, -16, 8, 16)},
	# Interiores
	"room_wall": {"origin": Vector2(8, 33), "col": Rect2(-8, -8, 16, 8)},
	"room_side": {"origin": Vector2(8, 16), "col": Rect2(-8, -16, 16, 16)},
	"room_front": {"origin": Vector2(8, 16), "col": Rect2(-8, -10, 16, 10)},
	"tent_wall": {"origin": Vector2(8, 33), "col": Rect2(-8, -8, 16, 8)},
	"tent_side": {"origin": Vector2(8, 16), "col": Rect2(-8, -16, 16, 16)},
	"tent_front": {"origin": Vector2(8, 16), "col": Rect2(-8, -10, 16, 10)},
	"tent_pole": {"origin": Vector2(4, 44), "col": Rect2(-2, -3, 4, 3)},
	"potter_wheel": {"origin": Vector2(12, 17), "col": Rect2(-10, -6, 20, 6)},
	"clay_heap": {"origin": Vector2(10, 10), "col": Rect2(-8, -4, 16, 4)},
	"shelf_pots": {"origin": Vector2(18, 32), "col": Rect2(-17, -6, 34, 6)},
	"hearth": {"origin": Vector2(10, 11), "col": Rect2(-8, -5, 16, 5)},
	"woven_rug": {"origin": Vector2(20, 24)},
	"sleep_mats": {"origin": Vector2(20, 26), "col": Rect2(-18, -20, 36, 18)},
	"wall_tools": {"origin": Vector2(11, 30)},
	"window_light": {"origin": Vector2(7, 34)},
	"stand_loom": {"origin": Vector2(17, 33), "col": Rect2(-15, -5, 30, 5)},
	"wool_baskets": {"origin": Vector2(13, 13), "col": Rect2(-11, -4, 22, 4)},
}

const LOOKS := {
	# Trilha da serra (patriarcas)
	"naama": {
		"skin": "#b9805a", "skin_shade": "#966243",
		"robe": "#7e8a5a", "robe_shade": "#626c44", "robe_light": "#98a472", "hem": "#c2a878",
		"sash": "#5a3d27", "head": "veil", "head_color": "#d8caa4", "head_shade": "#b8aa84",
		"band": "#8e5e36", "hair": "#2e1d12", "beard": false, "staff": "#795437", "crook": true,
	},
	"lavi": {
		"skin": "#a8714c", "skin_shade": "#86573a",
		"robe": "#a8603c", "robe_shade": "#864a2c", "robe_light": "#c07a54",
		"sash": "#e2d6ba", "head": "cloth", "head_color": "#5a6e8a", "head_shade": "#46566e",
		"band": "#c9a227", "hair": "#2b1d14", "beard": true, "bag": "#6d4420",
	},
	"keren": {
		"skin": "#b98a68", "skin_shade": "#96684a",
		"robe": "#6e5a6a", "robe_shade": "#564654", "robe_light": "#867282",
		"sash": "#a08a5e", "head": "veil", "head_color": "#cfc4ac", "head_shade": "#afa48c",
		"band": "#6e5a6a", "hair": "#e2dccf", "beard": false, "mantle": "#8e7a5a", "stoop": 2, "staff": "#8b6a44",
	},
	# Celeiros do Egito
	"hapu": {
		"skin": "#8a5a3c", "skin_shade": "#6e4630",
		"robe": "#f2ecdc", "robe_shade": "#d2cab6", "robe_light": "#fbf8ee",
		"sash": "#b8734d", "head": "hair", "head_color": "#1e1612", "head_shade": "#120c0a",
		"band": "#1e1612", "hair": "#1e1612", "beard": false, "collar": "#b8734d", "feet": "#a08a5e",
	},
	"teti": {
		"skin": "#6e4630", "skin_shade": "#563424",
		"robe": "#e2d8c0", "robe_shade": "#c2b8a0", "robe_light": "#efe6d2", "robe_bottom": 23,
		"sash": "#8b5a2b", "head": "cloth", "head_color": "#efe8d6", "head_shade": "#cfc6b0",
		"band": "#8b5a2b", "hair": "#120c0a", "beard": false, "feet": "#563424",
	},
	"mirit": {
		"skin": "#c08a60", "skin_shade": "#9c6a45",
		"robe": "#9e7a5a", "robe_shade": "#7e5e44", "robe_light": "#b48e6c", "hem": "#5a3d27",
		"sash": "#5a3d27", "head": "veil", "head_color": "#8a96a0", "head_shade": "#6e7a84",
		"band": "#5a3d27", "hair": "#2e1d12", "beard": false, "bag": "#8b5a2b",
	},
	"noam": {
		"skin": "#c98e62", "skin_shade": "#a8714c",
		"robe": "#c2a878", "robe_shade": "#a28a5e", "robe_light": "#d8c092", "robe_bottom": 26,
		"sash": "#795437", "head": "hair", "head_color": "#3a2618", "head_shade": "#2b1d14",
		"band": "#3a2618", "hair": "#3a2618", "beard": false, "child": true, "feet": "#a8714c",
	},
	# Colinas de Belém (Davi pastor)
	"hadar": {
		"skin": "#a06a45", "skin_shade": "#7e5134",
		"robe": "#6d5a40", "robe_shade": "#554530", "robe_light": "#877254",
		"sash": "#3d2a1a", "head": "cloth", "head_color": "#cfc4ac", "head_shade": "#afa48c",
		"band": "#3d2a1a", "hair": "#d8d0c0", "beard": true, "mantle": "#8b5a2b", "mantle_edge": "#c2a878",
		"staff": "#6b4423", "crook": true, "stoop": 1,
	},
	"gadi": {
		"skin": "#c08a60", "skin_shade": "#9c6a45",
		"robe": "#d8ccb0", "robe_shade": "#b8ac90", "robe_light": "#e8dcc2", "robe_bottom": 25,
		"sash": "#7a8b3a", "head": "hair", "head_color": "#3a2618", "head_shade": "#2b1d14",
		"band": "#7a8b3a", "hair": "#3a2618", "beard": false, "bag": "#8b5a2b", "staff": "#8b6a44",
	},
	# Margem da Galileia
	"eitan": {
		"skin": "#a06a45", "skin_shade": "#7e5134",
		"robe": "#5f7f8a", "robe_shade": "#4a646e", "robe_light": "#7a99a4", "robe_bottom": 25,
		"sash": "#d8ccb4", "head": "cloth", "head_color": "#d9c8a0", "head_shade": "#b8a880",
		"band": "#5a3d27", "hair": "#4a4038", "beard": true, "feet": "#7e5134",
	},
	"dalia": {
		"skin": "#b9805a", "skin_shade": "#966243",
		"robe": "#9e4a3a", "robe_shade": "#7e382c", "robe_light": "#b86452", "clavi": "#e2d6ba",
		"sash": "#e2d6ba", "head": "veil", "head_color": "#e8dcc0", "head_shade": "#c8bca0",
		"band": "#7a8b3a", "hair": "#2b1d14", "beard": false,
	},
	"tovi": {
		"skin": "#c98e62", "skin_shade": "#a8714c",
		"robe": "#d9c8a0", "robe_shade": "#b8a880", "robe_light": "#e8dab8", "robe_bottom": 26,
		"sash": "#4a9bb5", "head": "hair", "head_color": "#2b1d14", "head_shade": "#1e140c",
		"band": "#2b1d14", "hair": "#2b1d14", "beard": false, "child": true, "feet": "#a8714c",
	},
}

var gen  # generate_art.gd: fornece _character_frame
var rng := RandomNumberGenerator.new()


func _init(generator) -> void:
	gen = generator


func generate() -> void:
	rng.seed = 9_2026
	gen.rng.seed = 9_2027
	_road()
	_egypt()
	_desert()
	_shore()
	_interiors()
	_characters()
	_icons()


func _characters() -> void:
	for id in LOOKS:
		var look: Dictionary = LOOKS[id]
		var sheet = PC.new(24 * 6, 32 * 4)
		for dir in 4:
			for frame in 6:
				sheet.blit(gen._character_frame(dir, frame, look), frame * 24, dir * 32)
		sheet.save(CHARS + "%s.png" % id)


func _env(cv, id: String) -> void:
	cv.save(ENV + id + ".png")


## Pedra arredondada com luz de cima.
func _stone(cv, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	cv.ellipse(cx, cy, rx, ry, col.darkened(0.22))
	cv.ellipse(cx - 0.5, cy - 0.6, rx - 0.6, ry - 0.6, col)
	cv.ellipse_on_solid(cx - rx * 0.3, cy - ry * 0.45, rx * 0.45, ry * 0.35, col.lightened(0.18))


# ---------------------------------------------------------------- serra e colinas

func _road() -> void:
	var stone := Color("#b8ab90")
	# Marco de pedras empilhadas por quem passa
	var cv = PC.new(20, 23)
	_stone(cv, 5, 18, 4.5, 3, stone.darkened(0.08))
	_stone(cv, 14, 18, 5, 3, stone)
	_stone(cv, 10, 14, 5.5, 3, stone.lightened(0.05))
	_stone(cv, 9, 10, 4, 2.5, stone.darkened(0.05))
	_stone(cv, 10.5, 6.5, 3, 2, stone.lightened(0.08))
	_stone(cv, 10, 3.5, 2, 1.5, Color("#d6ccb4"))
	cv.outline(INK)
	cv.shadow(10, 21, 9, 1.4)
	_env(cv, "cairn")
	# Olho-d'água entre pedras
	cv = PC.new(48, 32)
	for s in [[7, 13, 7, 6], [16, 9, 8, 6], [28, 8, 8, 6], [39, 12, 7, 6]]:
		_stone(cv, s[0], s[1], s[2], s[3], stone.darkened(rng.randf_range(0.0, 0.12)))
	cv.ellipse(24, 22, 19, 7, Color("#6e6050"))
	cv.ellipse(24, 22, 17.5, 6, Color("#3a7f9c"))
	cv.ellipse(23, 21, 14, 4, Color("#5aa0b8"))
	cv.line(24, 12, 24, 19, Color("#a8d4e0"))
	cv.line(25, 13, 25, 19, Color("#d8eef2"))
	cv.rect(18, 21, 5, 1, Color("#a8d4e0"))
	cv.rect(28, 23, 6, 1, Color("#a8d4e0"))
	for g in [[4, 24], [43, 24], [8, 27], [40, 27]]:
		cv.line(g[0], g[1], g[0] - 1, g[1] - 5, Color("#6f8f3c"))
		cv.line(g[0] + 1, g[1], g[0] + 2, g[1] - 4, Color("#8aa84a"))
	cv.outline(INK)
	_env(cv, "spring_rocks")
	# Laje do mirante
	cv = PC.new(56, 28)
	_stone(cv, 28, 17, 26, 8, stone.darkened(0.06))
	_stone(cv, 20, 12, 15, 6, stone)
	_stone(cv, 42, 15, 11, 6, stone.darkened(0.12))
	cv.line(9, 16, 20, 18, stone.darkened(0.35))
	cv.line(30, 13, 38, 21, stone.darkened(0.35))
	cv.outline(INK)
	cv.shadow(28, 25.5, 26, 1.8)
	_env(cv, "lookout_rock")
	# Esteiras do acampamento
	cv = PC.new(34, 15)
	for i in 2:
		var x := 1 + i * 17
		cv.rect(x, 3, 14, 9, Color("#b89a6a") if i == 0 else Color("#8e7a5a"))
		cv.rect(x, 3, 14, 1, Color("#d8c092"))
		for k in range(x + 2, x + 13, 3):
			cv.rect(k, 4, 1, 8, Color("#977a4e") if i == 0 else Color("#6e5c40"))
		cv.rect(x + 1, 4, 4, 3, Color("#d8ccb0"))
	cv.outline(INK)
	_env(cv, "camp_mats")
	# Pedras lisas para a funda (1Sm 17:40 fala em pedras lisas do ribeiro)
	cv = PC.new(18, 11)
	for s in [[4, 6, 2.4, 1.8], [9, 5, 2.6, 2], [14, 6.5, 2.2, 1.8], [7, 8, 2, 1.6], [11.5, 8.2, 2, 1.5]]:
		_stone(cv, s[0], s[1], s[2], s[3], Color("#c8c0ae"))
	cv.outline(INK)
	_env(cv, "sling_stones")
	# Caco de tigela com uma marca riscada
	cv = PC.new(16, 11)
	cv.ellipse(8, 6.5, 5.5, 3, Color("#a86a44"))
	cv.ellipse(8, 5.6, 4.6, 2.2, Color("#c4855a"))
	cv.rect(9, 2, 5, 3, Color(0, 0, 0, 0))
	cv.line(5, 6, 9, 5, Color("#7e4a2e"))
	cv.line(6, 5, 8, 7, Color("#7e4a2e"))
	cv.outline(INK)
	_env(cv, "clay_shard")
	# Pegadas de fera na terra
	cv = PC.new(32, 12)
	for p in [[4, 8], [12, 5], [20, 8], [28, 4]]:
		cv.ellipse(p[0], p[1], 2.2, 1.6, Color(0.24, 0.16, 0.1, 0.62))
		for k in [-2, 0, 2]:
			cv.px(p[0] + k, p[1] - 3, Color(0.24, 0.16, 0.1, 0.62))
	_env(cv, "beast_tracks")
	# Falha na cerca de espinhos
	cv = PC.new(32, 17)
	for i in 16:
		var x := rng.randi_range(3, 28)
		cv.line(x, 13, x + rng.randi_range(-4, 4), rng.randi_range(3, 9), Color("#6e5a46") if i % 2 == 0 else Color("#8e7a5e"))
	cv.rect(3, 12, 26, 2, Color("#5a4636"))
	cv.outline(INK)
	_env(cv, "brush_gap")


# ---------------------------------------------------------------- Egito

func _egypt() -> void:
	var brick := Color("#b98a5c")
	# Casa de tijolo de barro caiada (depósito e moradia)
	var cv = PC.new(80, 62)
	cv.rect(3, 14, 74, 44, Color("#d6b48a"))
	cv.speckle(Rect2i(3, 14, 74, 44), [Color("#c9a47a"), Color("#e0c29a")], 0.08, rng)
	cv.rect(3, 6, 74, 10, Color("#e2c8a0"))
	cv.rect(3, 6, 74, 2, Color("#efdcb8"))
	cv.rect(3, 15, 74, 2, brick.darkened(0.15))
	cv.rect(33, 32, 15, 26, Color("#3a2a1e"))
	cv.rect(35, 34, 11, 24, Color("#795437"))
	cv.rect(35, 40, 11, 1, Color("#5a3d27"))
	cv.rect(35, 49, 11, 1, Color("#5a3d27"))
	cv.rect(31, 30, 19, 2, Color("#8b5a2b"))
	for x in [14, 61]:
		cv.rect(x, 26, 7, 5, Color("#4a3426"))
		cv.rect(x, 26, 7, 1, Color("#795437"))
	cv.rect(3, 55, 74, 3, brick.darkened(0.1))
	cv.outline(INK)
	cv.shadow(40, 59.5, 37, 2)
	_env(cv, "mudbrick_house")
	# Casa do cárcere: paredes altas, porta pequena trancada, sem janelas baixas
	cv = PC.new(88, 66)
	cv.rect(3, 6, 82, 56, Color("#a8794e"))
	gen._stone_blocks(cv, 3, 18, 82, 44, Color("#a8794e"), Color("#87603e"), Color("#b98a5c"))
	cv.rect(3, 6, 82, 12, Color("#c9a070"))
	cv.rect(3, 6, 82, 2, Color("#ddb88a"))
	cv.rect(3, 17, 82, 2, Color("#7a5636"))
	cv.rect(37, 40, 14, 22, Color("#2e2018"))
	cv.rect(39, 42, 10, 20, Color("#6d4a2e"))
	cv.rect(37, 50, 14, 2, Color("#3d2a1a"))
	cv.rect(42, 48, 4, 5, Color("#3d2a1a"))
	for x in [16, 28, 58, 70]:
		cv.rect(x, 25, 3, 5, Color("#2e2018"))
	cv.outline(INK)
	cv.shadow(44, 63.5, 41, 2)
	_env(cv, "prison_house")
	# Pilha de sacos
	cv = PC.new(36, 24)
	for s in [[8, 18], [18, 18], [28, 18], [13, 11], [23, 11], [18, 5]]:
		cv.ellipse(s[0], s[1], 6, 4.2, Color("#b09a72"))
		cv.ellipse(s[0] - 0.5, s[1] - 0.8, 5.2, 3.4, Color("#d8c8a4"))
		cv.rect(s[0] - 1, s[1] - 4, 3, 1, Color("#795437"))
	cv.outline(INK)
	cv.shadow(18, 22, 16, 1.4)
	_env(cv, "sack_pile")
	# Cestos vazios dos anos de fome
	cv = PC.new(28, 15)
	for x in [7, 20]:
		cv.ellipse(x, 9, 6, 4, Color("#8e6a36"))
		cv.ellipse(x, 6.5, 6, 2.6, Color("#c9a45c"))
		cv.ellipse(x, 6.5, 4.6, 1.8, Color("#4a3426"))
	cv.outline(INK)
	cv.shadow(14, 13, 12, 1.2)
	_env(cv, "empty_baskets")


# ---------------------------------------------------------------- deserto

func _desert() -> void:
	# "coisa fina e redonda", como geada sobre a terra (Êx 16:14): pontos claros
	# e opacos, sem brilho nem contorno.
	var cv = PC.new(32, 14)
	for i in 46:
		var a := rng.randf_range(0, TAU)
		var d := sqrt(rng.randf())
		var x := 16 + int(cos(a) * d * 15)
		var y := 7 + int(sin(a) * d * 6)
		cv.px(x, y, Color("#efe9da"))
		if rng.randf() < 0.35:
			cv.px(x + 1, y, Color("#d8cfba"))
	_env(cv, "manna_patch")
	# Vasilhas de medir
	cv = PC.new(24, 17)
	for v in [[6, 10, 4.5], [16, 9, 5.5]]:
		cv.ellipse(v[0], v[1], v[2], v[2] * 0.85, Color("#a8794e"))
		cv.ellipse(v[0] - 0.6, v[1] - 0.6, v[2] - 1, v[2] * 0.85 - 1, Color("#c2956a"))
		cv.ellipse(v[0], v[1] - v[2] * 0.55, v[2] - 1.2, 1.4, Color("#4a3426"))
	cv.outline(INK)
	cv.shadow(12, 15, 10, 1.2)
	_env(cv, "omer_vessels")


# ---------------------------------------------------------------- Galileia

## Casco de tábuas visto de lado, com popa e proa altas.
func _hull(cv, x0: int, y0: int, w: int, h: int) -> void:
	var wood := Color("#8b6a44")
	for x in w:
		var t := float(x) / float(w - 1)
		var lift := pow(absf(t - 0.5) * 2.0, 2.6) * 7.0
		var bottom := pow(absf(t - 0.5) * 2.0, 3.0) * (h - 4)
		var top := y0 + 7 - int(lift)
		var low := y0 + 7 + h - int(bottom)
		for y in range(top, low):
			var row := y - top
			var col := wood if row % 4 != 3 else wood.darkened(0.25)
			if row == 0:
				col = Color("#c2a070")
			elif row == 1:
				col = Color("#a8845a")
			if y > low - 3:
				col = col.darkened(0.18)
			cv.px(x0 + x, y, col)
	for k in 5:
		var x := x0 + 9 + k * int((w - 18) / 4.0)
		cv.rect(x, y0 + 8, 1, h - 5, wood.darkened(0.3))


func _net(cv, r: Rect2i, col: Color) -> void:
	for y in r.size.y:
		for x in r.size.x:
			if (x + y) % 4 == 0 or (x - y + 400) % 4 == 0:
				cv.px(r.position.x + x, r.position.y + y, col)


func _shore() -> void:
	# Barco puxado na areia, vela enrolada
	var cv = PC.new(76, 34)
	cv.rect(22, 5, 2, 14, Color("#6d4e38"))
	cv.rect(52, 4, 2, 14, Color("#6d4e38"))
	cv.line(18, 6, 58, 3, Color("#795437"))
	for x in range(20, 58, 2):
		cv.rect(x, 5 - (x - 20) / 18, 2, 3, Color("#e2d6ba") if x % 4 == 0 else Color("#cdbd98"))
	_hull(cv, 4, 9, 68, 14)
	cv.rect(28, 13, 20, 2, Color("#5a3d27"))
	cv.outline(INK)
	cv.shadow(38, 31, 32, 2)
	_env(cv, "boat_beached")
	# Barco amarrado, mastro em pé
	cv = PC.new(76, 48)
	cv.rect(37, 2, 2, 24, Color("#795437"))
	cv.line(20, 9, 56, 6, Color("#8b5a2b"))
	for x in range(22, 55):
		cv.rect(x, 9 - int((x - 22) / 12.0), 1, 4 + (x % 5) / 3, Color("#e2d6ba") if x % 3 else Color("#c8b890"))
	cv.line(38, 3, 8, 24, Color("#a89070"))
	cv.line(38, 3, 68, 24, Color("#a89070"))
	_hull(cv, 4, 20, 68, 14)
	cv.outline(INK)
	for x in range(6, 70, 3):
		cv.px(x, 43 + x % 2, Color(0.85, 0.93, 0.95, 0.8))
	_env(cv, "boat_moored")
	# "Outros barquinhos" longe da margem
	cv = PC.new(28, 22)
	cv.rect(13, 2, 1, 13, Color("#5a3d27"))
	for y in 9:
		cv.rect(14, 4 + y, 2 + y / 2, 1, Color("#e2d6ba"))
		cv.rect(13 - y / 2 - 1, 4 + y, 1 + y / 2, 1, Color("#cdbd98"))
	cv.ellipse(14, 15, 10, 3.5, Color("#795437"))
	cv.rect(3, 11, 22, 3, Color(0, 0, 0, 0))
	cv.rect(5, 14, 18, 1, Color("#a8845a"))
	cv.outline(INK)
	for x in range(3, 26, 3):
		cv.px(x, 19, Color(0.85, 0.93, 0.95, 0.7))
	_env(cv, "boat_far")
	# Rede secando em varas
	cv = PC.new(48, 36)
	_net(cv, Rect2i(5, 6, 38, 20), Color("#b8a880"))
	_net(cv, Rect2i(9, 24, 30, 5), Color("#a89870"))
	cv.rect(3, 4, 42, 2, Color("#8b6a44"))
	for x in [3, 23, 43]:
		cv.rect(x, 3, 2, 31, Color("#795437"))
	for x in range(8, 42, 6):
		cv.rect(x, 27, 2, 2, Color("#8a8a84"))
	cv.outline(INK, Rect2i(0, 0, 48, 6))
	cv.shadow(24, 34, 21, 1.2)
	_env(cv, "net_rack")
	# Rede amontoada
	cv = PC.new(24, 13)
	cv.ellipse(12, 7, 10, 4.5, Color("#8e7a5a"))
	cv.ellipse(11, 6, 8.5, 3.6, Color("#a89070"))
	_net_on(cv, Rect2i(2, 2, 20, 9), Color("#c8b890"))
	cv.rect(4, 10, 2, 2, Color("#8a8a84"))
	cv.rect(17, 10, 2, 2, Color("#8a8a84"))
	cv.outline(INK)
	cv.shadow(12, 11, 10, 1)
	_env(cv, "net_heap")
	# Cesto de peixe
	cv = PC.new(18, 15)
	cv.ellipse(9, 9, 6.5, 4.5, Color("#8e6a36"))
	cv.ellipse(9, 6, 6.5, 2.8, Color("#c9a45c"))
	for f in [[6, 5], [10, 4], [12, 6]]:
		cv.ellipse(f[0], f[1], 2.8, 1.1, Color("#9ab0b8"))
		cv.px(f[0] - 2, f[1], Color("#2b1d14"))
	cv.outline(INK)
	cv.shadow(9, 13, 7, 1.1)
	_env(cv, "fish_basket")
	# Casa de basalto baixa
	cv = PC.new(76, 56)
	var basalt := Color("#6a6660")
	cv.rect(3, 6, 70, 46, basalt)
	_dry(cv, Rect2i(3, 17, 70, 35), basalt, Color("#3e3b38"), Color("#827e76"))
	cv.rect(3, 6, 70, 11, Color("#b8a27c"))
	cv.rect(3, 6, 70, 2, Color("#cfbb96"))
	for x in range(8, 72, 8):
		cv.rect(x, 15, 3, 3, Color("#795437"))
	cv.rect(31, 30, 13, 22, Color("#2b2420"))
	cv.rect(33, 32, 9, 20, Color("#795437"))
	cv.rect(29, 28, 17, 2, Color("#4e4a46"))
	cv.rect(12, 24, 6, 5, Color("#2b2420"))
	cv.rect(58, 24, 6, 5, Color("#2b2420"))
	cv.outline(INK)
	cv.shadow(38, 53.5, 35, 2)
	_env(cv, "basalt_house")
	# Pedra de amarração (furada), comum nas margens do lago
	cv = PC.new(14, 13)
	_stone(cv, 7, 7, 5.5, 4.8, Color("#7a766e"))
	cv.ellipse(7, 6, 1.6, 1.6, Color("#2b2420"))
	cv.line(8, 7, 13, 11, Color("#c2a878"))
	cv.outline(INK)
	_env(cv, "mooring_stone")
	for horizontal in [true, false]:
		cv = PC.new(16, 24)
		if horizontal:
			cv.rect(0, 6, 16, 5, Color("#8a867e"))
			cv.rect(0, 6, 16, 1, Color("#a09c94"))
			_dry(cv, Rect2i(0, 11, 16, 12), basalt, Color("#3e3b38"), Color("#827e76"))
		else:
			cv.rect(4, 6, 8, 16, Color("#8a867e"))
			cv.rect(4, 6, 1, 16, Color("#a09c94"))
			cv.speckle(Rect2i(4, 6, 8, 16), [Color("#a09c94"), Color("#76726a")], 0.18, rng)
		cv.outline(INK)
		_env(cv, "basalt_wall_h" if horizontal else "basalt_wall_v")


func _net_on(cv, r: Rect2i, col: Color) -> void:
	for y in r.size.y:
		for x in r.size.x:
			if ((x + y) % 3 == 0 or (x - y + 300) % 3 == 0) and cv.is_solid(r.position.x + x, r.position.y + y):
				cv.px(r.position.x + x, r.position.y + y, col)


func _dry(cv, r: Rect2i, face: Color, mortar: Color, light: Color) -> void:
	cv.rect(r.position.x, r.position.y, r.size.x, r.size.y, mortar)
	var y := r.position.y
	var row := 0
	while y < r.end.y:
		var bh := 4 if row % 2 == 0 else 5
		var x := r.position.x - (3 if row % 2 == 1 else 0)
		while x < r.end.x:
			var bw := rng.randi_range(5, 9)
			var shade := face.darkened(rng.randf_range(0.0, 0.14))
			for yy in range(y, mini(y + bh - 1, r.end.y)):
				for xx in range(maxi(x, r.position.x), mini(x + bw - 1, r.end.x)):
					cv.px(xx, yy, shade if yy > y else light)
			x += bw
		y += bh
		row += 1


# ---------------------------------------------------------------- interiores

func _interiors() -> void:
	# Paredes: face alta ao norte, faixa escura (corte) nos lados e no sul.
	var plaster := Color("#c9a57a")
	var cut := Color("#4a3426")
	var cv = PC.new(16, 34)
	cv.rect(0, 0, 16, 6, cut)
	cv.rect(0, 5, 16, 1, Color("#6d4e38"))
	cv.rect(0, 6, 16, 28, plaster)
	cv.speckle(Rect2i(0, 6, 16, 28), [plaster.darkened(0.08), plaster.lightened(0.08)], 0.1, rng)
	cv.rect(0, 6, 16, 2, plaster.darkened(0.25))
	cv.rect(0, 28, 16, 6, Color("#a3805a"))
	cv.rect(0, 28, 16, 1, Color("#8b6a48"))
	_env(cv, "room_wall")
	cv = PC.new(16, 16)
	cv.rect(0, 0, 16, 16, cut)
	cv.speckle(Rect2i(0, 0, 16, 16), [cut.lightened(0.06), cut.darkened(0.12)], 0.12, rng)
	_env(cv, "room_side")
	cv.rect(0, 0, 16, 1, Color("#6d4e38"))
	_env(cv, "room_front")
	var hair := Color("#4a3a30")
	cv = PC.new(16, 34)
	cv.rect(0, 0, 16, 34, hair)
	for x in range(0, 16, 4):
		cv.rect(x, 0, 1, 34, hair.darkened(0.18))
		cv.rect(x + 2, 0, 1, 34, hair.lightened(0.07))
	cv.rect(0, 9, 16, 1, Color("#8e7a5a"))
	cv.rect(0, 10, 16, 1, Color("#6e5c40"))
	cv.rect(0, 24, 16, 1, Color("#8e7a5a"))
	cv.rect(0, 0, 16, 3, hair.darkened(0.35))
	_env(cv, "tent_wall")
	cv = PC.new(16, 16)
	cv.rect(0, 0, 16, 16, hair.darkened(0.3))
	for y in range(0, 16, 4):
		cv.rect(0, y, 16, 1, hair.darkened(0.42))
	_env(cv, "tent_side")
	cv.rect(0, 0, 16, 2, hair)
	_env(cv, "tent_front")
	cv = PC.new(8, 46)
	cv.rect(3, 1, 2, 43, Color("#8b6a44"))
	cv.rect(3, 1, 1, 43, Color("#a8845a"))
	cv.rect(2, 6, 4, 2, Color("#c2a878"))
	cv.outline(INK)
	cv.shadow(4, 44, 3, 1)
	_env(cv, "tent_pole")
	# Roda de oleiro baixa, com barro no centro
	cv = PC.new(24, 19)
	cv.ellipse(12, 13, 10, 4, Color("#6d4e38"))
	cv.ellipse(12, 11.5, 10, 4, Color("#a08a6a"))
	cv.ellipse(12, 11, 8.5, 3.2, Color("#b8a282"))
	cv.rect(9, 5, 7, 6, Color("#a8653c"))
	cv.ellipse(12, 5, 3.6, 1.5, Color("#c27d50"))
	cv.ellipse(12, 5, 2, 0.8, Color("#5e3520"))
	cv.outline(INK)
	cv.shadow(12, 16.5, 10, 1.2)
	_env(cv, "potter_wheel")
	cv = PC.new(20, 12)
	_stone(cv, 10, 7, 8.5, 4, Color("#a8653c"))
	_stone(cv, 6, 5, 3.5, 2.4, Color("#b87048"))
	cv.outline(INK)
	_env(cv, "clay_heap")
	# Prateleira de jarros
	cv = PC.new(36, 34)
	for y in [10, 21, 31]:
		cv.rect(1, y, 34, 2, Color("#795437"))
		cv.rect(1, y, 34, 1, Color("#97704d"))
	cv.rect(1, 2, 2, 31, Color("#5a3d27"))
	cv.rect(33, 2, 2, 31, Color("#5a3d27"))
	for v in [[8, 7], [16, 7], [26, 7], [9, 18], [20, 18], [28, 18], [8, 28], [17, 28], [27, 28]]:
		var c := Color("#c2956a") if (v[0] + v[1]) % 2 == 0 else Color("#a8794e")
		cv.ellipse(v[0], v[1], 3, 2.8, c)
		cv.rect(v[0] - 1, v[1] - 4, 3, 2, c.darkened(0.1))
		cv.px(v[0] - 1, v[1] - 1, c.lightened(0.25))
	cv.outline(INK)
	_env(cv, "shelf_pots")
	cv = PC.new(20, 13)
	for a in 9:
		var ang := TAU * a / 9.0
		_stone(cv, 10 + cos(ang) * 7.5, 7 + sin(ang) * 3.6, 2, 1.6, Color("#8a7962"))
	cv.ellipse(10, 7, 5.5, 2.4, Color("#3a2a22"))
	cv.line(6, 8, 13, 5, Color("#5a3d27"))
	cv.line(7, 5, 14, 8, Color("#795437"))
	cv.px(10, 6, Color("#e08a3a"))
	cv.px(9, 7, Color("#c8562d"))
	cv.px(11, 7, Color("#f2b84b"))
	cv.outline(INK)
	_env(cv, "hearth")
	cv = PC.new(40, 26)
	cv.rect(2, 2, 36, 22, Color("#9e4a32"))
	for y in [2, 8, 17, 23]:
		cv.rect(2, y, 36, 1, Color("#e2d6ba"))
	for x in range(4, 37, 4):
		cv.rect(x, 11, 2, 4, Color("#d9b98a"))
		cv.px(x + 2, 12, Color("#2f5d9e"))
	for y in range(3, 24, 2):
		cv.px(1, y, Color("#e2d6ba"))
		cv.px(38, y, Color("#e2d6ba"))
	_env(cv, "woven_rug")
	cv = PC.new(40, 28)
	for i in 2:
		var x := 2 + i * 19
		cv.rect(x, 4, 16, 21, Color("#a89070") if i == 0 else Color("#8a6a4a"))
		cv.rect(x, 4, 16, 6, Color("#e2d6ba"))
		cv.rect(x + 1, 11, 14, 13, Color("#6e7a84") if i == 0 else Color("#9e5a46"))
		cv.rect(x + 1, 15, 14, 1, Color("#d8ccb0"))
	cv.outline(INK)
	_env(cv, "sleep_mats")
	# Ferramentas penduradas
	cv = PC.new(22, 18)
	cv.rect(1, 2, 20, 1, Color("#5a3d27"))
	cv.rect(4, 3, 1, 9, Color("#8b6a44"))
	cv.rect(3, 10, 3, 4, Color("#a08a5e"))
	cv.line(10, 3, 10, 14, Color("#c2a878"))
	cv.ellipse(10, 14, 2, 1.6, Color("#c2a878"))
	cv.rect(16, 3, 1, 6, Color("#8b6a44"))
	cv.ellipse(16.5, 11, 3, 3, Color("#8b5a2b"))
	cv.outline(INK)
	_env(cv, "wall_tools")
	cv = PC.new(14, 14)
	cv.rect(2, 2, 10, 9, Color("#f4e4c1"))
	cv.rect(3, 3, 8, 7, Color("#fff3d0"))
	cv.rect(6, 2, 1, 9, Color("#795437"))
	cv.rect(1, 11, 12, 2, Color("#a3805a"))
	cv.outline(INK)
	_env(cv, "window_light")
	# Tear encostado, com pesos
	cv = PC.new(34, 35)
	cv.rect(3, 3, 28, 2, Color("#8b5a2b"))
	cv.rect(4, 3, 2, 30, Color("#795437"))
	cv.rect(28, 3, 2, 30, Color("#795437"))
	cv.rect(7, 5, 20, 12, Color("#d8ccb0"))
	for y in [7, 11, 15]:
		cv.rect(7, y, 20, 1, Color("#9e4a32"))
	for x in range(8, 27, 2):
		cv.rect(x, 17, 1, 10, Color("#efe8d6"))
	cv.rect(6, 19, 22, 1, Color("#a07a50"))
	for x in range(8, 27, 4):
		cv.rect(x, 27, 2, 3, Color("#a8794e"))
	cv.outline(INK)
	_env(cv, "stand_loom")
	cv = PC.new(26, 15)
	for b in [[7, "#efe8d6"], [19, "#b8734d"]]:
		cv.ellipse(b[0], 10, 5.5, 3.6, Color("#8e6a36"))
		cv.ellipse(b[0], 7, 5.5, 3.4, Color(String(b[1])))
		cv.ellipse_on_solid(b[0] - 1.5, 6, 2, 1.4, Color(String(b[1])).lightened(0.2))
	cv.outline(INK)
	cv.shadow(13, 13, 11, 1.1)
	_env(cv, "wool_baskets")


# ---------------------------------------------------------------- ícones

func _icons() -> void:
	# Farinha de cevada numa tigela
	var cv = PC.new(12, 12)
	cv.ellipse(6, 7.5, 5, 3.5, Color("#a8794e"))
	cv.ellipse(6, 5.5, 4.6, 2.2, Color("#e8d8b0"))
	cv.ellipse(5.5, 4.6, 2.8, 1.4, Color("#f6ead0"))
	cv.outline(INK)
	cv.save(ITEMS + "barley_flour.png")
	# Espinheiro cortado
	cv = PC.new(12, 12)
	for l in [[1, 9, 10, 3], [2, 4, 10, 9], [1, 6, 10, 6], [4, 10, 8, 1]]:
		cv.line(l[0], l[1], l[2], l[3], Color("#8e7a5e"))
	for p in [[3, 7], [6, 4], [8, 7], [5, 9]]:
		cv.px(p[0], p[1] - 1, Color("#c2a878"))
	cv.outline(INK)
	cv.save(ITEMS + "thorn_bundle.png")
	# Pedrinha do fundo do poço
	cv = PC.new(12, 12)
	cv.ellipse(6, 7, 3.8, 2.8, Color("#8fa3a6"))
	cv.ellipse(5.4, 6.2, 2.4, 1.5, Color("#c2d2d2"))
	cv.outline(INK)
	cv.save(ITEMS + "ari_pebble.png")
	# Peixe seco
	cv = PC.new(12, 12)
	cv.ellipse(5.5, 6, 4, 2.2, Color("#8a9aa0"))
	cv.ellipse(5, 5.6, 3, 1.3, Color("#b4c2c6"))
	cv.line(9, 6, 11, 4, Color("#8a9aa0"))
	cv.line(9, 6, 11, 8, Color("#8a9aa0"))
	cv.px(3, 5, INK)
	cv.outline(INK)
	cv.save(ITEMS + "dried_fish.png")
	# Fio de linho enrolado
	cv = PC.new(12, 12)
	cv.ellipse(6, 6, 4.5, 4.2, Color("#c8b890"))
	cv.ellipse(5.6, 5.6, 3.6, 3.3, Color("#e2d6ba"))
	cv.line(3, 7, 8, 3, Color("#a89870"))
	cv.line(4, 9, 9, 5, Color("#a89870"))
	cv.line(9, 8, 11, 11, Color("#e2d6ba"))
	cv.outline(INK)
	cv.save(ITEMS + "linen_thread.png")
