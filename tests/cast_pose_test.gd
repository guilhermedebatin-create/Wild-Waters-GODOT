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

func _check_cast_grip(player: PlayerController) -> void:
	var skeleton := player._model._skeleton
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
	var palm := skeleton.to_global(hand * player._model.RIGHT_GRIP)
	_check(palm.distance_to(player.rod_pivot.global_position) < 0.015, "casting hand stays on rod handle")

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
		fishing.current_state = FishingSystem.State.CHARGING
		player.set_fishing_state(fishing.current_state)
		player._cast_charge_pose = 0.05
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		var front_tip := player.to_local(player.rod_tip.global_position)
		_check(front_tip.z > 0.0, "rod starts in front of the player")
		_check(absf(player._cast_rod_pitch() - deg_to_rad(player.pose_profile.angulo_inicio)) < 0.001, "charge starts at configured idle angle")
		_check(fishing.is_line_active(), "line is attached during charge")
		_check(fishing._bobber_pos.distance_to(player.rod_tip.global_position) < 0.001, "lure follows rod tip during charge")
		_check(is_zero_approx(player._model.cast_charge), "body begins without recoil")
		player._cast_charge_pose = 1.0
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		var rear_tip := player.to_local(player.rod_tip.global_position)
		_check(rear_tip.z < 0.0, "rod moves behind the player at full charge")
		_check(fishing._bobber_pos.distance_to(player.rod_tip.global_position) < 0.001, "lure follows the rod to the back")
		_check(player.rod_pivot.rotation.x < deg_to_rad(-120.0), "rod rotates through the full casting arc")
		_check(player._model.cast_charge > 0.99 and player._model.cast_arm_charge > 0.99, "body and arms load with the rod")
		_check(player._model.cast_followthrough == 0.0, "followthrough waits for release")
		_check_cast_grip(player)
		fishing.current_state = FishingSystem.State.CAST_WINDUP
		fishing._cast_windup = 0.0
		player.set_fishing_state(fishing.current_state)
		player.rod_cast_anim = 1.0
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(is_equal_approx(player._cast_pose_progress(), player._release_progress), "windup begins at charged pose")
		_check(is_equal_approx(player._cast_rod_pitch(), player._release_rod_pitch), "windup starts at the charged angle")
		_check(is_equal_approx(player._model.cast_charge, player._release_body_charge), "body load is continuous when windup begins")
		fishing._cast_windup = fishing.windup_seconds * 0.5
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(player._cast_pose_progress() < lerpf(player._release_progress, player.pose_profile.ponto_soltura, 0.5), "anticipation holds before acceleration")
		_check(is_zero_approx(player._cast_release_whip()), "rod whip starts near release")
		_check(player._model.cast_arm_charge < player._model.cast_charge, "arms lead the torso during windup")
		_check_cast_grip(player)
		fishing._cast_windup = fishing.windup_seconds
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(is_equal_approx(player._cast_pose_progress(), player.pose_profile.ponto_soltura), "windup reaches release frame")
		_check(is_equal_approx(player._cast_release_whip(), 1.0), "rod is loaded at release")
		_check(is_zero_approx(player._model.cast_charge) and is_zero_approx(player._model.cast_arm_charge), "body unloads at release")
		_check(is_equal_approx(player._model.cast_followthrough, 1.0), "body impulse peaks at release")
		fishing.current_state = FishingSystem.State.CAST_FLIGHT
		fishing._cast_t = 0.0
		player.set_fishing_state(fishing.current_state)
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(is_equal_approx(player._cast_pose_progress(), player.pose_profile.ponto_soltura), "flight starts at same frame")
		_check(fishing._cast_start.distance_to(player.rod_tip.global_position) < 0.001, "lure launches from the rod tip")
		_check(is_equal_approx(player._cast_release_whip(), 1.0), "rod load is continuous across release")
		_check(is_equal_approx(player._model.cast_followthrough, 1.0), "body impulse is continuous across release")
		fishing._cast_t = 0.5
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(is_equal_approx(player._cast_pose_progress(), lerpf(player.pose_profile.ponto_soltura, 1.0, pow(0.5, player.pose_profile.resposta_seguimento))), "flight drives recovery pose")
		_check(player._cast_release_whip() < 0.5, "rod unloads during flight")
		_check(player._model.cast_followthrough < 0.2 and player._model.cast_followthrough > 0.0, "body damps followthrough during flight")
		_check_cast_grip(player)
		fishing._cast_t = 1.0
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		var last_cast_pitch := player.rod_pivot.rotation.x
		fishing.current_state = FishingSystem.State.WAITING
		player.set_fishing_state(fishing.current_state)
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(player._model._state == "fishing_idle", "waiting replaces cast when lure lands")
		_check(is_zero_approx(player._model.cast_followthrough), "followthrough ends before waiting")
		_check(absf(player.rod_pivot.rotation.x - last_cast_pitch) < 0.02, "rod returns to idle without pitch jump")
		fishing.current_state = FishingSystem.State.BATTLE
		player.set_fishing_state(fishing.current_state)
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(player._model.hooking > 0.0, "hook response starts with battle")
		fishing.cancel_fishing()
		# Exercita também a transição física acionada pelo botão, além das poses isoladas.
		fishing.current_state = FishingSystem.State.CHARGING
		fishing.charge_power = 0.72
		fishing._aim_valid = true
		fishing._aim_pos = player.pos + Vector3(0.0, -0.3, 8.0)
		player.set_fishing_state(fishing.current_state)
		player._cast_charge_pose = 0.72
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		fishing.handle_action_release(player.rod_tip.global_position)
		_check(fishing.current_state == FishingSystem.State.CAST_WINDUP, "input release enters windup")
		player.set_fishing_state(fishing.current_state)
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(fishing._bobber_pos.distance_to(player.rod_tip.global_position) < 0.001, "real windup keeps lure on tip")
		fishing.update_system(fishing.windup_seconds, 0.0, player.rod_tip.global_position, true, false)
		_check(fishing.current_state == FishingSystem.State.CAST_FLIGHT, "real windup releases lure")
		player.set_fishing_state(fishing.current_state)
		player.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(fishing._cast_start.distance_to(player.rod_tip.global_position) < 0.001, "real flight starts from current tip")
		fishing.cancel_fishing()
	player.free()
	fishing.free()
	if failures == 0:
		print("Cast pose tests passed")
	quit(1 if failures else 0)
