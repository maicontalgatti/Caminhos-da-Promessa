class_name Lens3D
extends CanvasLayer
## Lente das cenas dirigidas: duas faixas escuras que entram devagar. A legenda sobe para
## ficar dentro da área visível (SceneDirector.caption_lift). Desliga em Gráficos.

## Parte da altura da tela que cada faixa ocupa, e segundos para entrar ou sair.
const BAR := 0.08
const TIME := 0.9
const GAP := 6.0

var amount := 0.0
var _top := ColorRect.new()
var _bottom := ColorRect.new()


func _init() -> void:
	name = "Lens"
	# abaixo da legenda das cenas (39)
	layer = SceneDirector.CAPTION_LAYER - 1
	for r: ColorRect in [_top, _bottom]:
		r.color = Color(0.012, 0.010, 0.010)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
	visible = false


## Altura de uma faixa inteira, em pixels da interface.
func bar() -> float:
	return roundf(get_viewport().get_visible_rect().size.y * BAR)


## Quanto a legenda precisa subir para não encostar na faixa.
func lift() -> float:
	return maxf(bar() + GAP + SceneDirector.CAPTION_BOTTOM, 0.0) if Graphics3D.lens else 0.0


func tick(on: bool, delta: float) -> void:
	amount = move_toward(amount, 1.0 if on and Graphics3D.lens else 0.0, delta / TIME)
	visible = amount > 0.001
	if not visible:
		return
	var screen := get_viewport().get_visible_rect().size
	var h := bar() * amount * amount * (3.0 - 2.0 * amount)
	_top.position = Vector2.ZERO
	_top.size = Vector2(screen.x, h)
	_bottom.position = Vector2(0, screen.y - h)
	_bottom.size = Vector2(screen.x, h)
