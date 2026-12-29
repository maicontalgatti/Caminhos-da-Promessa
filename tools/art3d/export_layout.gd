extends SceneTree
## Exporta a disposição de um mapa 2D (fonte da verdade) para o Blender montar a
## versão 3D: objetos, colisões, camadas de chão, saídas e pontos de entrada.
## Unidades: metros (16 px = 1 m; x para leste, y do 2D = z para o sul).
##   godot --headless --path . --script res://tools/art3d/export_layout.gd -- canaan_village [outra região...]
## O campo "hash" permite aos testes acusar um cenário 3D desatualizado.

const PX := 16.0
const OUT := "res://tools/art3d/layout/%s.json"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for id in (args if not args.is_empty() else PackedStringArray(["canaan_village"])):
		var layout := View3DLayout.read_map("res://scenes/maps/%s.tscn" % id)
		var f := FileAccess.open(OUT % id, FileAccess.WRITE)
		f.store_string(JSON.stringify(layout, " ", false) + "\n")
		f.close()
		print("layout: %s, %d objetos, hash %s" % [id, layout.props.size(), layout.hash])
	quit()
