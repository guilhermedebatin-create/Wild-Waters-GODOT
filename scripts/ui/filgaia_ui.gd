extends RefCounted
## Shared interface styles for the game HUD and menus.

const INK := Color(0.055, 0.095, 0.085, 0.97)
const PANEL := Color(0.085, 0.145, 0.125, 0.96)
const BRASS := Color(0.78, 0.63, 0.37)
const LIGHT_BRASS := Color(0.96, 0.82, 0.53)
const IVORY := Color(0.94, 0.91, 0.81)
const JADE := Color(0.49, 0.77, 0.66)

static var _heading_font: SystemFont

static func heading(label: Label, font_size: int) -> void:
	if _heading_font == null:
		_heading_font = SystemFont.new()
		_heading_font.font_names = PackedStringArray(["Georgia", "Times New Roman", "Noto Serif"])
		_heading_font.font_weight = 600
	label.add_theme_font_override("font", _heading_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", LIGHT_BRASS)

static func panel_box(accent: Color = BRASS) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL
	box.border_color = accent
	box.set_border_width_all(2)
	box.border_width_top = 3
	box.set_corner_radius_all(2)
	box.set_content_margin_all(12)
	box.shadow_color = Color(0.015, 0.025, 0.02, 0.48)
	box.shadow_size = 4
	box.shadow_offset = Vector2(2, 3)
	return box

static func _button_box(color: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box

static func create_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 20
	for type in ["Label", "Button", "CheckButton", "OptionButton"]:
		theme.set_color("font_color", type, IVORY)
	for type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, _button_box(PANEL, BRASS.darkened(0.20)))
		theme.set_stylebox("hover", type, _button_box(Color(0.15, 0.25, 0.20), LIGHT_BRASS))
		theme.set_stylebox("pressed", type, _button_box(Color(0.20, 0.29, 0.22), BRASS))
		theme.set_stylebox("disabled", type, _button_box(INK, Color(0.28, 0.31, 0.25)))
		var focus := _button_box(Color(0, 0, 0, 0), LIGHT_BRASS)
		focus.draw_center = false
		focus.set_border_width_all(2)
		theme.set_stylebox("focus", type, focus)
		theme.set_color("font_hover_color", type, LIGHT_BRASS)
		theme.set_color("font_pressed_color", type, LIGHT_BRASS)
	theme.set_stylebox("panel", "TabContainer", panel_box())
	theme.set_stylebox("tab_selected", "TabContainer", _button_box(PANEL, BRASS))
	theme.set_stylebox("tab_unselected", "TabContainer", _button_box(INK, Color(0.30, 0.36, 0.27)))
	return theme

static func decorate(panel: PanelContainer) -> void:
	panel.draw.connect(_draw_trim.bind(panel))

static func _draw_trim(panel: PanelContainer) -> void:
	var w := panel.size.x
	var h := panel.size.y
	if w < 30 or h < 24:
		return
	var line := Color(BRASS, 0.43)
	panel.draw_line(Vector2(10, 5), Vector2(w - 10, 5), line, 1)
	panel.draw_line(Vector2(10, h - 5), Vector2(w - 10, h - 5), line, 1)
	for p in [Vector2(7, 7), Vector2(w - 7, 7), Vector2(7, h - 7), Vector2(w - 7, h - 7)]:
		var diamond := PackedVector2Array([p + Vector2(0, -3), p + Vector2(3, 0), p + Vector2(0, 3), p + Vector2(-3, 0)])
		panel.draw_colored_polygon(diamond, BRASS)
