class_name Seawall3D
extends MeshInstance3D
## Corredor aberto no mar (efeito "water_walls" das cenas): duas paredes de água, e o
## material da água larga abre o vão e se amontoa dos lados. O fundo é o próprio terreno.

const PX := 16.0
const STEP := 0.5
const ROWS := 8
## Altura das paredes acima do nível do mar, com a abertura completa.
const LIFT := 2.6
const FOOT := 3.6

var fx: SceneFx
var _mat := ShaderMaterial.new()
var _half := 2.0


func setup(effect: SceneFx, scene: RegionScene3D) -> void:
	fx = effect
	name = "Seawall"
	var a := fx.position / PX
	var b := SceneFx._vec(fx.params.to) / PX
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	_half = float(fx.params.get("width", 64.0)) / PX * 0.5
	var n := int(a.distance_to(b) / STEP) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 2:
		var first := s * n * (ROWS + 1)
		for i in n:
			var p := a + dir * i * STEP
			var q := p + side * (_half if s == 1 else -_half)
			var deep := smoothstep(0.1, 2.9, scene.water_level - scene.height_at(q.x, q.y))
			for j in ROWS + 1:
				st.set_uv(Vector2(i * STEP, float(j) / ROWS))
				st.set_color(Color(deep, float(s), 0))
				st.add_vertex(Vector3(p.x, 0, p.y))
		for i in n - 1:
			for j in ROWS:
				var k := first + i * (ROWS + 1) + j
				for v in [k, k + 1, k + ROWS + 2, k, k + ROWS + 2, k + ROWS + 1]:
					st.add_index(v)
	mesh = st.commit()
	_mat.shader = Materials3D.shader("seawall")
	_mat.set_shader_parameter("noise", Materials3D.texture("macro.png"))
	_mat.set_shader_parameter("level", scene.water_level)
	_mat.set_shader_parameter("side_dir", side)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(_half + 2.0)
	custom_aabb = AABB(Vector3(box.position.x, scene.water_level - FOOT, box.position.y), Vector3(box.size.x, FOOT + LIFT + 1.0, box.size.y))
	var sea := Materials3D.water()
	sea.set_shader_parameter("part_a", a)
	sea.set_shader_parameter("part_b", b)
	tick()


func tick() -> void:
	var k := clampf(fx.strength, 0.0, 1.0) if is_instance_valid(fx) else 0.0
	visible = k > 0.01
	_set_open(_half * k if visible else 0.0, LIFT * smoothstep(0.0, 0.6, k))


func _set_open(half: float, lift: float) -> void:
	_mat.set_shader_parameter("half_gap", half)
	_mat.set_shader_parameter("lift", lift)
	var sea := Materials3D.water()
	sea.set_shader_parameter("part_half", half)
	sea.set_shader_parameter("part_lift", lift)


func close() -> void:
	_set_open(0.0, 0.0)
	queue_free()
