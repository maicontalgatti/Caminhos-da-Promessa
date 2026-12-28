class_name WeatherFx
extends CanvasLayer
## Desenho do tempo sobre a tela, abaixo da interface: chuva, neblina, vento,
## vento de areia e sombras de nuvem. As posições saem de uma função do tempo
## (sem partículas guardadas), e a troca de estado é gradual.

const FADE := 3.5
const TILE := 160
## Véu de cor por estado (rgb + opacidade).
const VEIL := {
	"clouds": Color(0.33, 0.37, 0.46, 0.10),
	"mist": Color(0.86, 0.87, 0.84, 0.13),
	"rain": Color(0.24, 0.30, 0.42, 0.20),
	"dust": Color(0.80, 0.62, 0.36, 0.17),
}

static var _noise: ImageTexture

var map: GameMap
var state := Weather.CLEAR
var level := 0.0
var _want := Weather.CLEAR
var _time := 0.0
var _canvas: Control


func _ready() -> void:
	layer = 5
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_canvas.draw.connect(_draw_state)
	add_child(_canvas)


func show_state(id: String, instant := false) -> void:
	_want = id
	if instant:
		state = id
		level = 1.0


func _process(delta: float) -> void:
	if state != _want:
		level -= delta / FADE
		if level <= 0.0 or state == Weather.CLEAR:
			level = 0.0
			state = _want
	else:
		level = minf(level + delta / FADE, 1.0)
	visible = map == null or not map.lighting_locked
	if state == Weather.CLEAR or not visible:
		if _time >= 0.0:
			_time = -1.0
			_canvas.queue_redraw()
		return
	_time = fmod(maxf(_time, 0.0) + delta, 3600.0)
	_canvas.queue_redraw()


## Mancha macia que se repete sem emenda (nuvens, neblina e areia).
static func noise_texture() -> ImageTexture:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.seed = 7
		n.frequency = 0.02
		n.fractal_octaves = 3
		var src := n.get_seamless_image(TILE, TILE)
		var img := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
		for y in TILE:
			for x in TILE:
				# Quatro níveis de opacidade, para casar com o pixel art.
				var a := snappedf(smoothstep(0.42, 0.75, src.get_pixel(x, y).r), 0.25)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_noise = ImageTexture.create_from_image(img)
	return _noise


func _camera_offset() -> Vector2:
	return -get_viewport().get_canvas_transform().origin


func _layer(color: Color, scale: float, drift: Vector2) -> void:
	var size := _canvas.size
	var origin := (_camera_offset() + drift * _time) / scale
	_canvas.draw_texture_rect_region(noise_texture(), Rect2(Vector2.ZERO, size), Rect2(origin.round(), size / scale), color)


func _draw_state() -> void:
	if state == Weather.CLEAR or level <= 0.0:
		return
	var size := _canvas.size
	if VEIL.has(state):
		var v: Color = VEIL[state]
		_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(v, v.a * level))
	match state:
		"clouds":
			_layer(Color(0.12, 0.14, 0.24, 0.20 * level), 4.0, Vector2(-9, -3))
		"mist":
			_layer(Color(0.93, 0.93, 0.90, 0.34 * level), 3.0, Vector2(-7, 0))
			_layer(Color(0.93, 0.93, 0.90, 0.22 * level), 5.0, Vector2(5, 1))
		"wind":
			_streaks(size, 9, 190.0, 26.0, Color(1, 0.97, 0.88, 0.20 * level), 0.05)
			_leaves(size, 12)
		"dust":
			_layer(Color(0.85, 0.68, 0.42, 0.34 * level), 4.0, Vector2(-130, -10))
			_streaks(size, 34, 330.0, 20.0, Color(0.95, 0.82, 0.58, 0.38 * level), 0.06)
		"rain":
			_layer(Color(0.12, 0.14, 0.24, 0.16 * level), 4.0, Vector2(-14, -4))
			_rain(size)


func _rain(size: Vector2) -> void:
	var cam := _camera_offset()
	var fall := Vector2(-0.22, 1.0)
	for i in int(110 * level):
		var speed := 300.0 + (i % 7) * 22.0
		var x := fposmod(i * 73.13 - cam.x - _time * speed * 0.22, size.x + 40.0) - 20.0
		var y := fposmod(i * 41.77 - cam.y + _time * speed, size.y + 30.0) - 15.0
		var p := Vector2(x, y).round()
		_canvas.draw_line(p, p + fall * (7.0 + i % 4), Color(0.80, 0.87, 0.98, 0.34 * level), 1.0)
	for i in int(26 * level):
		var beat := _time * 1.9 + i * 0.37
		var k := fposmod(beat, 1.0)
		var h := hash(Vector2i(i, int(floor(beat))))
		var p := Vector2(posmod(h, int(size.x)), posmod(h >> 9, int(size.y)))
		if k < 0.45:
			var r := 1.0 + k * 5.0
			_canvas.draw_rect(Rect2(p - Vector2(r, 0.5), Vector2(r * 2.0, 1.0)), Color(0.85, 0.92, 1.0, (0.45 - k) * level))


func _streaks(size: Vector2, count: int, speed: float, length: float, color: Color, slope: float) -> void:
	var cam := _camera_offset()
	for i in count:
		var v := speed * (0.8 + (i % 5) * 0.12)
		var x := fposmod(i * 97.7 - cam.x - _time * v, size.x + 80.0) - 40.0
		var y := fposmod(i * 57.3 - cam.y + sin(_time * 0.8 + i) * 6.0, size.y)
		var l := length * (0.6 + (i % 4) * 0.25)
		_canvas.draw_line(Vector2(x, y).round(), Vector2(x + l, y + l * slope).round(), color, 1.0)


func _leaves(size: Vector2, count: int) -> void:
	var cam := _camera_offset()
	for i in count:
		var v := 70.0 + (i % 5) * 14.0
		var x := fposmod(i * 131.9 - cam.x - _time * v, size.x + 20.0) - 10.0
		var y := fposmod(i * 83.1 - cam.y + sin(_time * 2.0 + i * 1.7) * 9.0, size.y)
		var c := Color("A8924E") if i % 2 == 0 else Color("7E8A4A")
		var flat := sin(_time * 6.0 + i) > 0.0
		_canvas.draw_rect(Rect2(Vector2(x, y).round(), Vector2(3, 1) if flat else Vector2(2, 2)), Color(c, 0.85 * level))
