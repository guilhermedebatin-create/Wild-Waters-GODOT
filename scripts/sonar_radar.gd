extends Control
class_name SonarRadarWidget

# Sonar gráfico de perfil vertical da coluna d'água (portado de drawDepthSonar em fishing.js)
var _snap: Dictionary = {}
var _in_water: bool = false
var _bobber_depth: float = 0.0
var _anim_t: float = 0.0

func set_sonar_data(snap: Dictionary, in_water: bool, bobber_depth: float, anim_t: float) -> void:
	_snap = snap
	_in_water = in_water
	_bobber_depth = bobber_depth
	_anim_t = anim_t
	queue_redraw()

func _map_y(val_y: float, top_y: float, bot_y: float) -> float:
	var ay: float = clampf(-val_y, 0.0, 4.6)
	if ay <= 0.85:
		var t_top: float = ay / 0.85
		return lerpf(top_y, lerpf(top_y, bot_y, 0.48), t_top)
	var t_deep: float = clampf((ay - 0.85) / 3.75, 0.0, 1.0)
	return lerpf(lerpf(top_y, bot_y, 0.48), bot_y - 3.0, t_deep)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 16.0 or h < 16.0:
		return

	var top_y: float = 10.0
	var bot_y: float = h - 12.0
	var cx: float = w * 0.5

	# Fundo abissal e estratos de profundidade estilo PS1
	draw_rect(Rect2(0.0, 0.0, w, h), Color(0.018, 0.082, 0.141, 0.96), true)
	var h_band1: float = (bot_y - top_y) * 0.30
	var h_band2: float = (bot_y - top_y) * 0.30
	var h_band3: float = (bot_y - top_y) * 0.40
	draw_rect(Rect2(2.0, top_y, w - 4.0, h_band1), Color(0.047, 0.290, 0.431, 0.90), true)
	draw_rect(Rect2(2.0, top_y + h_band1, w - 4.0, h_band2), Color(0.027, 0.220, 0.355, 0.92), true)
	draw_rect(Rect2(2.0, top_y + h_band1 + h_band2, w - 4.0, h_band3), Color(0.024, 0.145, 0.255, 0.96), true)

	# Superfície ondulada e leito rochoso no fundo
	draw_rect(Rect2(2.0, top_y - 1.0, w - 4.0, 2.0), Color(0.49, 0.83, 0.99, 0.72), true)
	draw_rect(Rect2(0.0, bot_y, w, h - bot_y), Color(0.11, 0.10, 0.09, 0.98), true)
	for rx in range(2, int(w) - 6, 10):
		var bump: float = 3.0 if (rx % 20 == 2) else 1.5
		draw_rect(Rect2(float(rx), bot_y - bump, 7.0, 3.0 + bump), Color(0.27, 0.25, 0.24, 0.95), true)

	# Divisórias tracejadas (Superfície / Meia-Água / Fundo)
	var y_mid: float = _map_y(-0.45, top_y, bot_y)
	var y_deep: float = _map_y(-1.25, top_y, bot_y)
	for dx in range(6, int(w) - 6, 8):
		draw_line(Vector2(float(dx), y_mid), Vector2(float(dx) + 4.0, y_mid), Color(0.40, 0.91, 0.98, 0.28), 1.0)
		draw_line(Vector2(float(dx), y_deep), Vector2(float(dx) + 4.0, y_deep), Color(0.40, 0.91, 0.98, 0.24), 1.0)

	# Eixo central vertical e faixa da isca equipada na borda esquerda
	draw_line(Vector2(cx, top_y), Vector2(cx, bot_y), Color(0.22, 0.74, 0.97, 0.24), 1.0)
	var lure_min_y: float = float(_snap.get("lure_min_y", -0.60))
	var lure_max_y: float = float(_snap.get("lure_max_y", 0.05))
	var lure_col: Color = _snap.get("lure_tint", Color(0.42, 0.92, 1.0))
	var ly_top: float = _map_y(lure_max_y, top_y, bot_y)
	var ly_bot: float = _map_y(lure_min_y, top_y, bot_y)
	draw_rect(Rect2(2.0, ly_top, 4.0, maxf(6.0, ly_bot - ly_top)), Color(lure_col.r, lure_col.g, lure_col.b, 0.85), true)

	# Varredura horizontal do pulso do sonar
	var sweep_x: float = fmod(_anim_t * 68.0, w - 8.0) + 4.0
	draw_line(Vector2(sweep_x, top_y), Vector2(sweep_x, bot_y), Color(0.22, 0.96, 0.88, 0.16), 2.0)

	# Linha e ponto da boia/isca quando lançada na água
	if _in_water:
		var bob_y_px: float = _map_y(-absf(_bobber_depth), top_y, bot_y)
		draw_line(Vector2(cx, top_y), Vector2(cx, bob_y_px), Color(0.95, 0.98, 1.0, 0.65), 1.5)
		draw_circle(Vector2(cx, bob_y_px), 4.0, lure_col)
		draw_arc(Vector2(cx, bob_y_px), 7.5 + sin(_anim_t * 4.5) * 1.5, 0.0, TAU, 16, Color(lure_col.r, lure_col.g, lure_col.b, 0.42), 1.2)

	# Blips dos peixes na coluna d'água (cor por raridade + destaque alvo/zona)
	var range_m: float = maxf(8.0, float(_snap.get("range_m", 22.0)))
	var blips: Array = _snap.get("radar_blips", _snap.get("blips", []))
	var blink_on: bool = fmod(_anim_t, 0.28) < 0.14
	for b_raw in blips:
		var b: Dictionary = b_raw
		var dx: float = float(b.get("dx", 0.0))
		var dz: float = float(b.get("dz", 0.0))
		var rel: float = dx if absf(dx) >= absf(dz) else dz
		var fx: float = clampf(cx + (clampf(rel, -range_m, range_m) / range_m) * (cx - 10.0), 9.0, w - 9.0)
		var fy: float = _map_y(float(b.get("y", -float(b.get("depth", 0.5)))), top_y, bot_y)
		var stype: String = str(b.get("type", "COMUM"))
		var is_target: bool = bool(b.get("is_target", false))
		var in_zone: bool = bool(b.get("in_zone", false))

		var col: Color = Color(0.73, 0.90, 0.99)
		var rad: float = 3.0
		if stype == "RARO":
			col = Color(0.26, 0.88, 1.0)
			rad = 3.6
		elif stype == "ÚNICO":
			col = Color(0.92, 0.52, 1.0)
			rad = 4.2
		elif stype == "LENDÁRIO":
			col = Color(1.0, 0.85, 0.24)
			rad = 5.0

		if is_target:
			col = Color(1.0, 0.35, 0.45) if blink_on else Color(1.0, 0.92, 0.32)
			draw_arc(Vector2(fx, fy), rad + 3.5, 0.0, TAU, 16, col, 1.5)
		elif in_zone:
			draw_arc(Vector2(fx, fy), rad + 2.2, 0.0, TAU, 12, Color(0.32, 0.98, 0.65, 0.72), 1.2)

		draw_circle(Vector2(fx, fy), rad, col)
		# Pequena cauda direcional PS1
		draw_line(Vector2(fx, fy), Vector2(fx - rad * 1.4, fy), col, 1.5)

	# Borda externa da tela de sonar
	draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), Color(0.26, 0.84, 0.88, 0.68), false, 1.5)
