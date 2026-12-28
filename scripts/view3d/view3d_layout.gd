class_name View3DLayout
extends RefCounted
## Leitura da disposição de um mapa 2D em metros, usada pela ferramenta que
## exporta para o Blender e pelos testes que comparam o cenário 3D gerado com o
## mapa atual. 16 px do mapa 2D = 1 m.

const PX := 16.0
const LAYERS := ["DryGrass", "Plaza", "Paths", "Decor", "Rock", "Camp", "Green",
	"Water", "Village", "Soil", "Barley", "Stubble", "Threshing", "Fold", "Jetty", "Floors"]


## Dados do mapa sem instanciar autoloads nem física.
static func read_map(path: String) -> Dictionary:
	var root: Node = (load(path) as PackedScene).instantiate()
	var size: Vector2i = root.get("map_size_tiles")
	var props: Array = []
	var world := root.get_node("World")
	for n in world.get_children():
		if not (n is StaticBody2D) or n.scene_file_path == "":
			continue
		var p := {
			"id": n.scene_file_path.get_file().get_basename(),
			"name": String(n.name),
			"x": snappedf(n.position.x / PX, 0.001),
			"y": snappedf(n.position.y / PX, 0.001),
		}
		var cs := n.get_node_or_null("Collision") as CollisionShape2D
		if cs and cs.shape is RectangleShape2D:
			var s: Vector2 = (cs.shape as RectangleShape2D).size / PX
			var c: Vector2 = cs.position / PX
			p["col"] = [snappedf(c.x - s.x / 2.0, 0.001), snappedf(c.y - s.y / 2.0, 0.001), snappedf(s.x, 0.001), snappedf(s.y, 0.001)]
		props.append(p)
	var layers := {}
	for l in LAYERS:
		var tl := root.get_node_or_null(l) as TileMapLayer
		if tl == null:
			continue
		var rows: Array = []
		for y in size.y:
			var row := ""
			for x in size.x:
				var a := tl.get_cell_atlas_coords(Vector2i(x, y))
				row += "." if tl.get_cell_source_id(Vector2i(x, y)) == -1 else ("#" if l != "Decor" else "%x" % (a.x + a.y * 8 & 15))
			rows.append(row)
		layers[l] = rows
	root.free()
	var out := {"map": path, "size": [size.x, size.y], "props": props, "layers": layers}
	out["hash"] = JSON.stringify(out, "", true).md5_text()
	return out
