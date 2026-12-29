extends SceneTree
## Gera os mapas de interior da aldeia (casa de Ezer, casa do tear, tenda) a
## partir de SPECS: sala com parede alta ao norte, corte escuro nos lados e no
## sul, porta aberta no meio do lado sul e móveis.
## Uso (depois de generate_art, --import e build_regions, que cria os objetos):
##   godot --headless --path . --script res://tools/art_gen/build_interior.gd
##   godot --headless --path . --script res://tools/art_gen/build_interior.gd -- tent

const Spec = preload("res://tools/art_gen/art_spec.gd")
const TILESET := "res://assets/tilesets/lands_tileset.tres"
const ENV_SCENE := "res://scenes/environments/%s.tscn"
const PLAYER := "res://scenes/player/player.tscn"
const MAP_SCRIPT := "res://scripts/world/game_map.gd"
const T := 16

## walls: prefixo das peças "<prefixo>_wall" (face), "_side" e "_front".
## Móveis encostados na parede têm os pés perto de y = 50 (a parede acaba em 48).
const SPECS := {
	"ezer": {
		"out": "res://scenes/maps/canaan_ezer_house.tscn",
		"name": "CanaanEzerHouse",
		"region_id": "canaan_ezer_house",
		"w": 20, "h": 14, "walls": "room",
		"props": [
			["shelf_pots", Vector2(52, 55)], ["window_light", Vector2(124, 49)], ["wall_tools", Vector2(196, 49)],
			["shelf_pots", Vector2(268, 55)], ["clay_heap", Vector2(62, 118)], ["jar", Vector2(40, 96)], ["jar", Vector2(48, 102)],
			["woven_rug", Vector2(164, 132)], ["hearth", Vector2(228, 128)], ["basket", Vector2(258, 124)],
			["firewood", Vector2(268, 146)], ["sleep_mats", Vector2(272, 184)], ["storage_jars", Vector2(52, 178)],
		],
		"spawn": Vector2(160, 180),
	},
	"adina": {
		"out": "res://scenes/maps/canaan_adina_house.tscn",
		"name": "CanaanAdinaHouse",
		"region_id": "canaan_adina_house",
		"w": 20, "h": 13, "walls": "room",
		"props": [
			["window_light", Vector2(76, 49)], ["wall_tools", Vector2(152, 49)], ["window_light", Vector2(236, 49)],
			["wool_baskets", Vector2(148, 74)], ["pithos", Vector2(284, 62)], ["pithos", Vector2(268, 60)],
			["sacks", Vector2(284, 92)], ["woven_rug", Vector2(120, 124)], ["hearth", Vector2(228, 122)],
			["basket", Vector2(38, 128)], ["sleep_mats", Vector2(48, 172)], ["jar", Vector2(284, 160)], ["jar", Vector2(276, 166)],
		],
		"spawn": Vector2(160, 164),
	},
	"tent": {
		"out": "res://scenes/maps/canaan_tent.tscn",
		"name": "CanaanTent",
		"region_id": "canaan_tent",
		"w": 16, "h": 12, "walls": "tent",
		"props": [
			["tent_pole", Vector2(80, 98)], ["tent_pole", Vector2(176, 98)], ["woven_rug", Vector2(128, 104)],
			["sleep_mats", Vector2(212, 86)], ["skins_tripod", Vector2(40, 122)], ["basket", Vector2(212, 118)],
			["firewood", Vector2(206, 146)], ["jar", Vector2(46, 146)],
		],
		"spawn": Vector2(128, 140),
	},
}


func _initialize() -> void:
	if not ResourceLoader.exists(TILESET) or not ResourceLoader.exists(ENV_SCENE % "room_wall"):
		push_error("build_interior: faltam tiles ou paredes; rode generate_art, --import e build_regions primeiro")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var keys: Array = SPECS.keys() if args.is_empty() else []
	for a in args:
		var k := a.trim_prefix("--").to_lower()
		if SPECS.has(k):
			keys.append(k)
	if keys.is_empty():
		push_error("build_interior: use %s ou sem args (todos)" % ", ".join(SPECS.keys()))
		quit(1)
		return
	var ok := true
	for k in keys:
		if not _build(SPECS[k]):
			ok = false
	quit(0 if ok else 1)


func _build(spec: Dictionary) -> bool:
	var W: int = int(spec.w)
	var H: int = int(spec.h)
	var root := Node2D.new()
	root.name = String(spec.name)
	root.set_script(load(MAP_SCRIPT))
	root.set("region_id", String(spec.region_id))
	root.set("map_size_tiles", Vector2i(W, H))
	root.set("tile_size", T)

	var ground := _layer(root, "Ground", -20)
	var floors := _layer(root, "Floors", -19)
	var dirt := Spec.path_coords(15)
	var packed_earth := Spec.overlay_coords(Spec.LANDS_OVERLAY_FLOOR, 15)
	for y in H:
		for x in W:
			ground.set_cell(Vector2i(x, y), 0, dirt)
			floors.set_cell(Vector2i(x, y), Spec.LANDS_SOURCE, packed_earth)

	var world := Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	root.add_child(world)

	var pre := String(spec.walls)
	# Porta: duas casas no meio do lado sul.
	var door := int(W / 2.0) - 1
	for x in W:
		_prop(world, pre + "_side", Vector2(x * T + 8, T))
		if x > 0 and x < W - 1:
			_prop(world, pre + "_wall", Vector2(x * T + 8, 3 * T))
		if x != door and x != door + 1:
			_prop(world, pre + "_front", Vector2(x * T + 8, (H - 1) * T))
			_prop(world, pre + "_side", Vector2(x * T + 8, H * T))
	for y in range(1, H - 2):
		for x in [0, W - 1]:
			_prop(world, pre + "_side", Vector2(x * T + 8, (y + 1) * T))

	for p in spec.props:
		_prop(world, String(p[0]), p[1])

	var spawn_pos: Vector2 = spec.spawn
	var spawn := Marker2D.new()
	spawn.name = "PlayerSpawn"
	spawn.position = spawn_pos
	world.add_child(spawn)
	var player: Node = load(PLAYER).instantiate()
	player.name = "Player"
	player.position = spawn_pos
	world.add_child(player)

	var packed := PackedScene.new()
	for n in root.find_children("*", "", true, false):
		# Dentro de uma cena instanciada, o dono é a própria cena.
		if n.owner == null:
			n.owner = root
	packed.pack(root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/maps"))
	var out := String(spec.out)
	var err := ResourceSaver.save(packed, out)
	print("build_interior: %s (%s)" % [out, error_string(err) if err != OK else "ok"])
	root.free()
	return err == OK


func _layer(root: Node, layer_name: String, z: int) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.name = layer_name
	l.tile_set = load(TILESET)
	l.z_index = z
	root.add_child(l)
	return l


func _prop(world: Node, id: String, pos: Vector2) -> void:
	var scene := id
	# Objeto com fala da aldeia embutida: usa a cópia sem interação, se houver.
	if ResourceLoader.exists(ENV_SCENE % (id + "_plain")):
		scene = id + "_plain"
	if not ResourceLoader.exists(ENV_SCENE % scene):
		push_error("build_interior: objeto inexistente %s" % id)
		return
	var n: Node2D = load(ENV_SCENE % scene).instantiate()
	n.position = pos
	world.add_child(n)
