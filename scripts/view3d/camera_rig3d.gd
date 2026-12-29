class_name CameraRig3D
extends Camera3D
## Câmera em terceira pessoa: segue com folga, gira com o botão direito do mouse,
## Q/R ou o analógico direito, aproxima com a roda e encurta quando uma parede
## entra entre ela e o viajante. Em conversas, aproxima-se dos dois.
## V (ou a roda até o fim) troca para a primeira pessoa: olhar pelo mouse, balanço
## leve do passo e, em conversas, o olhar vai para o rosto de quem fala.

signal mode_changed(first: bool)

const MAX_OVER := 1.15
const PITCH := Vector2(8.0, 62.0)
const DIST := Vector2(2.6, 13.0)
const DEFAULT_PITCH := 27.0
const DEFAULT_DIST := 7.2
const HEAD := 1.35
const EYES := 1.58
const FOV_THIRD := 50.0
const FOV_FIRST := 66.0
const LOOK_UP := 78.0
## Radianos por pixel da tela com a sensibilidade em 100%.
const LOOK_SPEED := 0.0011
const ORBIT_SPEED := 0.0021

var yaw := 0.0
var scene: RegionScene3D
## Caixas que tapam a visão: casas, tenda e bancas.
var blockers: Array[AABB] = []
## Muros finos mais altos que uma pessoa: a câmera sobe para olhar por cima deles.
var low_walls: Array[AABB] = []
var _lift := 0.0
var enabled := true
## Ferramentas de foto e testes não podem prender o mouse de quem está no computador.
static var allow_capture := true
## Fase do passo (0..1) e velocidade do viajante, para o balanço da cabeça.
var gait := 0.0
var pace := 0.0
var _pitch := DEFAULT_PITCH
var _dist := DEFAULT_DIST
var _yaw_t := 0.0
var _pitch_t := DEFAULT_PITCH
var _dist_t := DEFAULT_DIST
var _focus := Vector3.ZERO
var _lead := Vector3.ZERO
var _clear := 1.0
var _shot := 0.0
var _shot_yaw := 0.0
var _mid := Vector3.ZERO
var _fp := 0.0
var _look := 0.0
var _eye_y := 0.0
var _bob := 0.0
var _want_mouse := false
var _face := Vector3.INF
## Altura dos olhos de quem conversa com o viajante.
var partner_eyes := 1.55
## Gesto em primeira pessoa: olhos do corpo animado, mãos e quanto o olhar já foi até elas.
var _act := 0.0
var _act_eye := Vector3.ZERO
var _act_hands := Vector3.ZERO
var _act_on := false
var _act_free := false
## Cena dirigida: aproximação pedida (0 = sem cena). A câmera olha para o norte, como no
## 2D, de uma distância que mostra mais ou menos o mesmo pedaço do mapa.
var stage_zoom := 0.0
## 0..1: a cena mostra algo alto (coluna, luzes no céu): a câmera baixa, recua e olha mais acima.
var stage_up := 0.0
var stage_lean := 0.0
var _up := 0.0
var _lean := 0.0
const STAGE_DIST := 14.0
const STAGE_PITCH := 33.0
var _staged := 0.0
var _stage_dist := STAGE_DIST
var _cut := false


## A cena cortou para outro ponto: chega lá já, sem deslizar.
func cut() -> void:
	_cut = true


## `eye` = olhos do corpo durante um gesto (INF = nenhum); `at` = as mãos. Com `free`
## o olhar continua com quem joga (olhar ao longe).
func watch(eye: Vector3, at: Vector3, free := false) -> void:
	_act_on = eye.is_finite()
	if _act_on:
		_act_free = free
		if _act < 0.01:
			_act_eye = eye
			_act_hands = at
		else:
			# segue macio: a mão vai e vem, a vista não pode tremer
			var k := 1.0 - exp(-get_process_delta_time() * 6.0)
			_act_eye = _act_eye.lerp(eye, k)
			_act_hands = _act_hands.lerp(at, k * 0.7)


static func ensure_actions() -> void:
	for a in [["cam_left", KEY_Q], ["cam_right", KEY_R], ["cam_mode", KEY_V]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var e := InputEventKey.new()
			e.physical_keycode = a[1]
			InputMap.action_add_event(a[0], e)


func _ready() -> void:
	fov = FOV_THIRD
	near = 0.12
	ensure_actions()


func snap_to(p: Vector3) -> void:
	_lift = 0.0
	_focus = p + Vector3(0, HEAD, 0)
	_lead = Vector3.ZERO
	_clear = 1.0
	_eye_y = p.y
	_fp = 1.0 if first_person() else 0.0
	_apply(p)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not current:
		return
	if event.is_action_pressed("cam_mode"):
		set_first_person(not first_person())
		get_viewport().set_input_as_handled()
	elif first_person():
		if event is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
			look_by(event.screen_relative)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_first_person(false)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		orbit_by(event.screen_relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			# roda até o fim da aproximação: entra na primeira pessoa
			if _dist_t <= DIST.x + 0.01:
				set_first_person(true)
			_dist_t = clampf(_dist_t * 0.89, DIST.x, DIST.y)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist_t = clampf(_dist_t * 1.12, DIST.x, DIST.y)


static func first_person() -> bool:
	return Graphics3D.first_person


func set_first_person(on: bool) -> void:
	if Graphics3D.first_person == on:
		return
	Graphics3D.first_person = on
	Graphics3D.save_config()
	if on:
		_look = 0.0
	else:
		_dist_t = maxf(_dist_t, 4.2)
		_pitch_t = DEFAULT_PITCH
	mode_changed.emit(on)


## Giro em volta do viajante (terceira pessoa), em pixels da tela.
func orbit_by(rel: Vector2) -> void:
	var k := ORBIT_SPEED * Graphics3D.mouse_speed
	_yaw_t -= rel.x * k
	_pitch_t = clampf(_pitch_t + rad_to_deg(rel.y * k) * 0.65, PITCH.x, PITCH.y)


## Movimento do mouse (pixels da tela) convertido em giro da cabeça.
func look_by(rel: Vector2) -> void:
	var k := LOOK_SPEED * Graphics3D.mouse_speed
	_yaw_t -= rel.x * k
	yaw = _yaw_t
	_look = clampf(_look - rad_to_deg(rel.y * k), -LOOK_UP, LOOK_UP)


## Direção do olhar no plano do mapa 2D.
func heading() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


## 0 = terceira pessoa, 1 = nos olhos do viajante.
func first_amount() -> float:
	return _fp


## Prende o mouse só enquanto se anda em primeira pessoa; menus e conversas o soltam.
func _update_mouse(want: bool) -> void:
	want = want and allow_capture and DisplayServer.window_is_focused()
	if want == _want_mouse and (not want or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		return
	_want_mouse = want
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if want else Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if (what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_APPLICATION_FOCUS_OUT) and _want_mouse:
		_update_mouse(false)


func set_orbit(new_yaw: float, pitch := DEFAULT_PITCH, dist := DEFAULT_DIST) -> void:
	_yaw_t = new_yaw
	yaw = new_yaw
	_pitch_t = pitch
	_pitch = pitch
	_dist_t = dist
	_dist = dist


## `player` = pés do viajante; `vel` em m/s; `partner` = com quem conversa (ou INF);
## `pan` = ponto que uma abertura guiada está mostrando (ou INF).
func follow(player: Vector3, vel: Vector3, partner: Vector3, pan: Vector3, delta: float) -> void:
	if enabled:
		var turn := Input.get_axis("cam_left", "cam_right") + _stick(JOY_AXIS_RIGHT_X)
		_yaw_t -= turn * delta * 2.1
		if first_person():
			_look = clampf(_look - _stick(JOY_AXIS_RIGHT_Y) * delta * 70.0, -LOOK_UP, LOOK_UP)
		else:
			_pitch_t = clampf(_pitch_t + _stick(JOY_AXIS_RIGHT_Y) * delta * 55.0, PITCH.x, PITCH.y)
	_update_mouse(first_person() and enabled and not pan.is_finite())
	_fp = move_toward(_fp, 1.0 if first_person() and not pan.is_finite() else 0.0, delta / 0.38)
	_eye_y = lerpf(_eye_y, player.y, 1.0 - exp(-delta * 10.0))
	_bob = lerpf(_bob, clampf(pace / 5.0, 0.0, 1.0), 1.0 - exp(-delta * 6.0))
	var goal := player + Vector3(0, HEAD, 0)
	if pan.is_finite():
		goal = pan + Vector3(0, 0.9, 0)
	_lead = _lead.lerp(vel * 0.16, 1.0 - exp(-delta * 2.6))
	# de lado o passo é seguido de perto; na vertical a câmera amortece o terreno
	var soft := 1.6 if pan.is_finite() else 9.0
	if stage_zoom > 0.0:
		# o passo da cena já vem suavizado do 2D
		soft = 14.0
		_stage_dist = lerpf(STAGE_DIST / stage_zoom, _stage_dist, exp(-delta * 6.0) if _staged > 0.01 else 0.0)
	_up = lerpf(_up, stage_up, 1.0 - exp(-delta * 1.6)) if stage_zoom > 0.0 and not _cut else stage_up
	_lean = lerpf(_lean, stage_lean, 1.0 - exp(-delta * 1.2)) if stage_zoom > 0.0 and not _cut else stage_lean
	_staged = move_toward(_staged, 1.0 if stage_zoom > 0.0 else 0.0, delta / 1.4)
	if _cut:
		_staged = 1.0 if stage_zoom > 0.0 else 0.0
		_stage_dist = STAGE_DIST / maxf(stage_zoom, 0.1)
		_focus = goal
		_lead = Vector3.ZERO
	var k := 1.0 - exp(-delta * soft)
	_focus.x = lerpf(_focus.x, goal.x + _lead.x, k)
	_focus.z = lerpf(_focus.z, goal.z + _lead.z, k)
	_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-delta * minf(soft, 4.5 if stage_zoom <= 0.0 else 8.0)))
	var s := 1.0 - exp(-delta * 7.0)
	yaw = lerpf(yaw, _yaw_t, s)
	_pitch = lerpf(_pitch, _pitch_t, s)
	_dist = lerpf(_dist, _dist_t, s)
	if partner.is_finite():
		_mid = (player + partner) * 0.5 + Vector3(0, 1.22, 0)
		_face = partner + Vector3(0, partner_eyes, 0)
		if _shot < 0.02:
			# fica do lado de cá da conversa, um pouco de través
			var line := partner - player
			var side := atan2(line.x, line.z)
			var a := wrapf(side + 1.05 - yaw, -PI, PI)
			var b := wrapf(side - 1.05 + PI - yaw, -PI, PI)
			var c := wrapf(side - 1.05 - yaw, -PI, PI)
			var d := wrapf(side + 1.05 + PI - yaw, -PI, PI)
			var best := a
			for q in [b, c, d]:
				if absf(q) < absf(best):
					best = q
			_shot_yaw = yaw + best
	_act = move_toward(_act, 1.0 if _act_on else 0.0, delta / 0.45)
	_shot = move_toward(_shot, 1.0 if partner.is_finite() else 0.0, delta / 0.9)
	_apply(player)


func _stick(axis: JoyAxis) -> float:
	var v := Input.get_joy_axis(0, axis)
	return v if absf(v) > 0.18 else 0.0


func _apply(player: Vector3) -> void:
	var t := _shot * _shot * (3.0 - 2.0 * _shot)
	var y := lerpf(yaw, _shot_yaw, t)
	var p := deg_to_rad(lerpf(_pitch, 9.0, t))
	var d := lerpf(_dist, 3.5, t)
	var f := _focus.lerp(_mid, t)
	# conversa: o quadro sobe um pouco para o texto não cobrir os rostos
	f.y -= 0.34 * t
	if _staged > 0.0:
		var s := _staged * _staged * (3.0 - 2.0 * _staged)
		y = lerp_angle(y, 0.0, s)
		f.x += _lean * s
		p = lerpf(p, deg_to_rad(lerpf(STAGE_PITCH, 13.0, _up)), s)
		d = lerpf(d, _stage_dist * lerpf(1.0, 1.3, _up), s)
	_lift = lerpf(_lift, _over_walls(f, y, p, d), 1.0 if _cut else 0.10)
	_cut = false
	p += _lift
	var dir := Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p))
	var free := _free_distance(f, dir, d)
	# encurta na hora, volta devagar
	_clear = minf(free / d, lerpf(_clear, 1.0, 0.06)) if free / d < _clear else lerpf(_clear, free / d, 0.05)
	var eye := f + dir * d * _clear
	if scene:
		eye.y = maxf(eye.y, scene.height_at(eye.x, eye.z) + 0.45)
	# cena: a ação fica na metade de cima do quadro, livre da legenda
	look_at_from_position(eye, f + Vector3(0, lerpf(-0.12, 0.10, _up) * d * _staged, 0), Vector3.UP)
	fov = FOV_THIRD
	near = 0.12
	if _fp > 0.001:
		_blend_first(player, t)


## Vista dos olhos do viajante, misturada à de fora durante a troca.
func _blend_first(player: Vector3, talk: float) -> void:
	var k := _fp * _fp * (3.0 - 2.0 * _fp)
	var step := sin(gait * TAU * 2.0)
	var sway := sin(gait * TAU)
	var eye := Vector3(player.x, _eye_y + EYES, player.z)
	eye.y += step * 0.020 * _bob
	eye += Vector3(cos(yaw), 0, -sin(yaw)) * sway * 0.012 * _bob
	# os olhos ficam um pouco à frente do eixo do corpo
	eye += Vector3(-sin(yaw), 0, -cos(yaw)) * 0.10
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(_look)) * Basis(Vector3.BACK, sway * 0.0035 * _bob)
	if talk > 0.0 and _face.is_finite():
		b = b.slerp(Basis.looking_at(_face - Vector3(0, 0.16, 0) - eye, Vector3.UP), talk)
	var a := _act * _act * (3.0 - 2.0 * _act) * (1.0 - talk)
	if a > 0.0:
		eye = eye.lerp(_act_eye, a)
		var to := _act_hands - Vector3(0, 0.09, 0) - eye
		if not _act_free and Vector2(to.x, to.z).length() > 0.05:
			b = b.slerp(Basis.looking_at(to, Vector3.UP), a * 0.82)
	global_transform = Transform3D(global_transform.basis.slerp(b, k), global_position.lerp(eye, k))
	fov = lerpf(FOV_THIRD, FOV_FIRST, k)
	near = 0.07


## Quanto a câmera precisa subir (radianos) para nenhum muro ficar entre ela e o viajante.
func _over_walls(from: Vector3, y: float, p: float, d: float) -> float:
	# na cena, casa também não pode tapar a ação: melhor subir do que chegar perto
	var walls := low_walls + blockers if _staged > 0.5 else low_walls
	if walls.is_empty() or _fp > 0.99:
		return 0.0
	var up := 0.0
	from.y -= 0.7   # a cintura também tem de aparecer, não só a cabeça
	while p + up < MAX_OVER:
		var a := p + up
		var to := from + Vector3(sin(y) * cos(a), sin(a), cos(y) * cos(a)) * d
		var hit := false
		for b in walls:
			if not b.has_point(from) and b.intersects_segment(from, to) != null:
				hit = true
				break
		if not hit:
			return up
		up += 0.07
	return up


func _free_distance(from: Vector3, dir: Vector3, d: float) -> float:
	var best := d
	for b in blockers:
		if b.has_point(from):
			continue
		var hit: Variant = b.intersects_segment(from, from + dir * d)
		if hit != null:
			best = minf(best, maxf(from.distance_to(hit) - 0.35, 0.9))
	return best
