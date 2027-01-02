extends Control
## A cena edita o layout. A faixa de acerto vem da mesma configuração usada na luta.
const UI := preload("res://scripts/ui/filgaia_ui.gd")
const Controls := preload("res://scripts/fishing/fight_controls.gd")
@onready var panel: PanelContainer = %Painel
@onready var _tension_label: Label = %TextoTensao
@onready var _tension_bar: ProgressBar = %Tensao
@onready var _tension_fill_sb: StyleBoxFlat = %Tensao.get_theme_stylebox("fill")
@onready var _ideal_zone: ColorRect = %FaixaIdeal
@onready var _energy_label: Label = %TextoEnergia
@onready var _energy_bar: ProgressBar = %Energia
@onready var _fight_hint: Label = %Dica
@onready var _fight_indicator: Control = %Indicador

func _ready() -> void:
	panel.add_theme_stylebox_override("panel", UI.panel_box(UI.JADE))
	hide()

func refresh(fishing: FishingSystem, camera: Camera3D, modal_any: bool, show_sinc: bool, pad: bool) -> void:
	var b_snap := fishing.get_battle_hud_snapshot()
	var in_battle := bool(b_snap.get("visible", false)) and not modal_any
	visible = in_battle
	_fight_indicator.visible = false
	if in_battle:
		var cfg := fishing.combate
		var tension := float(b_snap.tension)
		_tension_bar.value = tension
		_ideal_zone.anchor_left = cfg.ideal_min / 100.
		_ideal_zone.anchor_right = cfg.ideal_max / 100.
		_tension_label.text = "Tensão  %d%%     Ideal  %d–%d%%" % [roundi(tension), cfg.ideal_min, cfg.ideal_max]
		_energy_label.text = "Energia  %d%%      %.1f m" % [roundi(100. * b_snap.energy), b_snap.dist]
		_energy_bar.value = 100. * b_snap.energy
		if tension >= cfg.perigo or tension < cfg.folga:
			_tension_fill_sb.bg_color = Color(.99,.29,.29)
		elif tension < cfg.ideal_min or tension > cfg.ideal_max:
			_tension_fill_sb.bg_color = Color(.98,.73,.28)
		else:
			_tension_fill_sb.bg_color = Color(.21,.88,.64)
		_fight_hint.text = Controls.hint(b_snap, cfg, pad)
		if show_sinc:
			_fight_hint.text = "Reação • siga a sequência"
		elif b_snap.slack > 0. and tension < cfg.folga:
			_fight_hint.text = "Folga! Recolha em %.1f s" % ((1. - b_snap.slack) * cfg.tempo_folga)
		elif b_snap.final_run and cfg.mostrar_indicador:
			_fight_hint.text = "Última arrancada!"
		elif cfg.mostrar_indicador and not str(b_snap.timing).is_empty():
			_fight_hint.text = b_snap.timing
		if not show_sinc and cfg.mostrar_indicador:
			var pos := fishing.get_battle_fish_position()
			if camera != null and not camera.is_position_behind(pos):
				_fight_indicator.show_fight(b_snap, camera.unproject_position(pos), cfg, pad, fishing.teclado)
