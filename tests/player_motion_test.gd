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
	if failures == 0:
		print("Player motion tests passed")
	quit(1 if failures > 0 else 0)
