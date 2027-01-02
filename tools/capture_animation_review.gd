extends SceneTree
## Captura quadros repetíveis da cena de treino para revisar poses no editor.

const TestScene := preload("res://scenes/fishing/TestarPesca.tscn")

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	var phase := args[0] if args.size() > 0 else "battle"
	var location := clampi(int(args[1]), 0, 3) if args.size() > 1 else 0
	var rod := clampi(int(args[2]), 0, 1) if args.size() > 2 else 0
	var label := args[3] if args.size() > 3 else ""
	var scene = TestScene.instantiate()
	scene.local_pesca = location
	scene.vara = rod
	root.add_child(scene)
	while scene._time_elapsed < 1.25:
		await process_frame
	if phase in ["charge_rear", "charge_front", "cast_mid", "cast_release", "cast_flight"]:
		var fishing: FishingSystem = scene._fishing
		fishing.cancel_fishing()
		fishing.current_state = FishingSystem.State.CHARGING
		fishing.charge_power = 0.05 if phase == "charge_front" else 1.0
		fishing._bobber.visible = true
		fishing._bobber_pos = scene._player.rod_tip.global_position
		scene._player.set_fishing_state(fishing.current_state)
		scene._player._cast_charge_pose = fishing.charge_power
		scene._player._update_visual(0.0, 0.0, false)
		if phase in ["cast_mid", "cast_release", "cast_flight"]:
			fishing.current_state = FishingSystem.State.CAST_WINDUP
			fishing._cast_windup = fishing.windup_seconds * (0.5 if phase == "cast_mid" else 1.0)
			scene._player.set_fishing_state(fishing.current_state)
			scene._player._update_visual(0.0, 0.0, false)
			if phase == "cast_flight":
				fishing.current_state = FishingSystem.State.CAST_FLIGHT
				fishing._cast_t = 0.5
				fishing._cast_duration = 0.6
				fishing._cast_target = scene._player.pos + Vector3(-7.0, 0.08, -2.0)
				scene._player.set_fishing_state(fishing.current_state)
				scene._player._update_visual(0.0, 0.0, false)
		for i in range(2):
			await process_frame
		# Reaplica o quadro pedido após a simulação da cena de treino.
		if phase in ["charge_front", "charge_rear"]:
			fishing.current_state = FishingSystem.State.CHARGING
			scene._player.set_fishing_state(fishing.current_state)
			scene._player._cast_charge_pose = fishing.charge_power
		elif phase in ["cast_mid", "cast_release"]:
			fishing.current_state = FishingSystem.State.CAST_WINDUP
			fishing._cast_windup = fishing.windup_seconds * (0.5 if phase == "cast_mid" else 1.0)
			scene._player.set_fishing_state(fishing.current_state)
			scene._player._release_rod_pitch = deg_to_rad(scene._player.pose_profile.angulo_recuo)
			scene._player._release_body_charge = 1.0
		else:
			fishing.current_state = FishingSystem.State.CAST_FLIGHT
			fishing._cast_t = 0.5
			scene._player.set_fishing_state(fishing.current_state)
		scene._player._update_visual(0.0, 0.0, false)
	elif phase == "landing":
		var fishing: FishingSystem = scene._fishing
		fishing.battle_dist = 0.3
		fishing._update_battle_progress()
		fishing._landing_time = 0.52
		for i in range(4):
			await process_frame
	await RenderingServer.frame_post_draw
	var output_dir := ProjectSettings.globalize_path("res://.godot/animation-review")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var suffix := "-" + label if not label.is_empty() else ""
	var output := output_dir.path_join("%s-%d-%d%s.png" % [phase, location, rod, suffix])
	var error := root.get_texture().get_image().save_png(output)
	print("Animation review: ", output, " (", error, ")")
	scene.free()
	quit(0 if error == OK else 1)
