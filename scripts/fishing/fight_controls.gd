class_name FightControls
extends RefCounted
## Os eixos, as teclas e o gatilho são configurados no Mapa de Entrada.
const FightConfig := preload("res://scripts/fishing/fight_settings.gd")
const DIRS := [&"pesca_cima", &"pesca_direita", &"pesca_baixo", &"pesca_esquerda"]
const KEYS := ["W", "D", "S", "A"]
const OCTANTS := ["D", "S + D", "S", "S + A", "A", "W + A", "W", "W + D"]
const PAD := ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]

var joy := -1
var analog := false
var _rumble_left := 0.

func observe(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_RIGHT] or absf(event.axis_value) < .2: return
		joy = event.device
		if event.axis != JOY_AXIS_TRIGGER_RIGHT: analog = true
	elif event is InputEventJoypadButton and event.pressed:
		joy = event.device
		if event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]:
			analog = false
	elif (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		joy = -1
		analog = false

func direction(cfg: FightConfig) -> Vector2:
	var v := Input.get_vector("pesca_esquerda","pesca_direita","pesca_cima","pesca_baixo",0.)
	if cfg.apenas_laterais: v.y = 0.
	return v if v.length() >= cfg.zona_morta else Vector2.ZERO

func pulse(delta: float, strength: float) -> void:
	_rumble_left = maxf(0., _rumble_left - delta)
	if _rumble_left > 0. or joy < 0 or strength < .035 or not Input.get_connected_joypads().has(joy): return
	Input.start_joy_vibration(joy, clampf(strength * .6,0.,1.), clampf(strength,0.,1.), .10)
	_rumble_left = .14

static func key_for_event(event: InputEvent) -> String:
	if event is InputEventJoypadMotion: return ""
	for i in DIRS.size():
		if event.is_action_pressed(DIRS[i]): return KEYS[i]
	return ""

static func octant(vector: Vector2) -> int:
	return posmod(roundi(vector.angle() / (PI / 4.)), 8)

static func hint(b: Dictionary, cfg: FightConfig, pad: bool) -> String:
	var reel := "RT" if pad else "Espaço"
	if b.voltaic_charging: return "Alterne ← e →" if pad else "Alterne A e D"
	if b.is_jumping: return ("Crítico   A" if pad else "Crítico   Espaço") if b.jump_window else "Salto"
	if b.heavy_dive or b.runic_shock: return "Solte o recolhimento"
	if b.armor_brace: return "Carapaça   " + (("←" if b.brace_dir < 0 else "→") if pad else ("A" if b.brace_dir < 0 else "D"))
	if b.incoming and b.tension > cfg.ideal_max: return "Solte o recolhimento"
	if b.incoming or b.tension < cfg.folga: return "Recolha a folga   " + reel
	if b.rest or b.stun_timer > 0.: return "Solte o recolhimento" if b.tension > cfg.ideal_max else "Recolha   " + reel
	if b.target.is_zero_approx(): return "Aguarde o movimento"
	var k := octant(b.target)
	if b.tension >= cfg.perigo: return "Alivie   " + (PAD[k] if pad else OCTANTS[k])
	return "Acompanhe   " + (PAD[k] if pad else OCTANTS[k])
