class_name MapNav
extends RefCounted
## Grade de caminhos de um mapa, para os moradores andarem de um lugar a outro.
## Montada aos poucos (algumas linhas por quadro de física) a partir das
## colisões do cenário, para não travar a entrada na região.

const CELL := 8
const ROWS_PER_STEP := 10
## Corpo do NPC com uma folga, relativo aos pés.
const BODY := Rect2(-5, -6, 10, 7)
const SEARCH := 6

var grid := AStarGrid2D.new()
var ready := false
var _row := 0
var _size := Vector2i.ZERO


func _init(size_px: Vector2) -> void:
	_size = Vector2i(size_px) / CELL
	grid.region = Rect2i(Vector2i.ZERO, _size)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(CELL, CELL) / 2.0
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()


## Avança a montagem; chamar em _physics_process. Retorna true quando pronta.
func step(space: PhysicsDirectSpaceState2D, rows := ROWS_PER_STEP) -> bool:
	if ready:
		return true
	var q := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = BODY.size
	q.shape = shape
	q.collision_mask = 1
	var last := mini(_row + rows, _size.y)
	while _row < last:
		for x in _size.x:
			var c := Vector2i(x, _row)
			q.transform = Transform2D(0.0, center(c) + BODY.get_center())
			if not space.intersect_shape(q, 1).is_empty():
				grid.set_point_solid(c, true)
		_row += 1
	ready = _row >= _size.y
	return ready


static func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i((pos / CELL).floor())


static func center(c: Vector2i) -> Vector2:
	return Vector2(c) * CELL + Vector2(CELL, CELL) / 2.0


func is_free(pos: Vector2) -> bool:
	var c := cell_of(pos)
	return grid.is_in_boundsv(c) and not grid.is_point_solid(c)


## Célula livre mais próxima de `pos` (em anéis); Vector2i(-1, -1) se não houver.
func nearest_free(pos: Vector2) -> Vector2i:
	var c := cell_of(pos)
	for r in SEARCH + 1:
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if grid.is_in_boundsv(n) and not grid.is_point_solid(n):
					var d := center(n).distance_squared_to(pos)
					if d < best_d:
						best_d = d
						best = n
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Pontos do caminho entre duas posições (só as curvas); vazio se não houver.
func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not ready:
		return out
	var a := nearest_free(from)
	var b := nearest_free(to)
	if a.x < 0 or b.x < 0:
		return out
	var cells := grid.get_id_path(a, b)
	for i in cells.size():
		if i > 0 and i < cells.size() - 1 and cells[i] - cells[i - 1] == cells[i + 1] - cells[i]:
			continue
		out.append(center(cells[i]))
	return out
