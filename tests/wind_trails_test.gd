extends SceneTree

const WIND := preload("res://scenes/effects/DynamicWindTrails.tscn")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var wind = WIND.instantiate()
	wind.quantidade = 4
	root.add_child(wind)
	check(wind.get_child_count() == 4 and not wind.visible, "Starts hidden with configured count")
	wind.set_strength(1.0)
	var trail := wind.get_child(0) as MeshInstance3D
	var start := trail.position
	wind._process(0.1)
	check(wind.visible and trail.position != start, "Wind moves when active")
	check(trail.mesh != null and trail.material_override is ShaderMaterial, "Trail has geometry and shader")
	wind.set_strength(0.0)
	check(not wind.visible, "Wind hides when weather changes")
	wind.free()
	if failures == 0: print("Wind trails passed")
	quit(1 if failures else 0)
