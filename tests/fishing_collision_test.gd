extends SceneTree

const Collision := preload("res://scripts/fish_collision.gd")
const Motion := preload("res://scripts/fishing_motion.gd")
const Audio := preload("res://scripts/fishing_audio.gd")
const Fishing := preload("res://scripts/fishing_system.gd")
const Toon := preload("res://shaders/wa_toon.gdshader")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	check(Motion.aim_band(3.0, 8.0, true) == "GREEN", "Easy aim")
	check(Motion.aim_band(6.5, 8.0, true) == "YELLOW", "Range edge")
	check(Motion.aim_band(8.1, 8.0, true) == "RED", "Out of range")
	check(Motion.aim_band(3.0, 8.0, false) == "RED", "Land is invalid")
	check(not Motion.use_cast_slowdown(6.0) and Motion.use_cast_slowdown(6.01), "Long casts only")
	var a := Collision.capsule(Vector3.ZERO, 0.0, 0.25, 0.15)
	var b := Collision.capsule(Vector3(0.1, 0, 0), 0.0, 0.25, 0.15)
	var push: Vector3 = Collision.separation(a, b, Vector3.RIGHT)
	check(push.length() > 0.19 and push.x < 0.0, "Overlapping fish separate")
	b = Collision.capsule(Vector3(2, 0, 0), 0.0, 0.25, 0.15)
	check(Collision.separation(a, b, Vector3.RIGHT).is_zero_approx(), "Separated fish remain stable")
	check(Audio.CUES.size() == 11 and Audio.CUES["popper"] != Audio.CUES["jigger"], "Distinct audio cues")
	var f: FishingSystem = Fishing.new()
	root.add_child(f)
	var silence := AudioStreamWAV.new()
	f.setup(Toon, func(_x: float, _z: float, _t: float) -> float: return 0.0,
		func(_x: float, _z: float) -> float: return -5.0, silence, silence, silence, silence)
	# Exercise movement, collision and wake pools with the real spawned fish.
	for i in range(45):
		f.update_system(1.0 / 60.0, float(i) / 60.0, Vector3.ZERO, false, false)
	check(f._swim_fx != null, "Swim effects initialized")
	f.free()
	if failures == 0:
		print("Fishing collision tests passed")
	quit(1 if failures else 0)
