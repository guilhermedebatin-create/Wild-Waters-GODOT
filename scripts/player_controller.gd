extends Node3D
class_name PlayerController

const Layout := preload("res://scripts/world_layout.gd")

signal step_sfx_requested(on_wood: bool)

const HERO_ATLAS := preload("res://assets/characters/angler_directions.png")
const FISHING_ATLAS := preload("res://assets/characters/angler_fishing.png")
const ACTION_ATLAS := preload("res://assets/characters/angler_actions.png")
const FIGHT_ATLAS := preload("res://assets/characters/angler_fight.png")
const BOAT_FIGHT_ATLAS := preload("res://assets/characters/angler_boat_fight.png")
const FlexibleRod := preload("res://scripts/flexible_rod.gd")
const FRAME_COUNT := 32
const DIRECTION_COUNT := 8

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
var _fishing_load := 0.0
var hero_sprite: Sprite3D
var _holstered_rod: Node3D

var _velocity := Vector3.ZERO
var _stride_phase := 0.0
var _step_distance := 0.0
var _visual_time := 0.0
var _fishing_lean := 0.0
var _reel_motion := 0.0
var _reel_phase := 0.0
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

func setup(terrain_fn: Callable, _toon_shader: Shader) -> void:
	_terrain_fn = terrain_fn
	_build_sprite()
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

func set_fishing_load(tension: float) -> void:
	_fishing_load = clampf(tension, 0.0, 1.0)

func play_interaction() -> void:
	_interaction_left = 0.55

func play_catch_reveal(duration: float = 1.05) -> void:
	_catch_pose_duration = duration
	_catch_pose_left = duration

func stop_catch_reveal() -> void:
	_catch_pose_left = 0.0

func _build_sprite() -> void:
	hero_sprite = Sprite3D.new()
	hero_sprite.name = "AnglerDirectionalSprite"
	hero_sprite.texture = HERO_ATLAS
	hero_sprite.hframes = FRAME_COUNT
	hero_sprite.vframes = DIRECTION_COUNT
	hero_sprite.pixel_size = 0.0145
	hero_sprite.position.y = 0.85
	# Orient explicitly to the camera so the player's yaw never turns the quad edge-on.
	hero_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	hero_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	hero_sprite.shaded = false
	hero_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	add_child(hero_sprite)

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

func _pier_local_xz(x: float, z: float) -> Vector2:
	if _pier_node != null and is_instance_valid(_pier_node):
		var lp: Vector3 = _pier_node.to_local(Vector3(x, _pier_node.global_position.y, z))
		return Vector2(lp.x, lp.z)
	return Vector2(x, z - 3.5)

func _is_on_pier(x: float, z: float) -> bool:
	var lp: Vector2 = _pier_local_xz(x, z)
	var lx: float = lp.x
	var lz: float = lp.y
	if lx >= -0.05 and lx <= 5.45 and lz >= -1.08 and lz <= 1.08:
		return true
	# Passarelas & Mirantes Norte (lz -6.00..4.95) e Sul
	if lx >= 1.22 and lx <= 2.38 and lz >= -5.45 and lz <= 5.05:
		return true
	if lx >= 0.98 and lx <= 2.66 and ((lz >= -6.02 and lz <= -4.45) or (lz >= 4.10 and lz <= 5.58)):
		return true
	return false

func _surface_height_at(x: float, z: float) -> float:
	if _is_on_pier(x, z):
		var lp: Vector2 = _pier_local_xz(x, z)
		var base_y: float = _pier_node.global_position.y if (_pier_node != null and is_instance_valid(_pier_node)) else 0.0
		var deck_y: float = base_y + 0.60
		if lp.x <= 4.15:
			return deck_y
		var ramp_t: float = clampf((lp.x - 4.15) / 1.35, 0.0, 1.0)
		var shore_pt: Vector3 = Vector3(5.5, base_y, lp.y)
		if _pier_node != null and is_instance_valid(_pier_node):
			shore_pt = _pier_node.to_global(shore_pt)
		else:
			shore_pt.z += 3.5
		var end_h: float = float(_terrain_fn.call(shore_pt.x, shore_pt.z))
		return maxf(lerpf(deck_y, end_h, ramp_t), float(_terrain_fn.call(x, z)))
	return float(_terrain_fn.call(x, z))

func _update_visual(delta: float, distance: float, sprinting: bool) -> void:
	_visual_time += delta
	_interaction_left = maxf(0.0, _interaction_left - delta)
	_catch_pose_left = maxf(0.0, _catch_pose_left - delta)
	_hook_pose_left = maxf(0.0, _hook_pose_left - delta)
	var relative := wrapf(yaw - _view_yaw, -PI, PI)
	var direction := posmod(roundi(relative / (PI / 4.0)), DIRECTION_COUNT)
	var pose := 0
	if is_fishing_equipped and rod_cast_anim > 0.0:
		pose = 13 if rod_cast_anim > 0.55 else 14
	elif is_fishing_equipped and is_reeling_anim:
		pose = 15 + posmod(int(_visual_time * 10.0), 3)
	elif is_fishing_equipped and _fishing_state == FishingSystem.State.BATTLE:
		pose = 15
	elif is_fishing_equipped and _fishing_state == FishingSystem.State.CHARGING:
		pose = 12
	elif _interaction_left > 0.0:
		pose = 27 if _interaction_left > 0.39 else (18 if _interaction_left > 0.18 else 28)
	elif is_fishing_equipped and (distance <= 0.0001 or is_on_boat):
		pose = 11
	elif is_on_boat:
		pose = 19
	elif distance > 0.0001:
		pose = (7 if sprinting else 3) + posmod(int(_stride_phase / TAU * 4.0), 4)
	else:
		var idle_cycle := fmod(_visual_time, 4.2)
		pose = 2 if idle_cycle > 4.05 else (1 if idle_cycle > 2.1 and idle_cycle < 3.1 else 0)
	if is_on_boat and pose >= 11 and pose <= 17:
		pose += 9
	elif is_on_boat and _interaction_left > 0.0:
		pose = 29 if pose == 27 else (30 if pose == 18 else 31)
	var use_fishing_atlas := is_fishing_equipped and _fishing_state in [FishingSystem.State.BATTLE, FishingSystem.State.LANDING] and rod_cast_anim <= 0.0
	var action_row := -1
	var action_frame := 0
	if _catch_pose_left > 0.0:
		# Face the camera for the trophy pose, with both hands raised.
		action_row = 16 + (8 if is_on_boat else 0)
		action_frame = clampi(floori((_catch_pose_duration - _catch_pose_left) / (_catch_pose_duration * 0.58) * 7.0), 0, 7)
	elif is_fishing_equipped and rod_cast_anim > 0.0:
		action_row = (8 if is_on_boat else 0) + direction
		action_frame = clampi(floori((1.0 - rod_cast_anim) * 8.0), 0, 7)
	_reel_motion = lerpf(_reel_motion, 1.0 if use_fishing_atlas and is_reeling_anim else 0.0, 1.0 - exp(-12.0 * delta))
	if action_row >= 0:
		if hero_sprite.texture != ACTION_ATLAS:
			hero_sprite.frame = 0
			hero_sprite.texture = ACTION_ATLAS
			hero_sprite.hframes = 8
			hero_sprite.vframes = 32
		hero_sprite.frame_coords = Vector2i(action_frame, action_row)
	elif use_fishing_atlas and _fishing_state == FishingSystem.State.BATTLE and (absf(rod_tilt) > 0.3 or _hook_pose_left > 0.0 or not is_reeling_anim):
		# Quatro sequências desenhadas em oito direções, inclusive sentado.
		_fight_anim_phase = fmod(_fight_anim_phase + delta * 3.0, 1.0)
		var sequence := 3
		var frame := mini(7, floori(_fight_anim_phase * 8.0))
		if _hook_pose_left > 0.0:
			sequence = 2
			frame = clampi(floori((1.0 - _hook_pose_left / 0.46) * 8.0), 0, 7)
		elif absf(rod_tilt) > 0.3:
			sequence = 0 if rod_tilt < 0.0 else 1
		var atlas := BOAT_FIGHT_ATLAS if is_on_boat else FIGHT_ATLAS
		if hero_sprite.texture != atlas:
			hero_sprite.frame = 0
			hero_sprite.texture = atlas
			hero_sprite.hframes = 8
			hero_sprite.vframes = 32
		hero_sprite.frame_coords = Vector2i(frame, sequence * 8 + direction)
	elif use_fishing_atlas:
		_reel_phase = fmod(_reel_phase + delta * 1.75 * TAU * _reel_motion, TAU)
		if hero_sprite.texture != FISHING_ATLAS:
			hero_sprite.frame = 0
			hero_sprite.texture = FISHING_ATLAS
			hero_sprite.hframes = 8
			hero_sprite.vframes = 16
		hero_sprite.frame_coords = Vector2i(mini(7, floori(_reel_phase / TAU * 8.0)), direction + (8 if is_on_boat else 0))
	else:
		_reel_phase = 0.0
		if hero_sprite.texture != HERO_ATLAS:
			hero_sprite.frame = 0
			hero_sprite.texture = HERO_ATLAS
			hero_sprite.hframes = FRAME_COUNT
			hero_sprite.vframes = DIRECTION_COUNT
		hero_sprite.frame_coords = Vector2i(pose, direction)
	var sprite_center := 0.85 - (0.19 if is_on_boat else 0.0)
	if _holstered_rod != null:
		_holstered_rod.position.y = -0.19 if is_on_boat else 0.0
	var camera := get_viewport().get_camera_3d()
	var fishing_battle := is_fishing_equipped and _fishing_state == FishingSystem.State.BATTLE
	_fishing_lean = lerpf(_fishing_lean, rod_tilt if fishing_battle else 0.0, 1.0 - exp(-10.0 * delta))
	if camera != null:
		var camera_basis := camera.global_transform.basis.orthonormalized()
		var lean_angle := -_fishing_lean * (0.27 + _fishing_load * 0.20) + sin(_visual_time * 10.0) * 0.035 * _reel_motion
		var lean_basis := Basis(Vector3.BACK, lean_angle)
		var center := to_global(Vector3(0.0, sprite_center, 0.0))
		# Rotate around the feet in the camera plane.
		center += camera_basis * ((lean_basis * Vector3.UP - Vector3.UP) * 0.72)
		hero_sprite.global_transform = Transform3D(
			camera_basis * lean_basis, center)
	else:
		hero_sprite.position.y = sprite_center
	if rod_pivot != null:
		if _flexible_rod != null:
			var cast_load := sin(rod_cast_anim * PI) * 0.55 if rod_cast_anim > 0.0 else 0.0
			_flexible_rod.update_load(delta, _fishing_load if fishing_battle else cast_load)
		rod_pivot.visible = is_fishing_equipped and _catch_pose_left <= 0.0
		var cast_lift := sin(rod_cast_anim * PI) if rod_cast_anim > 0.0 else 0.0
		var follow_through := sin(rod_cast_anim * TAU) * 0.17 if rod_cast_anim > 0.0 else 0.0
		rod_pivot.rotation.x = -cast_lift * 0.65 + follow_through + sin(_visual_time * 10.0) * 0.08 * _reel_motion
		if _fishing_state == FishingSystem.State.LANDING:
			rod_pivot.rotation.x -= 0.50
		rod_pivot.rotation.z = -rod_tilt * 0.35 if is_fishing_equipped else 0.0
		rod_pivot.rotation.y = _fishing_lean * 0.30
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
	if distance > 0.0001:
		yaw = rotate_toward(yaw, atan2(displacement.x, displacement.z), turn_response * delta)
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
