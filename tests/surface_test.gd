extends SceneTree

const Fishing := preload("res://scripts/fishing_system.gd")
const Toon := preload("res://shaders/wa_toon.gdshader")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func make_system() -> FishingSystem:
	var f: FishingSystem = Fishing.new()
	root.add_child(f)
	var silence := AudioStreamWAV.new()
	f.setup(Toon, func(_x: float, _z: float, _t: float) -> float: return 0.0,
		func(_x: float, _z: float) -> float: return -5.0,
		silence, silence, silence, silence)
	return f

func _run() -> void:
	var f := make_system()
	f.current_state = FishingSystem.State.BATTLE
	f._attracted_fish_idx = 0
	f.rest_pose = 1.
	var ag: Dictionary = f._fish_agents[0]
	var node: Node3D = ag.node
	for fps in [30,60,120]:
		node.rotation = Vector3.ZERO
		ag.yaw = 0.
		node.position = Vector3(0.,-.15,0.)
		ag.pos = node.position
		f._battle_velocity = Vector3.ZERO
		var target := node.to_global(ag.mouth)
		target.y = -.065
		var peak := 0.
		for i in range(fps*3):
			var prev := node.to_global(ag.mouth)
			f._move_hooked_fish(ag,1./fps,target)
			var mouth := node.to_global(ag.mouth)
			check(mouth.distance_to(f._bobber_pos)<.001,"Mouth contact lost")
			if i>fps: peak = maxf(peak,prev.distance_to(mouth))
		print("peak ",fps," fps ",peak)
		check(peak < .002,"Unstable mouth")
		var last_step := Vector3.ZERO
		for i in range(fps*3):
			var prev := node.to_global(ag.mouth)
			f._surface_y = .055*sin(3.*i/fps)
			target.y = f._surface_y - .065
			f._move_hooked_fish(ag,1./fps,target)
			var step := node.to_global(ag.mouth) - prev
			if i > fps and step.distance_to(last_step) > .005:
				check(false,"Wave-induced jitter")
				break
			last_step = step
		f._surface_y = 0.
	f.free()
	if failures==0: print("Surface passed")
	quit(1 if failures else 0)
