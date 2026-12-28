extends SceneTree
## Fotografa só o cenário 3D, sem o jogo, para revisar arte e luz.
##   godot --path . --script res://tools/view3d/scene_shot.gd -- <pasta de saída> [fases] [tempo] [enquadramentos] [preset]
var region: RegionScene3D
var sky: SkyLight3D
var cam := Camera3D.new()
const SHOTS := {
	"praca": [Vector3(30, 3.2, 30.2), Vector3(30, 1.0, 20)],
	"casas": [Vector3(29.5, 2.6, 16.5), Vector3(36, 1.6, 8)],
	"bancas": [Vector3(29, 1.9, 28.5), Vector3(25, 1.0, 23.5)],
	"tenda": [Vector3(15.5, 2.4, 30.5), Vector3(12.6, .9, 24)],
	"curral": [Vector3(36.5, 3.4, 40.5), Vector3(29.5, .4, 32)],
	"olival": [Vector3(20, 2.4, 20.5), Vector3(4, 1.6, 15)],
	"porta": [Vector3(22.4, 1.7, 13.2), Vector3(21, 1.2, 9.5)],
	"alto": [Vector3(30, 26, 56), Vector3(30, 0, 18)],
}

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0] if a.size() > 0 else "user://"
	var phases := (a[1] if a.size() > 1 else "day").split(",")
	var weather := a[2] if a.size() > 2 else "clear"
	var only := a[3].split(",") if a.size() > 3 and a[3] != "" else PackedStringArray()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	Graphics3D.path = "user://graphics3d_shot.cfg"
	Graphics3D.load_config()
	Graphics3D.set_preset(a[4] if a.size() > 4 else "high")
	await process_frame
	region = RegionScene3D.new()
	root.add_child(region)
	var t0 := Time.get_ticks_msec()
	print("monta: ", region.build(a[5] if a.size() > 5 else "village"), " ", Time.get_ticks_msec() - t0, " ms")
	sky = SkyLight3D.new()
	root.add_child(sky)
	Graphics3D.apply_quality(root, region, sky)
	cam.fov = 58
	cam.far = Graphics3D.far_plane()
	root.add_child(cam)
	for p in phases:
		sky.update_sky({"morning": 0.05, "day": 0.35, "evening": 0.65, "night": 0.85}[p], weather, 0.0, true)
		for s in SHOTS:
			if not only.is_empty() and not (s in only):
				continue
			cam.look_at_from_position(SHOTS[s][0] + Vector3.UP * region.height_at(SHOTS[s][0].x, SHOTS[s][0].z), SHOTS[s][1])
			region.update_view(cam, true)
			for i in 6:
				await process_frame
			root.get_texture().get_image().save_jpg("%s/s_%s_%s.jpg" % [out, s, p], 0.88)
			print("%s %s draws=%d tris=%d" % [s, p, RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	quit()
