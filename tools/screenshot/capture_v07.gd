extends Node
## Capturas do mundo vivo: mapas novos com hora e tempo, cenas novas, telas
## (mapa em árvore, modos, ofícios, HUD do Peregrino). Precisa de GPU/janela:
##   godot --path . res://tools/screenshot/capture_v07.tscn -- --only=maps [--out=pasta/]
## Partes: maps, weather, scenes_a, scenes_b, ui. Sem --only, todas.

const SPEED := 3.0
const MAPS := [
	["canaan_village", Vector2(300, 420), "night", "clear", "village_night"],
	["hill_path", Vector2(300, 340), "morning", "clear", "hill_path"],
	["egypt_granaries", Vector2(430, 330), "day", "clear", "granaries"],
	["sin_desert", Vector2(440, 470), "evening", "clear", "sin_desert"],
	["bethlehem_hills", Vector2(420, 400), "evening", "clear", "bethlehem_hills"],
	["galilee_shore", Vector2(480, 380), "morning", "clear", "galilee"],
	["canaan_adina_house", Vector2(128, 120), "day", "clear", "adina_house"],
	["canaan_ezer_house", Vector2(128, 120), "day", "clear", "ezer_house"],
]
const WEATHER := [
	["canaan_village", Vector2(470, 380), "day", "rain", "w_rain"],
	["canaan_village", Vector2(470, 380), "morning", "mist", "w_mist"],
	["caravan_road", Vector2(480, 260), "day", "dust", "w_dust"],
	["dothan", Vector2(440, 200), "day", "wind", "w_wind"],
	["bethlehem_hills", Vector2(420, 400), "day", "clouds", "w_clouds"],
]
const SCENES := {
	"scenes_a": [["egypt_granaries", "egypt_years_pass"], ["egypt_granaries", "egypt_brothers_bow"], ["egypt_granaries", "egypt_weeping_heard"], ["bethlehem_hills", "david_called"]],
	"scenes_b": [["sin_desert", "sin_quails_dew"], ["galilee_shore", "galilee_storm_boat"], ["galilee_shore", "galilee_storm_shore"]],
}

var out := "res://docs/images/"
var only := PackedStringArray()
var step := 5.0
var game: Node
var hud: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
		elif a.begins_with("--step="):
			step = float(a.trim_prefix("--step="))
	SaveManager.save_path = "user://screenshot_save_v07.json"
	await _settle(10)
	if _wants("ui"):
		await _menus()
	GameState.new_game()
	GameState.set_flag("prologue_seen", true)
	QuestManager.record_event("prologue_finished", "new_game")
	QuestManager.complete_quest("canaan_wells")
	game = load("res://scenes/core/game.tscn").instantiate()
	add_child(game)
	hud = game.get_node("HUD")
	await _settle(40)
	await _close_cards()
	if _wants("maps"):
		for m in MAPS:
			await _place(m)
	if _wants("weather"):
		for m in WEATHER:
			await _place(m)
	for part in SCENES:
		if _wants(part):
			for s in SCENES[part]:
				await _scene(s[0], s[1])
	if _wants("ui"):
		await _screens()
	SaveManager.delete_save()
	get_tree().quit()


func _wants(part: String) -> bool:
	return only.is_empty() or part in only


func _place(m: Array) -> void:
	await _travel(m[0], m[1])
	WorldClock.advance_to(m[2])
	var reg: Dictionary = GameData.regions[m[0]]
	var before: Variant = reg.get("weather")
	reg["weather"] = [{"state": m[3]}]
	Weather.sync_flag()
	game.map.refresh_world()
	if game.map.living.fx:
		game.map.living.fx.show_state(m[3], true)
	await _settle(110)
	await _close_cards()
	_shot("v07_%s.png" % m[4])
	if before == null:
		reg.erase("weather")
	else:
		reg["weather"] = before


func _scene(region: String, id: String) -> void:
	await _travel(region, Vector2.ZERO)
	Engine.time_scale = SPEED
	if not game.play_scene(id):
		print("captura: cena %s não tocou" % id)
	var n := 0
	while game.scene_director.is_playing() and n < 40:
		await get_tree().create_timer(step).timeout
		if game.scene_director.is_playing():
			n += 1
			_shot("v07_%s_%02d.png" % [id, n])
	Engine.time_scale = 1.0
	await _settle(20)
	await _close_cards()


func _travel(region: String, pos: Vector2) -> void:
	if GameState.current_region != region:
		WorldManager.travel(region, "default")
		await _settle(130)
	await _close_cards()
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null and pos != Vector2.ZERO:
		player.global_position = pos
		player.camera.reset_smoothing()
	await _settle(20)


func _menus() -> void:
	var menu: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	add_child(menu)
	await _settle(50)
	_shot("v07_menu.png")
	menu.call("_start_new_game")
	await _settle(30)
	_shot("v07_menu_new.png")
	menu.queue_free()
	await _settle(5)


func _screens() -> void:
	await _settle(120)
	game.scripture_map.open()
	await _settle(30)
	_shot("v07_scripture_map.png")
	game.scripture_map.select("galilee_storm")
	await _settle(10)
	_shot("v07_scripture_map_locked.png")
	game.scripture_map.close()
	await _settle(10)
	game.pause_menu.open()
	await _settle(20)
	_shot("v07_pause.png")
	game.pause_menu.close()
	await _settle(10)
	for it in [["wool_tuft", 3], ["barley_sheaf", 1], ["barley_flour", 1]]:
		Inventory.add(it[0], it[1], "reward", true)
	for id in Craft.recipes:
		game.craft_screen.open(id)
		await _settle(25)
		_shot("v07_craft_%s.png" % id)
		game.craft_screen.close()
		await _settle(8)
	PlayMode.set_mode("pilgrim")
	GameState.play_time += 260.0
	await _settle(60)
	await _close_cards()
	_shot("v07_pilgrim.png")


func _close_cards() -> void:
	var guard := 0
	while hud.has_pending_popups() and guard < 30:
		if hud._card_open:
			hud._close_card()
		await _settle(8)
		guard += 1


func _settle(frames: int) -> void:
	await get_tree().create_timer(frames / 60.0).timeout
	await get_tree().process_frame


func _shot(file: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	get_viewport().get_texture().get_image().save_png(out.path_join(file))
	print("captura: ", file)
