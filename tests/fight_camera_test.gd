extends SceneTree

const FightConfig := preload("res://scripts/fishing/fight_settings.gd")
const Controls := preload("res://scripts/fishing/fight_controls.gd")
const SwimRun := preload("res://scripts/fishing/fish_run.gd")
const ScreenMotion := preload("res://scripts/fishing/fish_screen_motion.gd")
const LinePressure := preload("res://scripts/fishing/line_control.gd")

var failures := 0
var camera := Camera3D.new()
var cfg := FightConfig.new()

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _view(yaw: float = 0., distance: float = 6.) -> void:
	camera.position = Vector3(sin(yaw) * distance, 4., cos(yaw) * distance)
	camera.look_at(Vector3.ZERO)

func _run() -> void:
	root.add_child(camera)
	for fps in [30, 60, 120]:
		_check_pan(1. / fps)
		_check_orbit(1. / fps)
		_check_filter(1. / fps)
	camera.free()
	if failures == 0: print("Fishing camera compensation passed")
	quit(1 if failures else 0)

func _check_pan(dt: float) -> void:
	var run := SwimRun.new()
	var tracker := run.screen_motion
	var step := Vector3.RIGHT * 2. * dt
	_view()
	tracker.sample(-step, Vector3.ZERO, camera, dt, cfg)
	var start := camera.unproject_position(Vector3.ZERO)
	camera.position += 3. * step
	check(camera.unproject_position(step).x < start.x, "Pan overtakes the fish")
	var target := tracker.sample(Vector3.ZERO, step, camera, dt, cfg)
	check(target.dot(Vector2.RIGHT) > .999, "Camera drift must not reverse rightward swimming")
	cfg.compensacao_camera = 0.
	camera.position += 3. * step
	target = tracker.sample(step, 2. * step, camera, dt, cfg)
	check(target.dot(Vector2.LEFT) > .999, "Zero compensation follows raw screen displacement")
	cfg.compensacao_camera = 100.
	_view(1.4, 3.)
	target = tracker.sample(2. * step, 2. * step, camera, dt, cfg)
	check(target.is_zero_approx() and tracker.quiet, "Orbit and zoom alone cannot demand input")
	var line := LinePressure.new()
	line.step(cfg, run, 52., false, false, false, 1.)
	check(line.tension_rate == 0. and line.drag_rate == 0., "No directional penalty at rest")
	line.step(cfg, run, 10., true, false, false, 1.)
	check(line.tension_rate > 0., "Can still recover slack")
	run.stop()
	check(not tracker.quiet and tracker.direction.is_zero_approx(), "Clear motion between runs")

func _check_orbit(dt: float) -> void:
	var f := FishingSystem.new()
	f.combate = cfg
	f.current_state = FishingSystem.State.BATTLE
	f.battle_fish_dir = 1
	f.corrida.heading = Vector2.RIGHT
	var tracker := f.corrida.screen_motion
	var step := Vector3.RIGHT * 3. * dt
	_view()
	tracker.sample(-step, Vector3.ZERO, camera, dt, cfg)
	_view(PI * .5, 4.)
	f.corrida.target = tracker.sample(Vector3.ZERO, step, camera, dt, cfg)
	f._step_direction(dt, Vector2.RIGHT, false)
	var b := f.get_battle_hud_snapshot()
	check(b.target.dot(Vector2.DOWN) > .999, "New view must take effect immediately")
	check(Controls.hint(b, cfg, false).ends_with("S"), "Hint follows the current view")
	check(b.alignment >= .8 and f.battle_is_relieving, "Accept the old angle briefly after camera rotation")
	var point := step
	for i in ceili(cfg.tolerancia_camera / dt) + 1:
		f.corrida.target = tracker.sample(point, point + step, camera, dt, cfg)
		point += step
	f._step_direction(dt, Vector2.RIGHT, false)
	check(f.battle_wrong_tilt and f.corrida.alignment < 0., "Camera grace expires")
	f._step_direction(dt, Vector2.DOWN, false)
	check(f.corrida.alignment == 1., "Current input matches the hint")
	f.corrida.target = tracker.sample(point, point, camera, dt, cfg)
	f._step_direction(dt, Vector2.LEFT, false)
	b = f.get_battle_hud_snapshot()
	check(not b.wrong_tilt and not b.is_relieving and Controls.hint(b, cfg, false) == "Aguarde o movimento", "No spurious D key")
	f.free()

func _check_filter(dt: float) -> void:
	var tracker := ScreenMotion.new()
	var step := Vector3.RIGHT * 3. * dt
	_view()
	tracker.sample(-step, Vector3.ZERO, camera, dt, cfg)
	var diagonal := step + Vector3.FORWARD * 2. * dt
	var target := tracker.sample(Vector3.ZERO, diagonal, camera, dt, cfg)
	var raw := camera.unproject_position(diagonal) - camera.unproject_position(Vector3.ZERO)
	var lag := absf(rad_to_deg(target.angle_to(raw)))
	check(lag > 0. and lag <= cfg.atraso_maximo + .01, "Smooth minor turns without excessive lag")
	check(tracker.protected_direction.is_zero_approx(), "Fish turns do not grant camera grace")
	target = tracker.sample(diagonal, Vector3.ZERO, camera, dt, cfg)
	check(target.dot(-raw.normalized()) > .999, "No intermediate command on a reversal")
	target = tracker.sample(Vector3.ZERO, step * .001, camera, dt, cfg)
	check(target.is_zero_approx(), "Ignore tiny movements at every frame rate")
