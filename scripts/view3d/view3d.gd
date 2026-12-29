class_name View3D
extends Node3D
## Apresentação 3D de uma região. O mapa 2D continua rodando escondido e é ele
## quem manda (colisão, missões, rotinas, interação, save); esta camada espelha
## posições e estados com 16 px = 1 m. Região sem cenário 3D fica no 2D.

signal changed(on: bool)

const PX := 16.0
## Região -> pasta em assets/3d.
const REGIONS := {"canaan_village": "village", "caravan_road": "road", "dothan": "dothan", "hill_path": "ridge",
	"canaan_tent": "tent_in", "canaan_ezer_house": "ezer_in", "canaan_adina_house": "adina_in",
	"bethlehem_hills": "hills", "bethlehem_fields": "fields", "bethlehem_night": "night", "galilee_shore": "shore",
	"sea_camp": "sea", "sin_desert": "desert", "egypt_house": "egypt", "egypt_granaries": "granaries"}
const FLAT_NOTICE := "Este lugar ainda não tem versão 3D: aqui o jogo segue em 2D."
## Passo humano (m/s x 16): no 2D os valores são de RPG visto de cima.
const WALK := 34.0
const RUN := 84.0
const PROPS := ["res://assets/3d/props/props.glb", "res://assets/3d/props/props2.glb", "res://assets/3d/props/scene.glb"]
## Luz por estado da região ("lighting") -> hora do dia que ela pede ao céu 3D.
const LIGHT_AT := {"night": 0.88, "dusk": 0.66, "dawn": 0.05, "afternoon": 0.44}
## Objeto do mapa -> malha solta de props.glb.
const PROP_MESH := {"water_trough": "trough", "water_trough_full": "trough", "boundary_stone": "boundary_stone", "firepit": "ashes", "sacks": "sacks", "jar": "jar", "cairn": "cairn", "cistern": "cistern", "rock_big": "rock",
	"rock_small": "rock_small", "spring_rocks": "spring", "lookout_rock": "lookout",
	"potter_wheel": "potter_table"}
## Objetos de props2.glb que têm no 3D o mesmo nome do 2D.
const SAME_NAME := ["beast_tracks", "brush_gap", "sling_stones", "clay_shard", "sheaf", "sickle", "pithos", "grain_heap", "village_gate", "cloak_bed",
	"oil_lamp_niche", "kneading_bundle", "cloth_shelter", "reeds", "manna_patch", "omer_vessels", "egypt_oven", "flax_bundles", "floor_loom", "garden_pool",
	"granary_silos", "scribe_table", "shaduf", "storage_jars", "empty_baskets", "sack_pile", "stand_loom", "saddle_quern", "thorn_bush",
	"firepit_out", "branch_shelter", "journal"]
const ITEM_MESH := {"clay_jar": "jar", "wool_tuft": "wool", "almonds": "almonds", "plant_fiber": "fiber", "dry_wood": "wood", "flint_stone": "flint", "wild_herbs": "herbs",
	"thorn_bundle": "thorn_bundle", "brushwood": "thorn_bundle", "barley_sheaf": "barley_sheaf", "corner_sheaf": "barley_sheaf", "dried_fish": "dried_fish", "linen_thread": "linen_thread",
	"sea_shell": "sea_shell", "dates": "dates", "rope": "rope", "papyrus_stalks": "papyrus_stalks", "barley_sack": "sack"}
## Meia largura, profundidade e altura do que tapa a câmera e, nas casas, do que
## também precisa de colisão atrás (no 2D o telhado era só desenho).
const SOLID := {
	"house_small": {"half": 2.4, "depth": 4.2, "height": 2.9, "wall": 1.625},
	"house_wide": {"half": 3.2, "depth": 4.4, "height": 2.9, "wall": 1.625},
	"tent": {"half": 2.6, "depth": 2.9, "height": 2.2},
	"tent_plain": {"half": 2.6, "depth": 2.9, "height": 2.2},
	"stall_produce": {"half": 1.5, "depth": 1.7, "height": 2.35},
	"stall_textiles": {"half": 1.5, "depth": 1.7, "height": 2.35},
	"branch_shelter": {"half": 1.4, "depth": 1.7, "height": 2.2},
	"rock_shelter": {"half": 2.5, "depth": 3.3, "height": 3.2},
	"rock_crest": {"half": 1.5, "depth": 1.3, "height": 1.3, "wall": 1.3},
	"house_pillar": {"half": 2.3, "depth": 3.2, "height": 2.9, "wall": 1.6},
	"house_courtyard": {"half": 2.4, "depth": 3.0, "height": 2.9, "wall": 1.6},
	"basalt_house": {"half": 2.2, "depth": 3.2, "height": 2.6, "wall": 1.6},
	"mudbrick_house": {"half": 2.35, "depth": 3.4, "height": 3.2, "wall": 1.6},
	"prison_house": {"half": 2.65, "depth": 4.4, "height": 3.7, "wall": 1.6},
	"house_portico": {"half": 5.7, "depth": 6.0, "height": 4.0, "wall": 1.6},
	"house_on_rock": {"half": 3.6, "depth": 3.6, "height": 3.9, "wall": 1.6},
	"granary_silos": {"half": 2.3, "depth": 2.2, "height": 3.1, "wall": 1.6},
	"tent_worn": {"half": 2.6, "depth": 2.9, "height": 2.2},
	"cloth_shelter": {"half": 1.6, "depth": 2.0, "height": 1.7},
	"cave_mouth": {"half": 2.5, "depth": 3.3, "height": 3.2, "wall": 2.4},
	"village_gate": {"half": 1.7, "depth": 0.6, "height": 2.7},
}
## O corpo 3D destes passa da colisão do 2D: área fechada em metros, a partir do ponto do objeto (a frente já desconta o corpo de quem anda).
const BASE := {"well": Rect2(-0.95, -1.25, 1.9, 1.68), "boat_beached": Rect2(-2.2, -1.45, 4.4, 1.83), "granary_silos": Rect2(-2.3, -2.2, 4.6, 2.44)}
const SYNC_EVERY := 0.3
## Moradores que andam de cajado também no 2D.
const STAFF := ["naama", "keren", "hadar", "gadi"]
## Grupo que representa a multidão: (x, z, giro em graus, quem) de cada pessoa.
const CROWDS := {
	"crowd_group_a": [[-1.2, -0.1, 40, 0], [-0.35, -0.75, 10, 1], [0.45, 0.0, -50, 3], [1.25, -0.5, -80, 1], [0.05, 0.35, 170, 2]],
	"crowd_group_b": [[-0.95, -0.2, 70, 3], [0.0, -0.7, 0, 0], [0.9, -0.1, -70, 1], [0.35, 0.45, -150, 2]],
}


## Quem está no cenário só como figurante: o corpo 3D precisa de um lugar no mapa.
class Extra extends Node2D:
	var _facing := Vector2.DOWN


static var current: View3D

var map: GameMap
var player: Player
var scene: RegionScene3D
var sky: SkyLight3D
var rig: CameraRig3D
var fx: Effects3D
var overlay: Overlay3D
var trough: Trough3D
var hands: Hands3D
var _told := {}
var traveler: Actor3D
var actors: Array[Actor3D] = []
var active := false
## Tempo e hora forçados por ferramentas de foto e medição ("" / -1 = o jogo manda).
var force_weather := ""
var force_progress := -1.0
var _props := {}
var _prop_meshes := {}
var _glints: Array[Vector3] = []
var _sync_left := 0.0
var _saved := {}
var _bodies: Array[Node] = []
## Cena dirigida em andamento (null = nenhuma) e a cor de luz que ela pediu.
var stage: Stage3D
var _grade := Color.WHITE
var sea := Sea3D.new()
## SceneActor de barco -> malha; e o corredor aberto no mar, quando a cena o pede.
var _boats := {}
var _walls: Seawall3D
var lens: Lens3D
var _wired := {}
var _said: Label
var _extras: Array[Extra] = []


static func available(region_id: String) -> bool:
	return REGIONS.has(region_id) and RegionScene3D.exists_for(REGIONS[region_id])


func _ready() -> void:
	name = "View3D"
	current = self
	process_physics_priority = 20
	process_priority = 20
	Graphics3D.load_config()


func _exit_tree() -> void:
	detach()
	if current == self:
		current = null


## Monta o cenário da região do mapa. false = esta região (ou esta configuração) é 2D.
func attach(m: GameMap) -> bool:
	detach()
	map = m
	if not Graphics3D.active():
		return false
	if not available(m.region_id):
		_tell_flat(m)
		return false
	player = get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return false
	scene = RegionScene3D.new()
	add_child(scene)
	if not scene.build(REGIONS[m.region_id]):
		push_warning("View3D: cenário 3D de %s não carregou; usando o mapa 2D" % m.region_id)
		scene.free()
		scene = null
		return false
	sky = SkyLight3D.new()
	sky.interior = scene.interior
	sky.tent = scene.tent
	add_child(sky)
	rig = CameraRig3D.new()
	rig.scene = scene
	add_child(rig)
	fx = Effects3D.new()
	add_child(fx)
	fx.setup(scene, m.living.life if m.living else null)
	overlay = Overlay3D.new()
	overlay.view = self
	overlay.cam = rig
	add_child(overlay)
	lens = Lens3D.new()
	add_child(lens)
	_load_props()
	_read_solids()
	if m.living:
		m.living.rebuild_nav()
	traveler = Actor3D.new()
	add_child(traveler)
	traveler.setup("traveler", player, scene)
	_on_look()
	traveler.stepped.connect(_on_step)
	actors.append(traveler)
	hands = Hands3D.new()
	add_child(hands)
	hands.setup(self)
	Market.changed.connect(_on_look)
	GameState.state_replaced.connect(_on_look)
	GameState.flag_changed.connect(_on_flag)
	player.detector.focus_changed.connect(_on_focus)
	active = true
	_take_over(true)
	apply_quality()
	_sync()
	sky.update_sky(_progress(), _weather(), 0.0, true)
	rig.current = true
	rig.snap_to(traveler.position)
	scene.update_view(rig, true)
	get_tree().call_group("hud", "set_view_hint", true)
	changed.emit(true)
	return true


## Quem joga em 3D e entra num lugar que ainda só existe em 2D precisa saber o porquê.
func _tell_flat(m: GameMap) -> void:
	if m.region_id == "" or _told.has(m.region_id):
		return
	await get_tree().create_timer(1.2).timeout
	if map == m and not active and is_inside_tree():
		_told[m.region_id] = true
		get_tree().call_group("hud", "show_toast", FLAT_NOTICE)


func detach() -> void:
	if not active:
		return
	end_scene()
	active = false
	Market.changed.disconnect(_on_look)
	GameState.state_replaced.disconnect(_on_look)
	GameState.flag_changed.disconnect(_on_flag)
	if is_instance_valid(player) and player.detector.focus_changed.is_connected(_on_focus):
		player.detector.focus_changed.disconnect(_on_focus)
	if is_instance_valid(map):
		_take_over(false)
	for b in _bodies:
		if is_instance_valid(b):
			b.queue_free()
	_bodies.clear()
	if is_instance_valid(map) and map.living:
		map.living.rebuild_nav.call_deferred()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	actors.clear()
	_props.clear()
	_extras.clear()
	trough = null
	hands = null
	_wired.clear()
	traveler = null
	scene = null
	Portraits3D.clear()
	if is_inside_tree():
		get_tree().call_group("hud", "set_view_hint", false)
	changed.emit(false)


## Liga ou desliga conforme a opção gráfica, sem trocar de região.
func refresh_mode() -> void:
	if not is_instance_valid(map):
		return
	if active and not Graphics3D.active():
		detach()
	elif not active and Graphics3D.active():
		attach(map)
	elif active:
		apply_quality()


## Cena dirigida: o SceneDirector toca no mapa 2D escondido e o 3D mostra.
func begin_scene(director: SceneDirector) -> void:
	if not active or stage != null:
		return
	stage = Stage3D.new()
	stage.begin(director, map)
	director.caption_lift = lens.lift()
	overlay.visible = false
	director.camera_cut.connect(rig.cut)


func end_scene() -> void:
	if stage == null:
		return
	if is_instance_valid(stage.director):
		stage.director.caption_lift = 0.0
	if is_instance_valid(stage.director) and stage.director.camera_cut.is_connected(rig.cut):
		stage.director.camera_cut.disconnect(rig.cut)
	stage = null
	_tick_stage()
	rig.stage_zoom = 0.0
	overlay.visible = true
	_sync_left = 0.0


func apply_quality() -> void:
	if not active:
		return
	Graphics3D.apply_quality(get_viewport(), scene, sky)
	get_window().content_scale_size = Graphics3D.ui_base()
	rig.far = Graphics3D.far_plane()
	fx.density = clampf(Graphics3D.vegetation, 0.4, 1.0)
	fx.shafts = not Graphics3D.one_pass()
	scene.update_view(rig, true)


## Esconde o desenho 2D e ajusta passo e escala da interface; off devolve tudo.
func _take_over(on: bool) -> void:
	var win := get_window()
	if on:
		_saved = {"walk": player.walk_speed, "run": player.run_speed, "accel": player.acceleration, "friction": player.friction,
			"step": player.step_min_speed, "contact": player.sprite.contact_frames.duplicate(),
			"stretch": win.content_scale_stretch, "aspect": win.content_scale_aspect, "size": win.content_scale_size}
		player.walk_speed = WALK
		player.run_speed = RUN
		player.acceleration = 210.0
		player.friction = 300.0
		player.step_min_speed = 8.0
		# o passo passa a vir do pé do modelo 3D
		player.sprite.contact_frames.clear()
		win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		win.content_scale_size = Graphics3D.ui_base()
		_smooth_font(true)
	elif not _saved.is_empty():
		if is_instance_valid(player):
			player.walk_speed = _saved.walk
			player.run_speed = _saved.run
			player.acceleration = _saved.accel
			player.friction = _saved.friction
			player.step_min_speed = _saved.step
			player.sprite.contact_frames.assign(_saved.contact)
			player.input_yaw = 0.0
			player.facing_locked = false
		_smooth_font(false)
		win.content_scale_stretch = _saved.stretch
		win.content_scale_aspect = _saved.aspect
		win.content_scale_size = _saved.size
		_saved = {}
	map.visible = not on
	if map.living and map.living.fx:
		map.living.fx.visible = not on
		map.living.fx.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## No 3D a interface usa a fonte de leitura, suavizada: a pixelada destoa da cena.
func _smooth_font(on: bool) -> void:
	var vp := get_viewport()
	if on and not _saved.has("filter"):
		_saved["filter"] = vp.canvas_item_default_texture_filter
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	elif not on and _saved.has("filter"):
		vp.canvas_item_default_texture_filter = _saved.filter
	var theme := ThemeDB.get_project_theme()
	if theme == null:
		return
	if on and not _saved.has("font"):
		_saved["font"] = theme.default_font
		var bold := FontVariation.new()
		bold.base_font = load(UiStyle.READING_FONT)
		bold.variation_opentype = {"wght": 560}
		theme.default_font = bold
	elif not on and _saved.has("font"):
		theme.default_font = _saved.font


static func to_3d(p: Vector2, region: RegionScene3D) -> Vector3:
	var x := p.x / PX
	var z := p.y / PX
	return Vector3(x, region.height_at(x, z) if region else 0.0, z)


## Alguém no ponto 2D está no quadro da câmera? (rotinas que só trocam de lugar fora da vista)
func sees(p: Vector2) -> bool:
	return active and rig.is_position_in_frustum(to_3d(p, scene) + Vector3(0, 1, 0))


# --- Estado do mapa -> cena -------------------------------------------------------

func _progress() -> float:
	if force_progress >= 0.0:
		return force_progress
	var rule := map.lighting_rule()
	return float(LIGHT_AT[rule]) if LIGHT_AT.has(rule) else WorldClock.day_progress()


func _weather() -> String:
	if force_weather != "":
		return force_weather
	if stage and stage.weather() != "" and not scene.interior:
		return stage.weather()
	return Weather.CLEAR if map.lighting_locked or scene.interior else Weather.current()


func _load_props() -> void:
	if not _prop_meshes.is_empty():
		return
	for path: String in PROPS:
		var root: Node = (load(path) as PackedScene).instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mesh := (n as MeshInstance3D).mesh
			Materials3D.apply(mesh)
			_prop_meshes[String(n.name)] = mesh
		root.free()


func _read_solids() -> void:
	rig.blockers.clear()
	rig.low_walls.clear()
	var world := map.get_node_or_null("World")
	if world == null:
		return
	for n in world.get_children():
		if not (n is StaticBody2D) or n.scene_file_path == "":
			continue
		var id: String = n.scene_file_path.get_file().get_basename()
		var p := to_3d((n as Node2D).global_position, scene)
		if id in ["firepit", "firepit_out", "bread_stone_fire", "hearth"]:
			fx.add_fire(p, scene.interior, id.begins_with("firepit"))
		elif id in ["oven", "oven_plain"]:
			fx.add_oven(p + Vector3(0, 0, -0.45))
		elif id == "window_light" and scene.interior:
			# o vão está na parede do fundo (bl_room.py: z0 = 2,96)
			fx.windows.append(Vector3(p.x, 1.9, 2.98))
		elif CROWDS.has(id):
			_add_crowd(id, n as Node2D, n)
		if id.begins_with("mudbrick_wall"):
			_low_wall(p, id.ends_with("_h"))
		if BASE.has(id):
			_block(n as Node2D, BASE[id])
		if not SOLID.has(id):
			continue
		var s: Dictionary = SOLID[id]
		rig.blockers.append(AABB(Vector3(p.x - s.half, p.y - 0.5, p.z - s.depth), Vector3(s.half * 2.0, s.height + 0.5, s.depth)))
		if s.has("wall"):
			_add_wall(n as Node2D, s)


## O 2D tem um muro por metro: trechos vizinhos viram uma caixa só para a câmera.
func _low_wall(p: Vector3, along_x: bool) -> void:
	var box := AABB(Vector3(p.x - 0.55, p.y - 0.5, p.z - 0.55), Vector3(1.1, 3.05, 0.6)) if along_x else AABB(Vector3(p.x - 0.3, p.y - 0.5, p.z - 1.05), Vector3(0.6, 3.05, 1.1))
	for i in rig.low_walls.size():
		var b := rig.low_walls[i]
		var same := absf(b.position.z - box.position.z) < 0.05 and is_equal_approx(b.size.z, box.size.z) if along_x else absf(b.position.x - box.position.x) < 0.05 and is_equal_approx(b.size.x, box.size.x)
		if same and b.intersects(box):
			rig.low_walls[i] = b.merge(box)
			return
	rig.low_walls.append(box)


## Multidão: cada figurante é um corpo 3D parado, preso ao grupo do mapa 2D.
func _add_crowd(id: String, at: Node2D, owner_node: Node) -> void:
	for c: Array in CROWDS[id]:
		var e := Extra.new()
		e.position = Vector2(c[0], c[1]) * PX
		e._facing = Vector2.DOWN.rotated(-deg_to_rad(float(c[2])))
		e.set_meta("who", "crowd_%d" % c[3])
		owner_node.add_child(e)
		if owner_node != at:
			e.global_position = at.global_position + e.position
		_extras.append(e)


## Fundo e lados das casas: no 2D só a faixa da frente tinha colisão.
func _add_wall(house: Node2D, s: Dictionary) -> void:
	_block(house, Rect2(-s.half, -s.depth, s.half * 2.0, s.depth - 0.25))


func _block(house: Node2D, area: Rect2) -> void:
	var body := StaticBody2D.new()
	body.name = "View3DWall"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = area.size * PX
	cs.shape = shape
	cs.position = area.get_center() * PX
	body.add_child(cs)
	body.position = house.position
	house.get_parent().add_child(body)
	_bodies.append(body)


## Quem e o que existe agora: moradores, rebanhos, animal de carga, objetos e itens.
func _sync() -> void:
	var seen := {}
	for n in get_tree().get_nodes_in_group("npc"):
		var npc := n as NPC
		if npc and map.is_ancestor_of(npc):
			seen[npc] = Actor3D.model_for(npc.character_id)
	for h in get_tree().get_nodes_in_group("herd"):
		if map.is_ancestor_of(h):
			for s in (h as Herd).sheep:
				seen[s] = Actor3D.model_for(String((h as Herd).def.get("character", "sheep")))
	for c in get_tree().get_nodes_in_group("gear_companion"):
		if map.is_ancestor_of(c):
			seen[c] = "donkey"
	_extras = _extras.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not (e as Node).is_queued_for_deletion())
	for e in _extras:
		seen[e] = Actor3D.model_for(String(e.get_meta("who")))
	var cast: Dictionary = stage.bodies if stage else {}
	for n: Variant in cast:
		if is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			seen[n] = cast[n].model
	for i in range(actors.size() - 1, 0, -1):
		if not is_instance_valid(actors[i].source) or not seen.has(actors[i].source):
			actors[i].queue_free()
			actors.remove_at(i)
		else:
			seen.erase(actors[i].source)
	for node: Node2D in seen:
		if seen[node] == "":
			_warn_missing("personagem", String(node.get("character_id") if node is NPC else node.name))
			continue
		var a := Actor3D.new()
		add_child(a)
		a.setup(seen[node], node, scene, _who(node))
		if cast.has(node):
			var c: Dictionary = cast[node]
			a.resize(c.scale)
			if c.dark:
				a.darken()
			if c.staff:
				a.give_staff(_prop_meshes.staff)
		elif _who(node) in STAFF:
			a.give_staff(_prop_meshes.staff)
		if a.animal:
			a.stepped.connect(_on_hoof.bind(a))
		actors.append(a)
	_sync_props()


## Personagem do jogo por trás de um nó do mapa.
func _who(node: Node2D) -> String:
	if node is NPC:
		return (node as NPC).character_id
	if stage and stage.bodies.has(node):
		return stage.bodies[node].who
	return String(node.get_meta("who", ""))


func _sync_props() -> void:
	var keep := {}
	_glints.clear()
	for s: Dictionary in map._spawn_defs():
		var d: Dictionary = s.def
		if s.kind == "npcs":
			continue
		var node := map.find_object({"examinables": "examinable", "pickups": "pickup"}.get(s.kind, ""), String(d.id)) if s.kind != "decor" else map._conditional.get("decor:" + String(d.id)) as Node2D
		if node == null or not is_instance_valid(node):
			continue
		var key := "%s:%s" % [s.kind, d.id]
		var mesh_id := String(ITEM_MESH.get(String(d.get("item", "")), "")) if s.kind == "pickups" else String(PROP_MESH.get(String(d.get("prop", "")), ""))
		var prop := String(d.get("prop", ""))
		if s.kind != "pickups" and mesh_id == "" and prop in SAME_NAME:
			mesh_id = prop
		if CROWDS.has(prop):
			if not node.has_meta("crowd"):
				node.set_meta("crowd", true)
				_add_crowd(prop, node, node)
			continue
		if mesh_id == "":
			if d.has("item") or d.has("prop"):
				_warn_missing("objeto", String(d.get("item", d.get("prop", ""))))
			continue
		if mesh_id == "trough":
			# vazio e cheio são dois objetos no 2D; aqui é um só, com a água subindo
			key = "trough"
		keep[key] = true
		var at := to_3d(node.global_position, scene)
		if s.kind == "pickups":
			_glints.append(at + Vector3(0, 0.22, 0))
		if not _props.has(key):
			if mesh_id == "trough":
				trough = Trough3D.new()
				trough.name = "Trough"
				trough.position = at
				add_child(trough)
				trough.setup(_prop_meshes.trough, _prop_meshes.jar)
				_props[key] = trough
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Prop_" + String(d.id)
			mi.mesh = _prop_meshes.get(mesh_id)
			mi.position = at
			mi.rotation.y = fposmod(float(hash(key)) * 0.001, TAU) if s.kind == "pickups" else 0.0
			add_child(mi)
			if mesh_id == "spring":
				mi.add_child(Spring3D.new())
			elif mesh_id == "firepit_out":
				fx.add_fire(at, false, true)
				mi.tree_exiting.connect(_put_out.bind(at))
			elif mesh_id == "garden_pool":
				mi.add_child(_pool_water())
			_props[key] = mi
	if trough:
		# partida carregada: sem encenação, só o nível certo
		trough.refresh(null)
	for key in _props.keys():
		if not keep.has(key):
			(_props[key] as Node).queue_free()
			_props.erase(key)


func _put_out(at: Vector3) -> void:
	if is_instance_valid(fx):
		fx.remove_fire(at)


## Água do tanque do jardim (borda em bl_props2.garden_pool).
func _pool_water() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(4.9, 2.75)
	m.mesh = q
	m.position.y = 0.09
	var w := Materials3D.small_water()
	w.set_shader_parameter("level", 0.8)
	w.set_shader_parameter("stir", 0.0)
	m.material_override = w
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


var _warned := {}


func _warn_missing(kind: String, id: String) -> void:
	if not _warned.has(id):
		_warned[id] = true
		push_warning("View3D: %s sem modelo 3D: %s" % [kind, id])


# --- Quadro -------------------------------------------------------------------------

## Em primeira pessoa quem manda na direção (e no que se pode tocar) é o olhar.
func _physics_process(_delta: float) -> void:
	if not active or not is_instance_valid(player):
		return
	player.facing_locked = CameraRig3D.first_person() and stage == null
	if player.facing_locked and not player.is_blocked():
		player.face(rig.heading())


func _process(delta: float) -> void:
	if not active or not is_instance_valid(map) or not is_instance_valid(player):
		return
	_sync_left -= delta
	if stage and stage.refresh():
		_sync_left = 0.0
	if _sync_left <= 0.0:
		_sync_left = SYNC_EVERY
		_sync()
	traveler.visible = player.visible
	traveler.tick(delta, 1)
	var pan := _pan_point()
	rig.stage_zoom = stage.zoom(player) if stage else 0.0
	# as copas abrem para o que a cena mostra, não para o viajante
	RenderingServer.global_shader_parameter_set("v3_player", pan if rig.stage_zoom > 0.0 and pan.is_finite() else traveler.position)
	var partner := _partner()
	var vel := Vector3(player.velocity.x, 0, player.velocity.y) / PX
	rig.enabled = not player.is_blocked()
	rig.gait = traveler.gait_phase()
	rig.pace = traveler.speed
	if partner:
		rig.partner_eyes = partner.top().y - partner.position.y - 0.26
	rig.follow(traveler.position, vel, partner.position if partner else Vector3.INF, pan, delta)
	player.input_yaw = -rig.yaw
	# em primeira pessoa o corpo some do quadro, mas a sombra dele continua no chão
	var inside := rig.first_amount() > 0.55
	traveler.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if inside else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	traveler.mesh.visible = not inside or sky.casts()
	overlay.aim = inside and rig.enabled
	_tick_actors(delta, partner)
	_grade = stage.grade() if stage else _grade.lerp(Color.WHITE, 1.0 - exp(-delta * 3.0))
	sky.set_grade(_grade)
	sky.set_opening(12.0 if rig.stage_zoom > 0.0 else 0.0)
	sky.update_sky(_progress(), _weather(), delta)
	scene.update_view(rig)
	if is_finite(scene.water_level):
		sea.advance(delta, sky.wind_strength(), stage.storm() if stage else 0.0)
	fx.scene_dust.clear()
	if stage:
		fx.scene_dust.assign(stage.dust())
	fx.update(delta, _weather(), sky.night_amount, sky.wind_strength(), actors, sky.casts(), _progress(), sky.wetness(), traveler.position if rig.stage_zoom <= 0.0 or not pan.is_finite() else pan)
	_tick_stage()
	lens.tick(stage != null, delta)
	fx.update_shafts(delta, sky.shaft_amount(), SkyLight3D.sun_dir(SkyLight3D.PHASES[sky.phase_weight.max_axis_index()]), rig.global_position, _progress())
	_update_overlay(delta)


## O que só existe nas cenas: clarões, coluna, codornizes, barcos e o mar aberto.
func _tick_stage() -> void:
	var glows: Array[Dictionary] = []
	var pillars: Array[Dictionary] = []
	var coveys: Array[SceneActor] = []
	var afloat: Array[SceneActor] = []
	if stage:
		glows = stage.glows(scene)
		pillars = stage.pillars(scene)
		coveys = stage.of_kind("quail")
		afloat = stage.of_kind("boat")
	fx.update_stage(glows, pillars, coveys)
	rig.stage_lean = stage.lean(rig._focus, pillars) if stage else 0.0
	rig.stage_up = stage.tall(rig._focus, glows, pillars) if stage else 0.0
	for k: Variant in _boats.keys():
		if not is_instance_valid(k) or not k in afloat:
			(_boats[k] as Node).queue_free()
			_boats.erase(k)
	for a in afloat:
		if not _boats.has(a):
			var m := MeshInstance3D.new()
			m.name = "Boat"
			m.mesh = _prop_meshes["boat_bare" if a.sprite_id.contains("bare") else "boat_sail"]
			m.scale = Vector3.ONE * 0.82
			add_child(m)
			_boats[a] = m
		var boat: MeshInstance3D = _boats[a]
		var x := a.position.x / PX
		var z := a.position.y / PX
		# no raso a onda morre, como no shader da água
		var k := smoothstep(0.25, 1.4, scene.water_level - scene.height_at(x, z))
		# o casco assenta no plano de quatro pontos da onda e sobe com a crista que sobrar,
		# senão a água apareceria por dentro dele
		var f := Vector2(a.facing.x, a.facing.y).normalized()
		var r := Vector2(-f.y, f.x)
		var here := Vector2(x, z)
		var bow := sea.height(here.x + f.x * 1.8, here.y + f.y * 1.8) * k
		var stern := sea.height(here.x - f.x * 1.8, here.y - f.y * 1.8) * k
		var port := sea.height(here.x + r.x * 0.65, here.y + r.y * 0.65) * k
		var starboard := sea.height(here.x - r.x * 0.65, here.y - r.y * 0.65) * k
		var level := (bow + stern + port + starboard) * 0.25
		var crest := maxf(sea.height(x, z) * k, maxf((bow + stern) * 0.5, (port + starboard) * 0.5)) - level
		var s := f * (bow - stern) / 3.6 + r * (port - starboard) / 1.3
		var up := Vector3(-s.x, 1.0, -s.y).normalized()
		var ahead := Vector3(f.x, 0, f.y)
		var right := up.cross(ahead).normalized()
		boat.global_transform = Transform3D(Basis(right, up, right.cross(up)).scaled(Vector3.ONE * 0.82), Vector3(x, scene.water_level + level + crest + sea.amount * 0.22 * k, z))
	var open := stage.walls() if stage else null
	if open and _walls == null and is_finite(scene.water_level):
		_walls = Seawall3D.new()
		add_child(_walls)
		_walls.setup(open, scene)
	elif open == null and _walls:
		_walls.close()
		_walls = null
	elif _walls:
		_walls.tick()


func _tick_actors(delta: float, partner: Actor3D) -> void:
	var eye := rig.global_position
	# acampamento cheio: só quem está perto faz sombra dinâmica
	var shade := 26.0 if actors.size() < 18 else 15.0
	for a in actors:
		if a != traveler:
			var src := a.source
			a.visible = is_instance_valid(src) and src.visible
			if not a.visible:
				continue
			var d := eye.distance_to(a.position)
			var in_view := d < 6.0 or rig.is_position_in_frustum(a.position + Vector3(0, 0.9, 0))
			a.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			a.talking = a == partner
			var near := a.position.distance_to(traveler.position) < 3.6
			a.look_at_point = traveler.position + Vector3(0, 1.5, 0) if near and not a.animal else Vector3.INF
			a.tick(delta, 0 if not in_view else (1 if d < 16.0 else (2 if d < 30.0 else 4)))
		if not sky.casts():
			a.material.set_shader_parameter("sun_here", scene.sun_at(a.position.x, a.position.z, sky.phase_weight))
		else:
			a.material.set_shader_parameter("sun_here", 1.0)
		a.material.set_shader_parameter("foot", a.position.y)
	traveler.look_at_point = Vector3.INF
	if partner:
		traveler.look_at_point = partner.position + Vector3(0, 0.8 if partner.animal else 1.5, 0)
	elif player.detector.focused and is_instance_valid(player.detector.focused):
		traveler.look_at_point = to_3d(player.detector.focused.global_position, scene) + Vector3(0, 0.9, 0)


func _partner() -> Actor3D:
	if not DialogueManager.is_active():
		return null
	for a in actors:
		if is_instance_valid(a.source) and a.source is NPC and (a.source as NPC).is_talking():
			return a
	return null


## Abertura guiada: segue o ponto que a câmera 2D da cena está mostrando.
func _pan_point() -> Vector3:
	var c := get_viewport().get_camera_2d()
	if c == null or c == player.camera or not map.is_ancestor_of(c):
		return Vector3.INF
	return to_3d(c.global_position, scene)


func _update_overlay(delta: float) -> void:
	var at := Vector3.INF
	var text := ""
	var f := player.detector.focused
	if f != null and is_instance_valid(f) and not player.is_blocked():
		text = f.get_prompt()
		at = _above(f)
	var marks: Array[Dictionary] = []
	var guide := map.get_node_or_null("ObjectiveGuide") as ObjectiveGuide
	if guide and guide.is_showing():
		for it in guide.targets():
			if is_instance_valid(it) and it != f:
				var p := _above(it)
				marks.append({"at": p, "dist": p.distance_to(traveler.position)})
		for n in guide.points():
			if is_instance_valid(n):
				var p := to_3d(n.global_position, scene) + Vector3(0, 1.6, 0)
				marks.append({"at": p, "dist": p.distance_to(traveler.position)})
	var glints: Array[Vector3] = []
	if not player.is_blocked():
		for g in _glints:
			if g.distance_to(traveler.position) < 11.0:
				glints.append(g)
	var said := ""
	var said_at := Vector3.INF
	var said_a := 0.0
	var b: Node2D = map.living._balloon if map.living and is_instance_valid(map.living._balloon) else null
	if b:
		var who := actor_of(b.get_parent())
		if who and who.position.distance_to(traveler.position) < 14.0:
			_said = b.find_children("*", "Label", true, false)[0]
			said = _said.text
			said_at = who.top() + Vector3(0, 0.12, 0)
			said_a = b.modulate.a
	overlay.body_top = traveler.top()
	overlay.body_feet = traveler.position
	overlay.refresh(delta, at, text, marks, glints, said_at, said, said_a)


func actor_of(node: Node) -> Actor3D:
	for a in actors:
		if a.source == node:
			return a
	return null


## Ponto do aviso: acima da cabeça de quem é gente, ou da peça no chão.
func _above(it: Interactable) -> Vector3:
	var a := actor_of(it.get_parent())
	if a:
		return a.top()
	var p := to_3d(it.global_position, scene)
	return p + Vector3(0, clampf(-it.prompt_offset.y / PX * 1.05, 0.6, 2.3), 0)


# --- Reações ------------------------------------------------------------------------

func _on_step() -> void:
	player.sprite.step.emit()
	if player.real_speed > player.step_min_speed and map.surface_at(player.global_position) in AmbientLife.PRINT_ON:
		fx.footprint(traveler.position, traveler.rotation.y)
		fx.kick(traveler.position - traveler.basis.z * 0.12, clampf((traveler.speed - 0.6) / 4.0, 0.12, 1.0))


## Patas de rebanho, jumento e camelo por perto também levantam pó na terra seca.
func _on_hoof(a: Actor3D) -> void:
	if not a.visible or not is_instance_valid(a.source) or a.position.distance_squared_to(rig.global_position) > 400.0:
		return
	if a.model in ["cat", "goose"] or not map.surface_at((a.source as Node2D).global_position) in AmbientLife.PRINT_ON:
		return
	fx.kick(a.position + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.3, 0.3)), {"camel": 0.9, "donkey": 0.6, "cattle": 0.8}.get(a.model, 0.35))


func _on_focus(target: Interactable) -> void:
	if target != null and not _wired.has(target.get_instance_id()):
		_wired[target.get_instance_id()] = true
		target.interacted.connect(_on_interacted.bind(target))


func _on_interacted(_who: Node, what: Interactable) -> void:
	if traveler != null and not (trough and trough.pouring()):
		hands.on_interact(what)


func _on_look() -> void:
	if traveler:
		traveler.apply_traveler_look()
		traveler.give_staff(_prop_meshes.staff if Market.equipped("staff") != "" else null)


func _on_flag(flag: String, _value: Variant) -> void:
	if flag == TravelerLook.SKIN_FLAG:
		_on_look()
	elif flag in Trough3D.FLAGS and trough:
		trough.refresh(traveler)
