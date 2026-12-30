extends SceneTree

const CameraFx := preload("res://scripts/fishing_camera_fx.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var near_points: Array[Vector3] = [Vector3.ZERO, Vector3(1, 0, 0)]
	var far_points: Array[Vector3] = [Vector3(-8, 0, 0), Vector3(8, 0, 0)]
	var near_dist := CameraFx.fit_distance(Vector3.ZERO, Basis.IDENTITY, near_points, 75.0, 16.0 / 9.0)
	var far_dist := CameraFx.fit_distance(Vector3.ZERO, Basis.IDENTITY, far_points, 75.0, 16.0 / 9.0)
	check(far_dist > near_dist, "Wider battles must pull the camera back")
	var obstacle := MeshInstance3D.new()
	obstacle.mesh = BoxMesh.new()
	root.add_child(obstacle)
	obstacle.position = Vector3(0, 0, 5)
	obstacle.transparency = 0.1
	var fx := CameraFx.new()
	var roots: Array[Node] = [obstacle]
	for i in range(30):
		fx.update_occlusion(1.0 / 60.0, true, Vector3(0, 0, 10), near_points, roots)
	check(obstacle.transparency > 0.8, "An occluder must fade during battle")
	for i in range(90):
		fx.update_occlusion(1.0 / 60.0, false, Vector3.ZERO, [], [])
	check(is_equal_approx(obstacle.transparency, 0.1), "Occlusion must restore the original transparency")
	fx.restore()
	obstacle.free()
	if failures == 0:
		print("Fishing camera tests passed")
	quit(1 if failures else 0)
