extends Control
## Mostra a manobra na tela, sem interceptar cliques ou cobrir o peixe.
const Controls := preload("res://scripts/fishing/fight_controls.gd")
const FightConfig := preload("res://scripts/fishing/fight_settings.gd")
const INK := Color(.055, .085, .13, .83)
const MINT := Color(.37, 1., .83)
const GOLD := Color(1., .81, .44)
const IVORY := Color(1., .98, .88)

var _snapshot: Dictionary
var _radius := 52.
var _angle := .52
var _text := ""
var _slack_limit := 0.

func show_fight(b: Dictionary, at: Vector2, cfg: FightConfig, pad: bool, digital: bool) -> void:
	visible = cfg.mostrar_indicador
	if not visible: return
	_radius = cfg.raio_indicador
	var edge := Vector2(maxf(_radius + 14., 104.), _radius + 52.)
	position = at.clamp(edge, get_viewport_rect().size - edge)
	_angle = deg_to_rad(cfg.margem(digital))
	_slack_limit = cfg.folga
	_snapshot = b
	_text = Controls.hint(b, cfg, pad)
	queue_redraw()

func _arrow(dir: Vector2, radius: float, tint: Color, scale: float) -> void:
	var p := dir * radius
	var a := dir.rotated(PI*.5) * scale
	var back := dir * scale
	draw_colored_polygon(PackedVector2Array([p + back, p - back + a, p - back*.54, p - back - a]), tint)

func _draw() -> void:
	if _snapshot.is_empty(): return
	var b := _snapshot
	var color := MINT if b.alignment >= .8 else GOLD
	var aim: Vector2 = b.target
	if (b.tension < _slack_limit and not b.armor_brace) or b.incoming or b.rest or b.heavy_dive or b.runic_shock or b.voltaic_charging or b.is_jumping or b.stun_timer > 0.:
		aim = Vector2.ZERO
	if not aim.is_zero_approx():
		draw_arc(Vector2.ZERO, _radius, 0., TAU, 80, Color(.06,.1,.14,.56), 5., true)
		draw_arc(Vector2.ZERO, _radius, aim.angle()-_angle, aim.angle()+_angle, 32, color, 6., true)
		_arrow(aim, _radius + 2., INK, 13.)
		_arrow(aim, _radius + 2., color, 9.)
		if not b.input.is_zero_approx():
			var marker: Vector2 = b.input.normalized() * (_radius - 11.)
			draw_circle(marker, 6., INK, true, -1., true)
			draw_circle(marker, 4., IVORY, true, -1., true)
	if not b.preview.is_zero_approx() and b.tension >= _slack_limit and not b.is_jumping and not b.voltaic_charging:
		_arrow(b.preview, _radius + 13., INK, 8.)
		_arrow(b.preview, _radius + 13., IVORY, 5.)
	var font := get_theme_default_font()
	var w := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var offset := _radius + 31.
	draw_line(Vector2(-w*.5,offset), Vector2(w*.5,offset), INK, 28.)
	for sign_side in [-1.,1.]: draw_circle(Vector2(w*.5*sign_side,offset),14.,INK,true,-1.,true)
	draw_string(font, Vector2(-w*.5, offset+6.), _text, HORIZONTAL_ALIGNMENT_LEFT,-1,17, IVORY)
