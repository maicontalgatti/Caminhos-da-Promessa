class_name Sea3D
extends RefCounted
## Ondas da água larga. A mesma conta existe em shaders/open_water.gdshader, que move a
## malha; aqui ela serve a quem boia. O relógio vai pela variável global v3_sea, para os
## dois lados usarem o mesmo instante. O teste compara as duas tabelas.

## (direção x, direção z, número de onda 2π/comprimento, parte da altura): das longas às curtas.
const WAVES := [
	Vector4(0.940, 0.342, 0.571, 0.400), Vector4(0.966, -0.259, 0.861, 0.245), Vector4(0.574, 0.819, 1.232, 0.165),
	Vector4(0.174, 0.985, 1.611, 0.110), Vector4(0.643, -0.766, 2.027, 0.080)]
## Altura (m) com ar parado, o que o vento soma e o que uma cena de tempestade soma.
const CALM := 0.05
const WIND := 0.16
const STORM := 0.50

var amount := CALM
var clock := 0.0


func advance(delta: float, wind: float, storm: float) -> void:
	clock = fposmod(clock + delta, 3600.0)
	amount = lerpf(amount, CALM + WIND * wind + STORM * storm, 1.0 - exp(-delta * 1.5))
	RenderingServer.global_shader_parameter_set("v3_sea", Vector4(amount, clock, storm, 0.0))


## Quanto a superfície sobe ou desce num ponto de água funda.
func height(x: float, z: float) -> float:
	var h := 0.0
	for w: Vector4 in WAVES:
		h += w.w * sin((w.x * x + w.y * z) * w.z - sqrt(9.8 * w.z) * clock)
	return h * amount


## Inclinação (para x e para z) no mesmo ponto.
func slope(x: float, z: float) -> Vector2:
	var s := Vector2.ZERO
	for w: Vector4 in WAVES:
		s += Vector2(w.x, w.y) * w.z * w.w * cos((w.x * x + w.y * z) * w.z - sqrt(9.8 * w.z) * clock)
	return s * amount
