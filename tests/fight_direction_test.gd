extends SceneTree

const FightConfig := preload("res://scripts/fishing/fight_settings.gd")
const Controls := preload("res://scripts/fishing/fight_controls.gd")
const SwimRun := preload("res://scripts/fishing/fish_run.gd")
const LinePressure := preload("res://scripts/fishing/line_control.gd")

const DEFAULT: FightConfig = preload("res://data/pesca/batalha.tres")
const TOON := preload("res://shaders/wa_toon.gdshader")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var ids := {}
	for p in DEFAULT.perfis:
		check(p != null and not ids.has(p.especie), "Missing or duplicate species resource")
		ids[p.especie] = true
	for s in FilgaiaCatalog.get_species():
		check(ids.has(StringName(s.id)), "Missing profile for " + str(s.id))
	check(ids.size() == FilgaiaCatalog.get_species().size(), "Unexpected species resource")
	check(DEFAULT.perfil("dorado").impulso > DEFAULT.perfil("carp").impulso, "Species must feel different")
	var cfg: FightConfig = DEFAULT.duplicate()
	cfg.ideal_min = 44.
	check(DEFAULT.ideal_min != cfg.ideal_min and cfg.qualidade(42.) < DEFAULT.qualidade(42.), "Isolated balance")
	check(DEFAULT.qualidade(0.) == 0. and DEFAULT.qualidade(100.) == 0., "High and low tension cost points")
	for degree in 360:
		var heading := Vector2.RIGHT.rotated(deg_to_rad(degree))
		var k := Controls.octant(heading)
		var key := Vector2.RIGHT.rotated(k * PI / 4.)
		check(DEFAULT.alinhamento(heading, key, true) >= .8, "No blind spot at %d" % degree)
		check(DEFAULT.alinhamento(heading, heading, false) == 1., "Precise angle")
		check(DEFAULT.alinhamento(heading, -heading, false) < -.95, "Opposition")
	check(DEFAULT.alinhamento(Vector2.UP, Vector2.UP * .06, false) == 0., "Dead zone")
	check(DEFAULT.alinhamento(Vector2.UP, Vector2.UP.rotated(.86), false) == .4, "Partial relief")
	_check_controls(cfg)
	_check_motion(cfg)
	_check_pressure()
	_check_encounter()
	if failures == 0: print("Directional fishing passed")
	quit(1 if failures else 0)

func _check_controls(cfg: FightConfig) -> void:
	var controls := Controls.new()
	for i in 4:
		var e := InputEventKey.new()
		e.keycode = [KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT][i]
		e.pressed = true
		check(Controls.key_for_event(e) == Controls.KEYS[i], "Arrow binding %d" % i)
		var button := InputEventJoypadButton.new()
		button.device = 3
		button.button_index = [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT][i]
		button.pressed = true
		check(Controls.key_for_event(button) == Controls.KEYS[i], "D-pad binding %d" % i)
	for pair in [[JOY_AXIS_LEFT_X, .6], [JOY_AXIS_LEFT_Y, -.8], [JOY_AXIS_TRIGGER_RIGHT, .9]]:
		var axis := InputEventJoypadMotion.new()
		axis.device = 3
		axis.axis = pair[0]
		axis.axis_value = pair[1]
		controls.observe(axis)
		Input.parse_input_event(axis)
	Input.flush_buffered_events()
	check(controls.analog and controls.joy == 3, "Device detection")
	check(controls.direction(cfg).distance_to(Vector2(.6, -.8)) < .01, "Analog direction must not snap")
	check(Input.is_action_pressed("pesca_recolher"), "RT retrieves")
	cfg.apenas_laterais = true
	check(controls.direction(cfg).y == 0., "Simplified input")
	cfg.apenas_laterais = false
	for action in Controls.DIRS: Input.action_release(action)
	Input.action_release("pesca_recolher")

func _check_motion(cfg: FightConfig) -> void:
	var run := SwimRun.new(DEFAULT.perfil("dorado"))
	run.next_heading = Vector2.RIGHT
	run.start()
	run.advance(0., 1., cfg, Vector2.UP * 4., Vector2.ZERO, 6.)
	var burst := run.velocity.length()
	run.advance(1., 1., cfg, Vector2.UP * 4., Vector2.ZERO, 6.)
	check(burst > 2.5 * run.velocity.length(), "Burst must be faster than cruising")
	# Ao cruzar o raio com a linha esticada, o mesmo arco não pode inverter de lado.
	var radial := Vector2.UP * 1.55
	for side in [-1, 1]:
		for offset in [-.015, .015]:
			var tangent := SwimRun.along_line(Vector2.UP.rotated(offset), 5., radial, 1.55, side)
			check(radial.cross(tangent) * side > 0., "Stable close-range turn")
	run.next_heading = Vector2.UP.rotated(.32)
	var anticipated := run.prediction(1.,cfg,radial,1.55,false)
	run.start()
	run.advance(0.,1. - cfg.custo_arrancada / run.profile.resistencia,cfg,radial,Vector2.ZERO,1.55)
	check(anticipated.dot(run.velocity.normalized()) > .999, "Preview uses the actual line constraint")
	var camera := Camera3D.new()
	root.add_child(camera)
	for yaw in [0., PI/2., PI, -PI/2.]:
		camera.position = Vector3(sin(yaw)*5.,4.,cos(yaw)*5.)
		camera.look_at(Vector3.ZERO)
		var world := Vector2(cos(yaw), -sin(yaw))
		check(run.screen(world, Vector2.RIGHT, camera, Vector3.ZERO).dot(Vector2.RIGHT) > .999, "Camera-relative right")
		check(run.screen(Vector2(world.y, -world.x), Vector2.RIGHT, camera, Vector3.ZERO).dot(Vector2.UP) > .999, "Camera-relative forward")
	camera.free()

func _check_pressure() -> void:
	var run := SwimRun.new(DEFAULT.perfil("bass"))
	var line := LinePressure.new()
	run.alignment = 1.
	line.step(DEFAULT, run, 60., false, false, false, 1.)
	check(line.tension_rate < 0. and line.energy_rate < 0., "Following tires the fish and relieves pressure")
	var tired := line.energy_rate
	run.alignment = -1.
	line.step(DEFAULT, run, 60., true, false, false, 1.)
	check(line.tension_rate > 0. and line.energy_rate > tired and line.drag_rate > 0., "Opposition risks tension and distance")
	run.incoming = true
	line.step(DEFAULT, run, 40., false, false, false, 1.)
	check(line.tension_rate < 0., "Approach causes slack")
	line.step(DEFAULT, run, 12., true, false, false, 1.)
	check(line.winding and line.tension_rate > 0., "Retrieve incoming slack")
	for fps in [30, 60, 120]:
		var dt: float = 1./fps
		line.slack_time = 0.
		for i in fps:
			check(not line.check_slack(dt, 3., DEFAULT, false), "Slack grace")
		check(not line.check_slack(.6, 50., DEFAULT, false) and line.slack_time == 0., "Recover slack")
		var frames := 0
		while frames < fps * 4 and not line.check_slack(dt, 4., DEFAULT, false):
			frames += 1
		check(absf(DEFAULT.tempo_folga - frames * dt) <= dt + .0001, "Frame independent slack limit")

func _check_encounter() -> void:
	seed(142)
	var f := FishingSystem.new()
	root.add_child(f)
	var silence := AudioStreamWAV.new()
	f.setup(TOON, func(_x,_z,_t):return 0.,func(_x,_z):return -5.,silence,silence,silence,silence)
	f._attracted_fish_idx = 0
	f._bobber_pos = f.get_battle_fish_position()
	f._cast_start = f._bobber_pos + Vector3(0.,1.,6.)
	f._start_battle()
	var ag: Dictionary = f._fish_agents[0]
	check(f.corrida.profile.especie == StringName(ag.species.id), "Encounter uses linked resource")
	f._events_left = 0
	f.battle_hook_slow_timer = 0.
	f.battle_fish_dir = 0
	f.battle_dir_timer = 4.
	f.battle_tension = 1.
	f.stamina = .15
	for i in 120:
		f._step_battle(1./60.,i/60.,f._cast_start,false,Vector2.ZERO)
		if f.current_state != FishingSystem.State.BATTLE: break
	check(f.current_state == FishingSystem.State.WAITING, "Excess slack releases fish, keeps lure")
	check(f.caught_bag.is_empty() and f.linha.slack_time == 0., "No catch or slack carried over")
	f.free()
