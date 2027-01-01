extends Node3D
class_name PlayerController

const Layout := preload("res://scripts/world_layout.gd")

signal step_sfx_requested(on_wood: bool)

const PlayerModel := preload("res://scripts/player_model.gd")
const FlexibleRod := preload("res://scripts/flexible_rod.gd")

var pos: Vector3 = Vector3(4.3, 1.32, 3.5)
var yaw: float = -PI * 0.5
@export var walk_speed: float = 5.4
@export var sprint_speed: float = 8.0
@export var acceleration: float = 28.0
@export var braking: float = 38.0
@export var turn_response: float = 12.0

var is_on_boat := false
var is_fishing_equipped := false
var rod_cast_anim := 0.0
var is_reeling_anim := false
var rod_tilt := 0.0
var rod_pivot: Node3D
var rod_tip: Marker3D
var _flexible_rod: FlexibleRod
var landing_progress := 0.
func prepare_landing(point: Vector3, progress: float) -> Vector3:
	landing_progress = progress
	_model.landing_point = point
	return _model.landing_hand()

var _fishing_load := 0.0
var _rod_kick := Vector2.ZERO
var _catch_size := 0.5
var _model: PlayerModel
var _holstered_rod: Node3D

var _velocity := Vector3.ZERO
var _stride_phase := 0.0
var _step_distance := 0.0
var _visual_time := 0.0
var _fishing_lean := 0.0
var _reel_motion := 0.0
var _reel_phase := 0.0
var _aim_active := false
var _aim_yaw := 0.0
var _cast_charge_pose := 0.0
var _catch_pose_left := 0.0
var _catch_pose_duration := 1.05
var _hook_pose_left := 0.0
var _fight_anim_phase := 0.0
var _interaction_left := 0.0
var _view_yaw := 0.0
var _fishing_state: int = 0
var _terrain_fn: Callable
var _pier_node: Node3D
var _colliders: Array = []
enum BoatMode { NAVIGATE, RISING, GRABBING, FISHING, STOWING, SITTING }
var boat_mode := BoatMode.NAVIGATE
const RISE_TIME := .62
const SIT_TIME := .50
const EQUIP_TIME := .22
var _fight_lift := 0.
var _pump := 0.
var _wind := 0.
var _surge := 0.

func set_pull_pose(pull) -> void:
	_pump = pull.lift if pull != null else 0.
	_wind = pull.wind if pull != null else 0.
	_surge = pull.surge if pull != null else 0.

var _boat_phase_time := 0.0
var _locomotion_pose := "walk"
var _interaction_pose := "greeting"

func boat_fishing_locked() -> bool:
	return is_on_boat and (boat_mode != BoatMode.NAVIGATE or is_fishing_equipped)

func can_cast_from_boat() -> bool:
	return not is_on_boat or boat_mode == BoatMode.FISHING

func request_rod_toggle() -> void:
	if not is_on_boat:
		set_rod_equipped(not is_fishing_equipped)
		return
	if boat_mode == BoatMode.NAVIGATE:
		boat_mode = BoatMode.RISING
	elif boat_mode == BoatMode.FISHING:
		boat_mode = BoatMode.STOWING
	else:
		return
	_boat_phase_time = 0.0

func _advance_boat_pose(delta: float) -> void:
	if not is_on_boat:
		return
	_boat_phase_time += delta
	match boat_mode:
		BoatMode.RISING:
			if _boat_phase_time >= RISE_TIME:
				boat_mode = BoatMode.GRABBING
				_boat_phase_time = 0.0
				set_rod_equipped(true)
		BoatMode.GRABBING:
			if _boat_phase_time >= EQUIP_TIME:
				boat_mode = BoatMode.FISHING
				_boat_phase_time = 0.0
		BoatMode.STOWING:
			if _boat_phase_time >= EQUIP_TIME:
				set_rod_equipped(false)
				boat_mode = BoatMode.SITTING
				_boat_phase_time = 0.0
		BoatMode.SITTING:
			if _boat_phase_time >= SIT_TIME:
				boat_mode = BoatMode.NAVIGATE
				_boat_phase_time = 0.0

func setup(terrain_fn: Callable, _toon_shader: Shader) -> void:
	_terrain_fn = terrain_fn
	_build_visual()
	pos.y = float(_terrain_fn.call(pos.x, pos.z))
	position = pos
	rotation.y = yaw

func set_pier_node(pier_node: Node3D) -> void:
	_pier_node = pier_node

func set_colliders(cols: Array) -> void:
	_colliders = cols

func set_rod_equipped(equipped: bool) -> void:
	is_fishing_equipped = equipped
	if rod_pivot != null:
		rod_pivot.visible = equipped
	if _holstered_rod != null:
		_holstered_rod.visible = not equipped

func set_view_yaw(camera_yaw: float) -> void:
	_view_yaw = camera_yaw

func set_fishing_state(state: int) -> void:
	if state == FishingSystem.State.BATTLE and _fishing_state != state:
		_hook_pose_left = 0.46
		_fight_anim_phase = 0.0
	_fishing_state = state

func apply_rod_impulse(lift: float, side: float) -> void:
	_rod_kick = Vector2(lift, side)

func set_fishing_load(tension: float) -> void:
	_fishing_load = clampf(tension, 0.0, 1.0)

func play_interaction(action: String = "") -> void:
	_interaction_pose = "pickup" if action in ["FRAGMENT", "COLLECT", "PICKUP"] else "greeting"
	_interaction_left = 0.9

func play_catch_reveal(duration: float = 1.05, size_ratio: float = 0.5) -> void:
	_catch_size = size_ratio
	_catch_pose_duration = duration
	_catch_pose_left = duration

func stop_catch_reveal() -> void:
	_catch_pose_left = 0.0
	_catch_size = 0.5

func _build_visual() -> void:
	_model = PlayerModel.new()
	_model.name = "PlayerModel"
	add_child(_model)
	_model.pose_updated.connect(_sync_rod_to_hand)

	var shadow := MeshInstance3D.new()
	shadow.name = "GroundShadow"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.31
	disc.bottom_radius = 0.31
	disc.height = 0.008
	disc.radial_segments = 24
	shadow.mesh = disc
	shadow.scale.z = 0.72
	shadow.position.y = 0.018
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(0.10, 0.07, 0.13, 0.28)
	shadow.material_override = shade
	add_child(shadow)

	# Keep a world-space rod tip for the existing fishing and line systems.
	rod_pivot = Node3D.new()
	rod_pivot.name = "RodPivot"
	rod_pivot.position = Vector3(0.23, 1.03, 0.13)
	add_child(rod_pivot)
	var flexible := FlexibleRod.new()
	_flexible_rod = flexible
	rod_pivot.add_child(flexible)
	rod_tip = flexible.tip
	rod_pivot.visible = is_fishing_equipped

	_holstered_rod = Node3D.new()
	_holstered_rod.name = "HolsteredRod"
	add_child(_holstered_rod)
	var a := Vector3(-0.16, 0.69, -0.16)
	var b := Vector3(0.28, 1.58, -0.18)
	var holster_mesh := CylinderMesh.new()
	holster_mesh.top_radius = 0.009
	holster_mesh.bottom_radius = 0.024
	holster_mesh.height = a.distance_to(b)
	holster_mesh.radial_segments = 8
	var holster_shaft := MeshInstance3D.new()
	holster_shaft.mesh = holster_mesh
	holster_shaft.position = (a + b) * 0.5
	holster_shaft.basis = Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.48, 0.26, 0.10)
	holster_shaft.material_override = wood
	_holstered_rod.add_child(holster_shaft)
	_holstered_rod.visible = not is_fishing_equipped

func update_fishing_aim(target: Vector3, visible: bool, state: int, charge: float, delta: float) -> void:
	var track := is_fishing_equipped and visible
	var hold_heading := is_fishing_equipped and state != FishingSystem.State.IDLE
	if track and not _aim_active:
		_aim_yaw = rotation.y
	if track:
		var direction := target - pos
		if Vector2(direction.x, direction.z).length_squared() > 0.01:
			_aim_yaw = rotate_toward(_aim_yaw, atan2(direction.x, direction.z), turn_response * delta)
	_aim_active = track or (hold_heading and _aim_active)
	if _aim_active:
		yaw = _aim_yaw
		rotation.y = yaw
	var desired_charge := charge if state == FishingSystem.State.CHARGING else 0.0
	_cast_charge_pose = lerpf(_cast_charge_pose, desired_charge, 1.0 - exp(-10.0 * delta))
	if _model != null:
		_model.cast_charge = _cast_charge_pose

func _sync_rod_to_hand() -> void:
	if is_fishing_equipped and _model != null and rod_pivot != null:
		rod_pivot.position = to_local(_model.get_rod_grip_world())
		if _flexible_rod != null:
			_flexible_rod.update_reel(_reel_phase)
			if _model.is_supporting_rod():
				_model.reach_rod_support(_flexible_rod.support_point(_reel_motion, _reel_phase))

func _pier_local_xz(x: float, z: float) -> Vector2:
	if _pier_node != null and is_instance_valid(_pier_node):
		var lp: Vector3 = _pier_node.to_local(Vector3(x, _pier_node.global_position.y, z))
		return Vector2(lp.x, lp.z)
	return Vector2(x, z - 3.5)

func _is_on_pier(x: float, z: float) -> bool:
	var lp: Vector2 = _pier_local_xz(x, z)
	return ArtisanalPier.walkable(lp)

func _surface_height_at(x: float, z: float) -> float:
	if _is_on_pier(x, z):
		var lp: Vector2 = _pier_local_xz(x, z)
		var base_y: float = _pier_node.global_position.y if (_pier_node != null and is_instance_valid(_pier_node)) else 0.0
		var deck_y: float = base_y + 0.60
		if lp.x <= ArtisanalPier.RAMP.position.x:
			return deck_y
		var ramp_t: float = clampf((lp.x - ArtisanalPier.RAMP.position.x) / ArtisanalPier.RAMP.size.x, 0.0, 1.0)
		var shore_pt: Vector3 = Vector3(5.5, base_y, lp.y)
		if _pier_node != null and is_instance_valid(_pier_node):
			shore_pt = _pier_node.to_global(shore_pt)
		else:
			shore_pt.z += 3.5
		var end_h: float = float(_terrain_fn.call(shore_pt.x, shore_pt.z))
		return maxf(lerpf(deck_y, end_h, ramp_t), float(_terrain_fn.call(x, z)))
	return float(_terrain_fn.call(x, z))

func _update_visual(delta: float, distance: float, sprinting: bool) -> void:
	_advance_boat_pose(delta)
	_visual_time += delta
	_interaction_left = maxf(0.0, _interaction_left - delta)
	_catch_pose_left = maxf(0.0, _catch_pose_left - delta)
	_hook_pose_left = maxf(0.0, _hook_pose_left - delta)
	_rod_kick *= exp(-9.0 * delta)
	var state := "idle"
	var strength := 0.0
	var fishing_battle := is_fishing_equipped and _fishing_state == FishingSystem.State.BATTLE
	var phase_progress := 0.0
	if is_on_boat and boat_mode in [BoatMode.RISING, BoatMode.SITTING, BoatMode.GRABBING, BoatMode.STOWING]:
		match boat_mode:
			BoatMode.RISING:
				state = "stand_up"
				phase_progress = clampf(_boat_phase_time / RISE_TIME, 0.0, 1.0)
			BoatMode.SITTING:
				state = "sit_down"
				phase_progress = 1.0 - clampf(_boat_phase_time / SIT_TIME, 0.0, 1.0)
			BoatMode.GRABBING, BoatMode.STOWING:
				state = "grab_rod" if boat_mode == BoatMode.GRABBING else "stow_rod"
				phase_progress = clampf(_boat_phase_time / EQUIP_TIME, 0.0, 1.0)
	elif _catch_pose_left > 0.0:
		state = "catch"
		strength = _catch_size
	elif is_fishing_equipped and rod_cast_anim > 0.0:
		state = "cast"
		strength = sin(rod_cast_anim * PI)
	elif _fishing_state == FishingSystem.State.LANDING:
		state = "land"
	elif fishing_battle:
		state = "fight"
		strength = _fishing_load
	elif is_fishing_equipped and _fishing_state == FishingSystem.State.CHARGING:
		state = "cast"
		strength = 0.6
	elif _interaction_left > 0.0:
		state = _interaction_pose
		strength = 0.6
	elif distance > 0.0001 and not is_on_boat:
		state = "run" if sprinting else _locomotion_pose
	elif is_fishing_equipped:
		state = "fishing_idle"
	elif is_on_boat:
		state = "sit"
	_fishing_lean = lerpf(_fishing_lean, rod_tilt if fishing_battle else 0.0, 1.0 - exp(-17.0 * delta))
	var pose_lean := _fishing_lean + _rod_kick.y * 0.65
	if fishing_battle:
		pose_lean = clampf(pose_lean * (.92 + .18 * _fishing_load),-1.12,1.12)
	_reel_phase = fmod(_reel_phase + delta * (5. + 12.*_wind) * _reel_motion, TAU)
	_reel_motion = lerpf(_reel_motion, 1.0 if fishing_battle and is_reeling_anim else 0.0, 1.0 - exp(-12.0 * delta))
	if _model != null:
		var progress := 1.0 - rod_cast_anim if rod_cast_anim > 0.0 else 0.0
		if _fishing_state == FishingSystem.State.CHARGING:
			progress = 0.04 + _cast_charge_pose * 0.30
		if state in ["stand_up", "sit_down", "grab_rod", "stow_rod"]:
			progress = phase_progress
		if state == "land": progress = landing_progress
		_model.pump = _pump
		_model.surge = _surge
		_model.winding = _reel_motion
		_model.update_pose(state, sprinting, is_on_boat, pose_lean, strength, _catch_pose_duration, progress)
	if _holstered_rod != null:
		_holstered_rod.position.y = -0.19 if is_on_boat else 0.0
	if rod_pivot != null:
		if _flexible_rod != null:
			var cast_load := sin(rod_cast_anim * PI) * 0.55 if rod_cast_anim > 0.0 else 0.0
			var load := _fishing_load if fishing_battle else cast_load
			_flexible_rod.side_target = _fishing_lean if fishing_battle else 0.
			_flexible_rod.update_load(delta, clampf(load + absf(_rod_kick.x), 0.0, 1.0))
		rod_pivot.visible = is_fishing_equipped and _catch_pose_left <= 0.0
		var cast_lift := sin(rod_cast_anim * PI) if rod_cast_anim > 0.0 else 0.0
		var follow_through := sin(rod_cast_anim * TAU) * 0.17 if rod_cast_anim > 0.0 else 0.0
		var brace := .14 + .33*_fishing_load + .10*absf(_fishing_lean) + .38*_pump - .10*_surge
		_fight_lift = lerpf(_fight_lift, brace if fishing_battle else 0., 1. - exp(-10. * delta))
		rod_pivot.rotation.x = -.18 - _fight_lift - _cast_charge_pose * 0.95 + cast_lift * 0.32 + follow_through + sin(_reel_phase) * .032 * _reel_motion + .095 * _reel_motion
		if _fishing_state == FishingSystem.State.LANDING:
			rod_pivot.rotation.x += 0.38 * smoothstep(0.,.5,landing_progress)
		rod_pivot.rotation.z = -_fishing_lean * .22 if is_fishing_equipped else 0.0
		rod_pivot.rotation.y = _model.rotation.y if _fishing_state == FishingSystem.State.LANDING else _fishing_lean * .57
		if is_fishing_equipped:
			rod_pivot.rotation.x -= _rod_kick.x
			rod_pivot.rotation.y += _rod_kick.y
			if _fishing_state == FishingSystem.State.WAITING:
				rod_pivot.rotation.x += sin(_visual_time * 2.3) * 0.023
	rod_cast_anim = maxf(0.0, rod_cast_anim - delta * 1.6)

func update_on_foot(delta: float, move_dir: Vector3, sprinting: bool, lock_movement: bool) -> void:
	if is_on_boat:
		return
	var direction := Vector3(move_dir.x, 0.0, move_dir.z).limit_length(1.0)
	var desired := direction * (sprint_speed if sprinting else walk_speed)
	if lock_movement:
		_velocity = Vector3.ZERO
	else:
		var rate := braking if desired.length_squared() < 0.001 else acceleration
		_velocity = _velocity.move_toward(desired, rate * delta)

	var old_pos := pos
	var motion := _velocity * delta
	var steps := maxi(1, ceili(motion.length() / 0.15))
	var step := motion / float(steps)
	for i in range(steps):
		var candidate := pos + step
		if _can_stand_at(candidate.x, candidate.z):
			pos.x = candidate.x
			pos.z = candidate.z
		else:
			if _can_stand_at(pos.x + step.x, pos.z):
				pos.x += step.x
			else:
				_velocity.x = 0.0
			if _can_stand_at(pos.x, pos.z + step.z):
				pos.z += step.z
			else:
				_velocity.z = 0.0

	var displacement := Vector3(pos.x - old_pos.x, 0.0, pos.z - old_pos.z)
	var distance := displacement.length()
	_locomotion_pose = "walk"
	if distance > 0.0001:
		var facing := atan2(displacement.x, displacement.z)
		if get_viewport().get_camera_3d() != null and not sprinting:
			var camera_forward := Vector3(-sin(_view_yaw), 0.0, -cos(_view_yaw))
			var camera_right := Vector3(cos(_view_yaw), 0.0, -sin(_view_yaw))
			var forward_amount := displacement.dot(camera_forward)
			var side_amount := displacement.dot(camera_right)
			if absf(side_amount) > absf(forward_amount) * 1.4 or forward_amount < -absf(side_amount):
				facing = atan2(camera_forward.x, camera_forward.z)
				_locomotion_pose = ("strafe_right" if side_amount > 0.0 else "strafe_left") if absf(side_amount) > absf(forward_amount) * 1.4 else "walk_back"
		yaw = rotate_toward(yaw, facing, turn_response * delta)
	pos.y = lerpf(pos.y, _surface_height_at(pos.x, pos.z), 1.0 - exp(-18.0 * delta))
	position = pos
	rotation.y = yaw
	_stride_phase = fmod(_stride_phase + distance * TAU / (2.0 if sprinting else 1.8), TAU)
	_step_distance += distance
	var step_length := 1.0 if sprinting else 0.9
	if _step_distance >= step_length:
		_step_distance = fmod(_step_distance, step_length)
		step_sfx_requested.emit(_is_on_pier(pos.x, pos.z))
	_update_visual(delta, distance, sprinting)

func update_on_boat(delta: float, seat_world_pos: Vector3, boat_yaw: float) -> void:
	_velocity = Vector3.ZERO
	_step_distance = 0.0
	pos = seat_world_pos
	yaw = boat_yaw
	global_position = seat_world_pos
	rotation.y = boat_yaw
	_update_visual(delta, 0.0, false)
func _can_stand_at(x: float, z: float) -> bool:
	# Walkable either on the pier OR on dry land inside camp bounds (y >= 0.22)
	if not _is_on_pier(x, z):
		if _pier_local_xz(x, z).x < 5.15 and ArtisanalPier.covers(_pier_local_xz(x, z)):
			return false
		if x < -1.0 or x > 30.0 or z < -25.0 or z > 25.0:
			return false
		var h: float = float(_terrain_fn.call(x, z))
		if h < 0.22 or h > 3.6:
			return false
	# Collision checks (circles, AABBs, or OBBs extracted from scene CollisionShape3Ds)
	var player_r: float = 0.34
	for col in _colliders:
		var c: Dictionary = col
		var t: String = str(c.get("type", "circle"))
		if t == "circle":
			var dx: float = x - float(c["x"])
			var dz: float = z - float(c["z"])
			var min_d: float = float(c["r"]) + player_r
			if dx * dx + dz * dz < min_d * min_d:
				return false
		elif t == "ellipse":
			var dx := x - float(c["x"])
			var dz := z - float(c["z"])
			var ex := (dx * float(c["ux"]) + dz * float(c["uz"])) / (float(c["rx"]) + player_r)
			var ez := (dx * float(c["vx"]) + dz * float(c["vz"])) / (float(c["rz"]) + player_r)
			if ex * ex + ez * ez < 1.0:
				return false
		elif t == "box":
			var cx: float = float(c["x"])
			var cz: float = float(c["z"])
			var hx: float = float(c["hx"]) + player_r
			var hz: float = float(c["hz"]) + player_r
			if absf(x - cx) < hx and absf(z - cz) < hz:
				return false
		elif t == "obb":
			var dx: float = x - float(c["x"])
			var dz: float = z - float(c["z"])
			var local_x: float = dx * float(c["rx"]) + dz * float(c["rz"])
			var local_z: float = dx * float(c["fx"]) + dz * float(c["fz"])
			if absf(local_x) < float(c["hx"]) + player_r and absf(local_z) < float(c["hz"]) + player_r:
				return false
	return true
