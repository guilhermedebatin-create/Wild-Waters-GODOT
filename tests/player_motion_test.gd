extends SceneTree

const Controller := preload("res://scripts/player_controller.gd")
const Toon := preload("res://shaders/wa_toon.gdshader")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _make_player() -> PlayerController:
	var player: PlayerController = Controller.new()
	root.add_child(player)
	player.setup(func(_x: float, _z: float) -> float: return 1.32, Toon)
	player.pos = Vector3(8.0, 1.32, 0.0)
	player.position = player.pos
	return player

func _run() -> void:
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
	visual.set_view_yaw(0.0)
	for direction in range(8):
		visual.yaw = direction * PI / 4.0
		visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
		_check(visual.hero_sprite.frame_coords.y == direction, "Each heading must select its own sprite row")
	visual.set_rod_equipped(true)
	visual.set_fishing_state(FishingSystem.State.CHARGING)
	visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	_check(visual.hero_sprite.frame_coords.x == 12, "Charging must use the charge artwork")
	visual.rod_cast_anim = 1.0
	visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	_check(visual.hero_sprite.texture == PlayerController.ACTION_ATLAS and visual.hero_sprite.frame_coords.x == 0, "Casting must use the windup artwork")
	visual.rod_cast_anim = 0.0
	visual.set_fishing_state(FishingSystem.State.BATTLE)
	visual.rod_tilt = 1.0
	visual.is_reeling_anim = true
	for i in range(30):
		visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	_check(visual.hero_sprite.texture == PlayerController.FIGHT_ATLAS, "Right pull must use the new fight artwork")
	_check(visual.hero_sprite.hframes == 8 and visual.hero_sprite.vframes == 32, "Fight artwork must support all directional sequences")
	_check(visual.hero_sprite.frame_coords.y >= 8 and visual.hero_sprite.frame_coords.y < 16, "Right pull must select its sequence")
	_check(visual._fishing_lean > 0.9, "Right input must lean right smoothly")
	visual.rod_tilt = -1.0
	for i in range(30):
		visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	_check(visual._fishing_lean < -0.9, "Left input must reverse the lean")
	_check(visual.hero_sprite.frame_coords.y < 8, "Left pull must select its sequence")
	visual.is_on_boat = true
	visual.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
	_check(visual.hero_sprite.texture == PlayerController.BOAT_FIGHT_ATLAS, "Boat battle must use seated artwork")
	visual.is_reeling_anim = false
	visual.is_on_boat = false
	visual.set_fishing_state(FishingSystem.State.IDLE)
	visual.play_catch_reveal()
	visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	_check(visual.hero_sprite.frame_coords.y >= 16, "Catch reveal must use the raised-arm artwork")
	visual.stop_catch_reveal()
	visual.set_rod_equipped(false)
	visual.play_interaction()
	visual.update_on_foot(1.0 / 60.0, Vector3.ZERO, false, true)
	_check(visual.hero_sprite.frame_coords.x == 27, "Interaction must start with a gesture")
	visual.is_on_boat = true
	visual.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
	_check(visual.hero_sprite.frame_coords.x == 29, "Boat interaction must use seated artwork")
	visual.free()
	if failures == 0:
		print("Player motion tests passed")
	quit(1 if failures > 0 else 0)
