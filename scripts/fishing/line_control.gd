class_name LineControl
extends RefCounted
## Balanço de pressão e energia. Nenhum acesso a Input, nós, áudio ou UI.
const FightConfig := preload("res://scripts/fishing/fight_settings.gd")
const SwimRun := preload("res://scripts/fishing/fish_run.gd")

var slack_time := 0.
var winding := false
var tension_rate := 0.
var energy_rate := 0.
var drag_rate := 0.
var retrieve_ratio := 0.

func step(cfg: FightConfig, run: SwimRun, tension: float, reel: bool, resting: bool, grace: bool, resistance: float) -> void:
	var p := run.profile
	var control := maxf(0., run.alignment)
	var force := p.forca * resistance
	var quality := cfg.qualidade(tension)
	var low := tension < cfg.ideal_min
	drag_rate = 0.
	retrieve_ratio = 0.
	if resting:
		energy_rate = cfg.recuperacao * (1.35 if low else 1.)
		tension_rate = cfg.pressao_recolher * (1.2 if low else .42 * resistance) if reel else -cfg.alivio * .72
		if reel: retrieve_ratio = 1.
	elif run.incoming:
		# A investida aproxima o peixe. Recolher elimina a folga antes que escape.
		energy_rate = -cfg.desgaste * (.34 + .66 * quality) / p.resistencia
		tension_rate = (cfg.pressao_recolher * (1.30 if low else .32) if reel else -cfg.perda_investida)
		if reel: retrieve_ratio = .80
	elif run.screen_motion.quiet:
		# Sem direção legível, só o recolhimento altera a pressão.
		tension_rate = cfg.pressao_recolher if reel else 0.
		energy_rate = 0.
	else:
		var drive := cfg.tracao * force * (.55 + run.burst * 1.30)
		var opposition := maxf(-run.alignment, 0.)
		var relief := cfg.alivio * control * smoothstep(cfg.ideal_min - 6., cfg.ideal_min + 8., tension)
		# Acima da faixa, um bom ângulo permite retomar o controle mesmo com peixes pesados.
		relief *= 1. + .43 * smoothstep(cfg.ideal_max - 12., cfg.perigo, tension)
		tension_rate = drive * (1. - control * .62) - relief
		if not grace:
			tension_rate += cfg.tracao * force * opposition * 1.28
		elif control < .4:
			tension_rate *= .22
		if reel:
			var braking := .48 if grace and not low else 1.
			tension_rate += cfg.pressao_recolher * (1.08 if low else .88 * force) * (1. + run.burst * .62) * braking
			if control >= .8 and run.burst < .32 and tension < cfg.ideal_max:
				retrieve_ratio = .32 * control
		var effort := .20 + quality * (.16 + .64 * control)
		energy_rate = -cfg.desgaste * effort / p.resistencia
		if tension < cfg.folga: energy_rate = cfg.recuperacao
		if not grace or run.burst > .1:
			drag_rate = cfg.linha_cedida * p.forca * (run.burst * 1.45 + (1. - control) * .7)
	winding = reel and retrieve_ratio > 0.0

func check_slack(dt: float, tension: float, cfg: FightConfig, exempt: bool) -> bool:
	if exempt:
		slack_time = 0.
	elif tension < cfg.folga:
		slack_time += dt
	else:
		slack_time = maxf(0., slack_time - dt * 3.)
	return slack_time >= cfg.tempo_folga
