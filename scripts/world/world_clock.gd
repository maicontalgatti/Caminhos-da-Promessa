class_name WorldClock
extends RefCounted
## Horário do dia derivado de GameState.play_time mais o tempo pulado ao
## descansar (flag "clock:offset"); sem campo novo no save.
## Um dia de jogo = DAY_LENGTH segundos reais. Fases: morning, day, evening, night.
## Cores alinhadas a docs/art_bible.md (manhã dourada → meio-dia → tarde → noite).

const DAY_LENGTH := 480.0  # 8 min reais ≈ 1 dia
const OFFSET_FLAG := "clock:offset"

## true só enquanto advance_to pula o tempo: quem anda aparece já no lugar novo.
static var skipping := false

const PHASES := ["morning", "day", "evening", "night"]
const PHASE_LABELS := {
	"morning": "Manhã",
	"day": "Dia",
	"evening": "Tarde",
	"night": "Noite",
}
## Fração do dia em que cada fase começa (ordem: morning → … → night).
const PHASE_START := {
	"morning": 0.0,
	"day": 0.20,
	"evening": 0.55,
	"night": 0.75,
}
const TINTS := {
	"morning": Color("FFE6B8"),
	"day": Color("FFFFFF"),
	"evening": Color("F0B878"),
	"night": Color("5A6496"),
}
## Quadros-chave da luz [fração do dia, fase]: cada fase tem um patamar e a
## passagem entre duas é gradual (o amanhecer termina junto com a virada do dia).
const TINT_KEYS := [[0.0, "morning"], [0.12, "morning"], [0.26, "day"], [0.48, "day"], [0.60, "evening"],
	[0.70, "evening"], [0.80, "night"], [0.93, "night"], [1.0, "morning"]]


## Tempo do mundo em segundos: o de jogo mais o que foi pulado descansando.
static func now() -> float:
	return GameState.play_time + float(GameState.get_flag(OFFSET_FLAG, 0.0))


## Dias completos desde o começo da jornada (0 no primeiro).
static func day_index() -> int:
	return int(floor(now() / DAY_LENGTH))


static func day_progress(play_time: float = -1.0) -> float:
	var t := now() if play_time < 0.0 else play_time
	if DAY_LENGTH <= 0.0:
		return 0.0
	return fposmod(t, DAY_LENGTH) / DAY_LENGTH


static func phase(play_time: float = -1.0) -> String:
	var p := day_progress(play_time)
	var current := "morning"
	for id in PHASES:
		if p + 0.0001 >= float(PHASE_START[id]):
			current = id
	return current


static func phase_label(id: String = "") -> String:
	var pid := id if id != "" else phase()
	return String(PHASE_LABELS.get(pid, pid))


static func tint(play_time: float = -1.0) -> Color:
	var p := day_progress(play_time)
	for i in range(1, TINT_KEYS.size()):
		if p <= float(TINT_KEYS[i][0]):
			var a: Array = TINT_KEYS[i - 1]
			var b: Array = TINT_KEYS[i]
			var from: Color = TINTS[a[1]]
			if a[1] == b[1]:
				return from
			return from.lerp(TINTS[b[1]], smoothstep(0.0, 1.0, (p - float(a[0])) / (float(b[0]) - float(a[0]))))
	return TINTS.morning


static func is_night(play_time: float = -1.0) -> bool:
	return phase(play_time) == "night"


## Segundos até a próxima vez que `phase_id` começa (de agora em diante).
static func seconds_until(phase_id: String) -> float:
	var gap := float(PHASE_START.get(phase_id, 0.0)) - day_progress()
	return (gap if gap > 0.001 else gap + 1.0) * DAY_LENGTH


## Descansar: pula para o começo da próxima fase indicada, sem mexer no tempo de jogo.
static func advance_to(phase_id: String) -> void:
	if not PHASE_START.has(phase_id):
		return
	# Meio segundo além do limiar, para o arredondamento não cair na fase anterior.
	skipping = true
	GameState.set_flag(OFFSET_FLAG, float(GameState.get_flag(OFFSET_FLAG, 0.0)) + seconds_until(phase_id) + 0.5)
	sync_flag()
	Weather.sync_flag()
	skipping = false


## Atualiza a flag `day_phase` quando a fase muda (dispara luz e visible_if).
static func sync_flag() -> String:
	var p := phase()
	if String(GameState.get_flag("day_phase", "")) != p:
		GameState.set_flag("day_phase", p)
	return p
