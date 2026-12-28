class_name Spring3D
extends Node3D
## Água da nascente da serra: a poça e o fio que sai da fresta entre as pedras.
## As pedras são a malha "spring" de props.glb (spring_rocks() em tools/art3d/bl_props.py),
## de onde vêm estas medidas. Usa o mesmo shader da água do bebedouro.

const POOL := Vector3(0, 0.085, -0.36)
const HALF := Vector2(1.04, 0.58)
const LIP := Vector3(-0.05, 0.50, -0.66)
const FALL := Vector3(-0.04, 0.085, -0.50)

var _pool := MeshInstance3D.new()
var _stream := MeshInstance3D.new()


func _ready() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.001
	disc.radial_segments = 28
	disc.rings = 0
	disc.cap_bottom = false
	_pool.mesh = disc
	_pool.position = POOL
	_pool.scale = Vector3(HALF.x, 1.0, HALF.y)
	var water := _material(0)
	water.set_shader_parameter("level", 0.55)
	water.set_shader_parameter("stir", 0.45)
	water.set_shader_parameter("stretch", HALF)
	water.set_shader_parameter("drop", Vector2(FALL.x - POOL.x, FALL.z - POOL.z))
	_pool.material_override = water
	var tube := CylinderMesh.new()
	tube.top_radius = 0.028
	tube.bottom_radius = 0.028
	tube.height = 1.0
	tube.radial_segments = 6
	tube.rings = 8
	tube.cap_top = false
	tube.cap_bottom = false
	_stream.mesh = tube
	var fall := _material(1)
	fall.set_shader_parameter("from", global_transform * LIP)
	fall.set_shader_parameter("to", global_transform * FALL)
	fall.set_shader_parameter("head", 1.0)
	fall.set_shader_parameter("tail", 0.0)
	_stream.material_override = fall
	# o shader põe os vértices no mundo: a caixa só serve para o corte por câmera
	_stream.custom_aabb = AABB(Vector3(-0.3, -0.1, -0.9), Vector3(0.6, 0.8, 0.6))
	for m in [_pool, _stream]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)


func _material(mode: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Materials3D.shader("water")
	m.set_shader_parameter("mode", mode)
	return m
