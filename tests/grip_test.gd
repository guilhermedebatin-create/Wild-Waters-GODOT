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

func _check_rod_transition(prefab: PackedScene) -> void:
	var p := _make_player()
	p.is_on_boat = true
	p.equip_rod(prefab)
	var profile := p.pose_profile.duplicate()
	profile.sacar_guardar_segundos = 0.36
	p.pose_profile = profile
	p._model.pose_profile = profile
	p.request_rod_toggle()
	for i in range(40):
		p.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
	var previous := p.rod_pivot.global_position
	var saw_partial := false
	for i in range(23):
		p.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
		p._model._anim.advance(1.0 / 60.0)
		p._model._process(1.0 / 60.0)
		var weight := p._model.rod_grip_weight()
		if weight > 0.05 and weight < 0.95:
			saw_partial = true
		_check(p.rod_pivot.global_position.distance_to(previous) < 0.35, "rod jumps while drawing")
		previous = p.rod_pivot.global_position
	_check(saw_partial and p.can_cast_from_boat(), "configurable draw reaches fishing pose")
	p.request_rod_toggle()
	for i in range(23):
		p.update_on_boat(1.0 / 60.0, Vector3.ZERO, 0.0)
		p._model._anim.advance(1.0 / 60.0)
		p._model._process(1.0 / 60.0)
		_check(p.rod_pivot.global_position.distance_to(previous) < 0.35, "rod jumps while stowing")
		previous = p.rod_pivot.global_position
	_check(not p.is_fishing_equipped, "configurable stow returns rod")
	p.free()

func _run() -> void:
	for prefab in [FilgaiaCatalog.ARTESANAL, FilgaiaCatalog.ESPORTIVA]:
		_check_rod_transition(prefab)
	var p := _make_player()
	p.is_on_boat = true
	p.request_rod_toggle()
	for i in range(54):
		p.update_on_boat(1./60.,Vector3.ZERO,0.)
	_check(p.can_cast_from_boat() and p.is_fishing_equipped, "stand within .9s")
	p.set_fishing_state(FishingSystem.State.BATTLE)
	p.set_fishing_load(.82)
	p.is_reeling_anim = true
	for prefab in [FilgaiaCatalog.ARTESANAL, FilgaiaCatalog.ESPORTIVA]:
		p.equip_rod(prefab)
		for i in range(60):
			p.rod_tilt = 1. if i < 30 else -1.
			p.update_on_boat(1./60.,Vector3.ZERO,0.)
			p._model._anim.advance(1./60.)
			p._model._process(1./60.)
			var rod := p._flexible_rod
			var skeleton := p._model._skeleton
			var hand: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("LeftHand"))
			var palm := hand.origin + hand.basis.orthonormalized() * Vector3(0.,.078,.024) * p._model.model_scale
			if i > 12: _check(palm.distance_to(rod.support_point()) < .015, "palm alignment")
			var crank := rod.skeleton.find_bone("Crank")
			var point := rod.skeleton.get_bone_global_rest(crank).affine_inverse() * rod.knob_rest
			var knob := rod.skeleton.to_global(rod.skeleton.get_bone_global_pose(crank) * point)
			_check(rod.support_point().distance_to(knob) < .001, "handle follows skinned crank")
			var right := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
			_check(skeleton.to_global(right * p._model.RIGHT_GRIP).distance_to(p.rod_pivot.global_position) < .001, "right palm")
	_check(p.rod_pivot.rotation.x < -.3, "loaded rod")
	p.request_rod_toggle()
	for i in range(48):
		p.update_on_boat(1./60.,Vector3.ZERO,0.)
	_check(not p.boat_fishing_locked(), "sit within .8s")
	p.free()
	var f := FishingSystem.new()
	root.add_child(f)
	var silence := AudioStreamWAV.new()
	f.setup(Toon,func(_x,_z,_t):return 0.,func(_x,_z):return -5.,silence,silence,silence,silence)
	f._resume_search()
	f._attracted_fish_idx = 0
	f._begin_stalk_for_fish()
	var ag: Dictionary = f._fish_agents[0]
	ag.pos = Vector3(.8,-.4,.2)
	ag.node.position = ag.pos
	f._stalk_nibbles_left = 1
	f._stalk_fakes_left = 1
	var seen := {}
	for i in range(600):
		f.update_system(1./60.,i/60.,Vector3(1,2,4),true,false)
		if f.stalk_stage in ["STRIKE","NIBBLE","FAKE_BITE"]:
			seen[f.stalk_stage] = true
			_check(ag.node.to_global(ag.mouth).distance_to(f._bobber.global_position)<.001,"mouth contact")
		if f.strike_active and f._bite_age > .2: break
	_check(seen.size()==3,"all contact phases")
	f.free()
	if failures==0: print("Grip tests passed")
	quit(1 if failures else 0)
