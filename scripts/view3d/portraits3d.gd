class_name Portraits3D
extends RefCounted
## Retratos dos diálogos feitos do próprio modelo 3D: cada um é fotografado uma
## vez num SubViewport de mundo próprio e guardado como textura.

const SIZE := Vector2i(192, 224)

static var _cache: Dictionary = {}


## Retrato 3D já pronto, ou o do 2D enquanto o novo é feito (`into` recebe a troca).
static func get_for(id: String, fallback: Texture2D, into: TextureRect) -> Texture2D:
	var model := Actor3D.model_for(id)
	if View3D.current == null or not View3D.current.active or model == "" or model in ["sheep", "goat", "donkey"]:
		into.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		return fallback
	into.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not _cache.has(model):
		_cache[model] = _shoot(model)
	return _cache[model]


static func _shoot(model: String) -> Texture2D:
	var vp := SubViewport.new()
	vp.name = "Portrait_" + model
	vp.size = SIZE
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var body := Actor3D.new()
	var stand := Node2D.new()
	vp.add_child(stand)
	vp.add_child(body)
	View3D.current.add_child(vp)
	body.setup(model, stand, null)
	body.rotation.y = 0.30
	body._anim.play("idle")
	body._anim.seek(0.4, true)
	body.material.shader = Materials3D.shader("actor_studio")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	vp.add_child(env)
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	var head := body.mesh.get_aabb().size.y
	cam.look_at_from_position(Vector3(0, head - 0.13, 1.22), Vector3(0, head - 0.19, 0))
	cam.current = true
	_freeze.call_deferred(vp)
	return vp.get_texture()


## Depois de alguns quadros a foto está pronta: para de desenhar a cada quadro.
static func _freeze(vp: SubViewport) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(vp):
			return
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


static func clear() -> void:
	_cache.clear()
