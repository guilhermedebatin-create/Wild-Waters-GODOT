extends SceneTree

const Controller := preload("res://scripts/player_controller.gd")
const Toon := preload("res://shaders/wa_toon.gdshader")
const PoseProfile := preload("res://scripts/fishing/fishing_pose_profile.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _make_player(profile: Resource = null) -> PlayerController:
	var player: PlayerController = Controller.new()
	if profile != null:
		player.pose_profile = profile
	root.add_child(player)
	player.setup(func(_x: float, _z: float) -> float: return 1.32, Toon)
	player.pos = Vector3(8.0, 1.32, 0.0)
	player.position = player.pos
	return player

func _run() -> void:
	var pose_profile := load("res://data/animacao/pesca_padrao.tres").duplicate() as PoseProfile
	pose_profile.resposta_inclinacao = 4.0
	var lean_results: Array[float] = []
	for fps in [30, 120]:
		var pose_player := _make_player(pose_profile)
		pose_player.set_rod_equipped(true)
		pose_player.set_fishing_state(FishingSystem.State.BATTLE)
		pose_player.rod_tilt = 1.0
		for i in range(fps):
			pose_player.update_on_foot(1.0 / fps, Vector3.ZERO, false, true)
		lean_results.append(pose_player._model._lean)
		_check(pose_player._model.pose_profile == pose_profile, "Scene pose profile must reach the model")
		pose_player.free()
	_check(absf(lean_results[0] - lean_results[1]) < 0.02, "Pose lean must be frame-rate independent")
	var distances: Array[float] = []
	for fps in [30, 120]:
		var player := _make_player()
		for i in range(fps):
			player.update_on_foot(1.0 / fps, Vector3.RIGHT, false, false)
		distances.append(player.pos.x - 8.0)
		_check(absf(angle_difference(player.yaw, PI * 0.5)) < 0.05, "Heading should face movement")
		var stopped := player.pos
		player.update_on_foot(1.0 / fps, Vector3.RIGHT, false, true)
		_check(player.pos.is_equal_approx(stopped), "Locked movement should stop immediately")
		player.free()
	_check(absf(distances[0] - distances[1]) < 0.2, "Walking distance should be similar across frame rates")

	var blocked := _make_player()
	blocked.set_colliders([{"type": "circle", "x": 10.0, "z": 0.0, "r": 0.5}])
	for i in range(120):
		blocked.update_on_foot(1.0 / 60.0, Vector3.RIGHT, true, false)
	_check(blocked.pos.x <= 9.17, "Player should not pass through a collider")
	blocked.set_rod_equipped(true)
	_check(blocked.rod_tip != null and blocked.rod_pivot.visible, "Equipped rod must retain its tip")
	blocked.is_on_boat = true
	blocked.update_on_boat(1.0 / 60.0, Vector3(1.0, 0.6, 2.0), 0.5)
	_check(blocked.pos.is_equal_approx(Vector3(1.0, 0.6, 2.0)), "Boat seating should follow the seat")
	blocked.free()

	var visual := _make_player()
	var model = visual._model
	var animation_player: AnimationPlayer = model._anim
	_check(animation_player != null and model._skeleton != null, "Meshy model must contain a skeleton and animation player")
	_check(animation_player.has_animation("Idle_3") and animation_player.has_animation("game/Walk") and animation_player.has_animation("game/Catch"), "All supplied clips must be available")
	_check(animation_player.has_animation("fishing/FishingIdle") and animation_player.has_animation("fishing/FishingCast") and animation_player.has_animation("fishing/Sitting"), "Retargeted Mixamo clips must be available")
	visual.update_on_foot(1.0 / 60.0, Vector3.RIGHT, false, false)
	_check(model._state == "walk" and animation_player.current_animation == "game/Walk", "Moving should play the 3D walking animation")
	visual.set_rod_equipped(true)
	visual.set_fishing_state(FishingSystem.State.CHARGING)
	visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	_check(model._state == "cast", "Charging should pose the 3D model for casting")
	visual.set_fishing_state(FishingSystem.State.BATTLE)
	visual.rod_tilt = 1.0
	for i in range(30):
		visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	_check(model._state == "fight" and visual._fishing_lean > 0.9, "Battle should lean with right input")
	visual.rod_tilt = -1.0
	for i in range(30):
		visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	_check(visual._fishing_lean < -0.9, "Battle should lean with left input")
	visual.is_on_boat = true
	visual.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
	_check(model._boat and is_equal_approx(model.position.y, -0.12), "Boat pose should align with the deck")
	visual.set_fishing_state(FishingSystem.State.IDLE)
	visual.play_catch_reveal()
	visual.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
	_check(model._state == "catch" and animation_player.current_animation == "game/Catch", "Catch should play the supplied celebration")
	visual.stop_catch_reveal()
	visual.set_rod_equipped(false)
	visual.play_interaction()
	visual.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
	_check(model._state == "greeting", "Interaction should pose the 3D model")
	visual.request_rod_toggle()
	_check(visual.boat_fishing_locked() and not visual.can_cast_from_boat(), "Rising must lock navigation and casting")
	for i in range(120):
		visual.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
	_check(visual.boat_mode == PlayerController.BoatMode.FISHING and visual.is_fishing_equipped, "Rod must be equipped after standing")
	_check(visual.request_boat_drive(), "Drive command must leave fishing stance")
	for i in range(120):
		visual.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
	_check(not visual.boat_fishing_locked() and not visual.is_fishing_equipped, "Stowing must restore navigation")
	visual.free()
	if failures == 0:
		print("Player motion tests passed")
	quit(1 if failures > 0 else 0)
