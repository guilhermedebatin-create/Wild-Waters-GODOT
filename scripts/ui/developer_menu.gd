extends CanvasLayer
## Painel de testes em execução. F10 abre e fecha o painel.

const FilgaiaUI := preload("res://scripts/ui/filgaia_ui.gd")

const GROUPS := {
	"Mundo": [
		{"key": "phase", "label": "Hora do dia", "type": "option", "items": ["Amanhecer", "Dia dourado", "Entardecer", "Noite"]},
		{"key": "fog", "label": "Densidade da névoa", "min": 0.0, "max": 0.02, "step": 0.0001},
		{"key": "sun", "label": "Energia da luz", "min": 0.0, "max": 3.0, "step": 0.01},
		{"key": "exposure", "label": "Exposição", "min": 0.2, "max": 2.0, "step": 0.01},
		{"key": "time_scale", "label": "Velocidade do jogo", "min": 0.25, "max": 2.0, "step": 0.05},
	],
	"Clima": [
		{"key": "weather", "label": "Efeito climático", "type": "option", "items": ["Céu limpo", "Chuva", "Vento", "Chuva de éter"]},
		{"key": "weather_auto", "label": "Alternância automática", "type": "toggle"},
		{"key": "wind_strength", "label": "Intensidade do vento", "min": 0.0, "max": 1.0, "step": 0.01},
	],
	"Visual": [
		{"key": "outline", "label": "Contornos", "type": "toggle"},
		{"key": "ps1", "label": "Visual PS1", "type": "toggle"},
		{"key": "edge_strength", "label": "Força do contorno", "min": 0.0, "max": 1.0, "step": 0.01},
		{"key": "outline_thickness", "label": "Espessura do contorno", "min": 0.5, "max": 2.5, "step": 0.05},
		{"key": "watercolor_wash_strength", "label": "Aquarela · manchas", "min": 0.0, "max": 0.6, "step": 0.01},
		{"key": "watercolor_paper_strength", "label": "Aquarela · papel", "min": 0.0, "max": 0.25, "step": 0.005},
		{"key": "pigment_edge_strength", "label": "Bordas de pigmento", "min": 0.0, "max": 0.6, "step": 0.01},
		{"key": "hatch_strength", "label": "Hachuras", "min": 0.0, "max": 0.5, "step": 0.01},
	],
	"Água": [
		{"key": "wave_amp", "label": "Altura das ondas", "min": 0.0, "max": 0.25, "step": 0.001},
		{"key": "wave_speed", "label": "Velocidade das ondas", "min": 0.2, "max": 3.0, "step": 0.05},
		{"key": "caustic_strength", "label": "Cáusticas", "min": 0.0, "max": 0.6, "step": 0.01},
		{"key": "foam_depth", "label": "Espuma da margem", "min": 0.05, "max": 1.0, "step": 0.01},
		{"key": "depth_distance", "label": "Absorção por profundidade", "min": 0.5, "max": 10.0, "step": 0.1},
		{"key": "ripple", "label": "Gerar ondulação perto do jogador", "type": "action"},
	],
	"Testes": [
		{"key": "fov", "label": "Campo de visão", "min": 25.0, "max": 100.0, "step": 1.0},
		{"key": "camera_distance", "label": "Distância da câmera", "min": 3.2, "max": 36.0, "step": 0.1},
		{"key": "free_camera", "label": "Alternar câmera livre", "type": "action"},
		{"key": "overview", "label": "Vista geral do mapa", "type": "action"},
		{"key": "sonar", "label": "Alternar sonar", "type": "action"},
		{"key": "cancel_fishing", "label": "Cancelar pescaria atual", "type": "action"},
		{"key": "turbo", "label": "Liberar barco turbo · altera progresso", "type": "action", "confirm": true},
		{"key": "golem_reset", "label": "Reiniciar golem · altera progresso", "type": "action", "confirm": true},
	],
	"Áudio": [
		{"key": "music_db", "label": "Volume da música (dB)", "min": -60.0, "max": 6.0, "step": 0.5},
		{"key": "music_mute", "label": "Silenciar música", "type": "toggle"},
		{"key": "master_db", "label": "Volume geral (dB)", "min": -60.0, "max": 6.0, "step": 0.5},
		{"key": "splash_sound", "label": "Testar som de água", "type": "action"},
	],
}

var game: Object
var _panel: PanelContainer
var _tabs: TabContainer
var _stats: Label
var _pause: CheckButton
var _confirm: ConfirmationDialog
var _pending := ""
var _open := false
var _previous_pause := false
var _controls: Dictionary = {}
var _defaults: Dictionary = {}
var _stats_timer := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	_build_ui()
	_sync_controls()
	for key in _controls:
		_defaults[key] = game.call("_dev_get_setting", key)
	_set_open(false)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _confirm != null and _confirm.visible:
			return
		if event.keycode == KEY_F10 or (_open and event.keycode == KEY_ESCAPE):
			_set_open(not _open)
			get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _open

func blocks_gameplay() -> bool:
	return _open and _pause.button_pressed

func _process(delta: float) -> void:
	if not _open:
		return
	_stats_timer -= delta
	if _stats_timer <= 0.0:
		_stats_timer = 0.25
		_stats.text = str(game.call("_dev_status"))
		# A seleção acompanha a alternância automática com o jogo em execução.
		var climate := _controls.get("weather") as OptionButton
		if climate != null:
			climate.select(int(game.call("_dev_get_setting", "weather")))

func _set_open(value: bool) -> void:
	if _open == value:
		_panel.visible = value
		return
	_open = value
	_panel.visible = value
	if value:
		_previous_pause = get_tree().paused
		_pause.set_pressed_no_signal(true)
		get_tree().paused = true
		_sync_controls()
		_stats_timer = 0.0
	else:
		get_tree().paused = _previous_pause

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -680
	_panel.offset_right = -24
	_panel.offset_top = 24
	_panel.offset_bottom = -24
	var style := FilgaiaUI.panel_box()
	style.set_content_margin_all(18)
	_panel.theme = FilgaiaUI.create_theme()
	FilgaiaUI.decorate(_panel)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "Ferramentas de desenvolvimento"
	FilgaiaUI.heading(title, 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fechar"
	close.pressed.connect(func(): _set_open(false))
	header.add_child(close)
	_stats = Label.new()
	_stats.add_theme_color_override("font_color", Color(0.52, 0.85, 0.82))
	column.add_child(_stats)
	_pause = CheckButton.new()
	_pause.text = "Pausar jogo enquanto o painel estiver aberto"
	_pause.toggled.connect(func(on: bool):
		if _open:
			get_tree().paused = _previous_pause or on
	)
	column.add_child(_pause)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_tabs)
	for group in GROUPS:
		var scroll := ScrollContainer.new()
		scroll.name = group
		_tabs.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 13)
		scroll.add_child(list)
		for spec in GROUPS[group]:
			_add_control(list, spec)
	var reset := Button.new()
	reset.text = "Restaurar ajustes iniciais"
	reset.pressed.connect(_reset_settings)
	column.add_child(reset)
	var hint := Label.new()
	hint.text = "F10 ou Esc fecha o painel · ajustes visuais são temporários"
	hint.add_theme_font_size_override("font_size", 14)
	column.add_child(hint)
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Confirmar alteração de progresso"
	_confirm.confirmed.connect(func():
		if _pending != "":
			game.call("_dev_action", _pending)
			_pending = ""
			_sync_controls()
	)
	add_child(_confirm)

func _add_control(parent: VBoxContainer, spec: Dictionary) -> void:
	var key: String = spec["key"]
	var kind: String = spec.get("type", "slider")
	if kind == "action":
		var button := Button.new()
		button.text = spec["label"]
		button.pressed.connect(func():
			if bool(spec.get("confirm", false)):
				_pending = key
				_confirm.dialog_text = str(spec["label"]) + "? Esta ação pode ser salva no jogo."
				_confirm.popup_centered()
			else:
				game.call("_dev_action", key)
				_sync_controls()
		)
		parent.add_child(button)
		return
	if kind == "toggle":
		var toggle := CheckButton.new()
		toggle.text = spec["label"]
		toggle.toggled.connect(func(on: bool):
			game.call("_dev_set_setting", key, on)
			if key == "weather_auto": _sync_controls()
		)
		parent.add_child(toggle)
		_controls[key] = toggle
		return
	if kind == "option":
		var label := Label.new()
		label.text = spec["label"]
		parent.add_child(label)
		var option := OptionButton.new()
		for item in spec["items"]:
			option.add_item(item)
		option.item_selected.connect(func(index: int):
			game.call("_dev_set_setting", key, index)
			_sync_controls()
		)
		parent.add_child(option)
		_controls[key] = option
		return
	var row := VBoxContainer.new()
	parent.add_child(row)
	var caption := Label.new()
	caption.text = spec["label"]
	row.add_child(caption)
	var line := HBoxContainer.new()
	row.add_child(line)
	var slider := HSlider.new()
	slider.min_value = float(spec["min"])
	slider.max_value = float(spec["max"])
	slider.step = float(spec["step"])
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(slider)
	var number := Label.new()
	number.custom_minimum_size.x = 76
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(number)
	slider.set_meta("number", number)
	slider.value_changed.connect(func(v: float):
		number.text = "%.4f" % v if float(spec["step"]) < 0.001 else ("%.3f" % v if float(spec["step"]) < 0.01 else "%.2f" % v)
		game.call("_dev_set_setting", key, v)
	)
	_controls[key] = slider

func _sync_controls() -> void:
	for key in _controls:
		var control: Control = _controls[key]
		var value = game.call("_dev_get_setting", key)
		if control is HSlider:
			control.set_value_no_signal(float(value))
			var number := control.get_meta("number") as Label
			number.text = "%.4f" % float(value) if absf(float(value)) < 0.01 else "%.3f" % float(value)
		elif control is CheckButton:
			control.set_pressed_no_signal(bool(value))
		elif control is OptionButton:
			control.select(int(value))

func _reset_settings() -> void:
	for key in _defaults:
		if _defaults[key] != null:
			game.call("_dev_set_setting", key, _defaults[key])
	_sync_controls()
