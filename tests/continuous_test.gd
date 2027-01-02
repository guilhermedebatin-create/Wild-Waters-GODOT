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
	seed(72)
	var f := make_system()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0,5,6)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	f._fish_agents.clear()
	f._bobber_pos = Vector3.ZERO
	f._resume_search()
	check(f._wait_timer >= 2.5 and f._wait_timer <= 6., "Random search delay")
	for i in range(1000):
		f.update_system(.02,i*.02,Vector3(0,2,4),true,false)
		if f._attracted_fish_idx >= 0: break
	check(f._fish_agents.size() == 1, "Spawn once")
	if f._fish_agents.size() == 1:
		var ag: Dictionary = f._fish_agents[0]
		check(not camera.is_position_in_frustum(ag.pos), "Spawn outside camera")
		check(ag.species.type == "COMUM","Common fish")
		for i in range(1100):
			f.update_system(.02,20.+i*.02,Vector3(0,2,4),true,false)
			if f.strike_active: break
		check(f.strike_active,"Fish must reach the lure")
		f._scare_attracted_fish("escape")
		var rod = FilgaiaCatalog.ARTESANAL.instantiate()
		rod.auto_update = false
		root.add_child(rod)
		f.present_rod(rod, .02, 0.)
		check(f.current_state == Fishing.State.WAITING and f._bobber.visible and rod.get_node("DynamicFishingLine").visible, "Keep lure and line")
		rod.free()
		for i in range(800):
			f.update_system(.02,50.+i*.02,Vector3(0,2,4),true,false)
			if f._attracted_fish_idx >= 0: break
		check(f._fish_agents.size()==1 and f._attracted_fish_idx==0,"Reuse swimmer")
		f._start_battle()
		f.battle_hook_slow_timer = 0.
		f.battle_fish_dir = 1
		f.battle_dir_timer = 5.
		f.battle_is_jumping = true
		f.battle_air_t = .4
		f.battle_air_dur = 1.
		f.corrida.profile = f.corrida.profile.duplicate()
		f.corrida.profile.altura_salto = .9
		f.update_system(.02,69.,Vector3(0,2,4),true,false,Vector2.RIGHT)
		check(ag.pos.y > .35, "Jump must clear the surface")
		check(f._bobber_pos.distance_to(ag.node.to_global(ag.mouth)) < .001, "Hook must stay attached during jump")
		var before := f.battle_dist
		check(f.try_jump_crit() and is_equal_approx(before,f.battle_dist),"No teleport on critical")
		ag.yaw = -PI/2.
		var target: Vector3 = ag.pos + Vector3.RIGHT * 5.
		for i in range(13):
			f._move_hooked_fish(ag,1./60.,target)
		check(absf(angle_difference(ag.yaw, PI/2.)) < .25, "Quick change of direction")
		f.battle_tension = 120.
		f._step_battle(.02,70.,Vector3(0,2,4),false,0.)
		check(f.current_state == Fishing.State.WAITING,"Retry after escape")
		f.cancel_fishing()
		check(f.current_state == Fishing.State.IDLE,"Manual cancellation")
	f.free()
	if failures == 0: print("Continuous fishing passed")
	quit(1 if failures else 0)
