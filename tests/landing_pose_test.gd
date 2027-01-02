extends SceneTree

const Scene := preload("res://scenes/CanyonSlice.tscn")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _sample_landing(scene: Node3D) -> void:
	var player: PlayerController = scene._player
	var fishing: FishingSystem = scene._fishing
	if player.is_on_boat:
		player.pos = scene._boat_ctrl.get_seat_world_position()
		player.global_position = player.pos
	fishing.current_state = FishingSystem.State.LANDING
	fishing._landing_time = 0.5
	fishing.landing_bank = player.global_position + player.global_basis.z * 0.8 + Vector3.DOWN * 0.2
	player.prepare_landing(fishing.landing_bank, 0.5)
	player.set_fishing_state(fishing.current_state)
	if player.is_on_boat:
		player.update_on_boat(1.0 / 60.0, scene._boat_ctrl.get_seat_world_position(), scene._boat_ctrl.yaw + PI, scene._boat_ctrl.is_turbo_mode)
	else:
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	player._model._anim.advance(1.0 / 60.0)
	player._model._process(1.0 / 60.0)
	var hand := player._model.landing_hand()
	var shaft_end: Vector3 = scene._net.shaft.to_global(Vector3(0.0, 0.5, 0.0))
	_check(scene._net.visible and shaft_end.distance_to(hand) < 0.001, "net handle ends at left palm")
	_check(fishing.landing_grip.distance_to(scene._net.hoop.global_position) < 0.001, "fish target follows net after pose")
	var skeleton := player._model._skeleton
	var right := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
	_check(skeleton.to_global(right * player._model.RIGHT_GRIP).distance_to(player.rod_pivot.global_position) < 0.001, "right hand keeps rod during landing")

func _run() -> void:
	var scene = Scene.instantiate()
	root.add_child(scene)
	await process_frame
	var player: PlayerController = scene._player
	var profile := player.pose_profile.duplicate()
	profile.deslocamento_pier = Vector3(0.0, 0.04, 0.0)
	profile.deslocamento_barco_madeira = Vector3.ZERO
	profile.deslocamento_barco_turbo = Vector3(0.0, 0.0, -0.12)
	player.pose_profile = profile
	player._model.pose_profile = profile
	player.set_rod_equipped(true)
	for prefab in [FilgaiaCatalog.ARTESANAL, FilgaiaCatalog.ESPORTIVA]:
		player.equip_rod(prefab)
		player.is_on_boat = false
		player.pos = scene._pier.to_global(Vector3(0.55, 0.6, 5.1))
		player.global_position = player.pos
		_check(player._is_on_pier(player.pos.x, player.pos.z), "test position is on pier")
		_sample_landing(scene)
		_check(player._model.stance_offset.is_equal_approx(profile.deslocamento_pier), "pier uses visual offset")
		player.pos = Vector3(8.0, scene._terrain_height(8.0, 0.0), 0.0)
		player.global_position = player.pos
		_check(not player._is_on_pier(player.pos.x, player.pos.z), "test position is on land")
		_sample_landing(scene)
		_check(player._model.stance_offset.is_zero_approx(), "land has no pier offset")
		for turbo in [false, true]:
			scene._boat_ctrl.set_turbo_mode(turbo)
			player.is_on_boat = true
			player.boat_mode = PlayerController.BoatMode.FISHING
			var seat: Vector3 = scene._boat_ctrl.get_seat_world_position()
			_sample_landing(scene)
			_check(player.pos.distance_to(seat) < 0.001, "boat offset does not move player collision")
			var expected: Vector3 = profile.deslocamento_barco_turbo if turbo else profile.deslocamento_barco_madeira
			_check(player._model.stance_offset.is_equal_approx(expected), "boat model uses its visual offset")
	scene.free()
	if failures == 0:
		print("Landing pose tests passed")
	quit(1 if failures else 0)
