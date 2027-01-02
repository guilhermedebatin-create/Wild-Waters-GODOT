extends SceneTree

const Controller := preload("res://scripts/player_controller.gd")
const Toon := preload("res://shaders/wa_toon.gdshader")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _run() -> void:
	var player: PlayerController = Controller.new()
	root.add_child(player)
	player.setup(func(_x: float, _z: float) -> float: return 1.32, Toon)
	player.set_rod_equipped(true)
	var fishing := FishingSystem.new()
	root.add_child(fishing)
	var silence := AudioStreamWAV.new()
	fishing.setup(Toon, func(_x: float, _z: float, _t: float) -> float: return 0.0,
		func(_x: float, _z: float) -> float: return -5.0,
		silence, silence, silence, silence)
	var paint := ShaderMaterial.new()
	paint.shader = Toon
	player.bind_fishing(fishing, paint)
	for prefab in [FilgaiaCatalog.ARTESANAL, FilgaiaCatalog.ESPORTIVA]:
		player.equip_rod(prefab)
		fishing.current_state = FishingSystem.State.BATTLE
		player.set_fishing_state(fishing.current_state)
		player.set_fishing_load(0.8)
		fishing.pull.surge = 1.0
		fishing.pull.impact = 0.4
		player.set_pull_pose(fishing.pull)
		var right := Vector2(player.global_basis.x.x, player.global_basis.x.z).normalized()
		fishing.corrida.velocity = right * 3.0
		fishing.corrida.burst = 1.0
		for i in range(30):
			player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(player._fish_side > 0.95 and player._fish_pulse > 0.95, "run pulls body toward fish side")
		_check(player._model.fish_side > 0.95, "model receives fish direction")
		player._model._anim.advance(1.0 / 60.0)
		player._model._process(1.0 / 60.0)
		var hips := player._model._skeleton.find_bone("Hips")
		_check(hips >= 0, "angler has pelvis bone for fish pull")
		var pulled_hips := player._model._skeleton.get_bone_pose_rotation(hips) if hips >= 0 else Quaternion.IDENTITY
		fishing.corrida.velocity = -right * 3.0
		var before := player._fish_side
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(absf(player._fish_side - before) < 0.5, "side reversal is smooth")
		for i in range(30):
			player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(player._fish_side < -0.95, "run pulls body toward opposite side")
		var angle := player._flexible_rod.reel_angle
		fishing.line_retrieved.emit(0.5)
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(not is_equal_approx(angle, player._flexible_rod.reel_angle), "crank follows retrieved line")
		fishing.pull.surge = 0.0
		fishing.pull.impact = 0.0
		player.set_pull_pose(fishing.pull)
		fishing.corrida.velocity = Vector2.ZERO
		player.set_fishing_load(0.0)
		for i in range(40):
			player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(absf(player._fish_side) < 0.01 and player._fish_pulse < 0.01, "body settles when force ends")
		player._model._anim.advance(1.0 / 60.0)
		player._model._process(1.0 / 60.0)
		if hips >= 0:
			var resting_hips := player._model._skeleton.get_bone_pose_rotation(hips)
			_check(pulled_hips.angle_to(resting_hips) > 0.03, "pelvis pose reflects fish pull")
		angle = player._flexible_rod.reel_angle
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(is_equal_approx(angle, player._flexible_rod.reel_angle), "crank stops without retrieval")
		fishing.cancel_fishing()
	var response: Array[Vector2] = []
	for fps in [30, 60, 120]:
		player._fish_side = 0.0
		player._fish_pulse = 0.0
		fishing.current_state = FishingSystem.State.BATTLE
		player.set_fishing_state(fishing.current_state)
		fishing.pull.surge = 1.0
		fishing.pull.impact = 0.3
		player.set_pull_pose(fishing.pull)
		var right := Vector2(player.global_basis.x.x, player.global_basis.x.z).normalized()
		fishing.corrida.velocity = right * 3.0
		fishing.corrida.burst = 1.0
		for i in range(fps):
			player.update_on_foot(1.0 / fps, Vector3.ZERO, false, true)
		response.append(Vector2(player._fish_side, player._fish_pulse))
		fishing.cancel_fishing()
	_check(response[0].distance_to(response[1]) < 0.001 and response[1].distance_to(response[2]) < 0.001, "fish pull response matches at 30, 60 and 120 FPS")
	player.free()
	fishing.free()
	if failures == 0:
		print("Fight pose tests passed")
	quit(1 if failures else 0)
