extends Node3D
class_name PlayerController

signal step_sfx_requested(on_wood: bool)

var pos: Vector3 = Vector3(4.3, 1.32, 3.5)
var yaw: float = -PI * 0.5
var walk_speed: float = 5.4
var sprint_speed: float = 8.0

var is_on_boat: bool = false
var is_fishing_equipped: bool = false
var rod_cast_anim: float = 0.0
var is_reeling_anim: bool = false
var rod_tilt: float = 0.0

var body_root: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var rod_pivot: Node3D
var rod_tip: Marker3D

var _stride_phase: float = 0.0
var _step_cooldown: float = 0.0
var _terrain_fn: Callable
var _pier_node: Node3D
var _colliders: Array = [] # Array of Dictionaries {type: "circle"/"box"/"obb", ...}

func setup(terrain_fn: Callable, toon_shader: Shader) -> void:
	_terrain_fn = terrain_fn
	_build_rig(toon_shader)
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

func _make_mat(toon_shader: Shader, col: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = toon_shader
	m.set_shader_parameter("base_color", col)
	m.set_shader_parameter("use_texture", false)
	m.set_shader_parameter("use_triplanar", false)
	m.set_shader_parameter("shadow_tint", Color(0.28, 0.22, 0.40, 1.0))
	m.set_shader_parameter("hatch_strength", 0.24)
	m.set_shader_parameter("rim_strength", 0.25)
	return m

func _add_part(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = p
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _build_rig(toon_shader: Shader) -> void:
	body_root = Node3D.new()
	add_child(body_root)

	var mat_coat: ShaderMaterial = _make_mat(toon_shader, Color(0.76, 0.30, 0.20))
	var mat_shirt: ShaderMaterial = _make_mat(toon_shader, Color(0.92, 0.85, 0.72))
	var mat_pants: ShaderMaterial = _make_mat(toon_shader, Color(0.24, 0.28, 0.38))
	var mat_leather: ShaderMaterial = _make_mat(toon_shader, Color(0.32, 0.20, 0.12))
	var mat_skin: ShaderMaterial = _make_mat(toon_shader, Color(0.93, 0.76, 0.62))
	var mat_scarf: ShaderMaterial = _make_mat(toon_shader, Color(0.22, 0.58, 0.62))
	var mat_hat: ShaderMaterial = _make_mat(toon_shader, Color(0.42, 0.28, 0.16))
	var mat_brass: ShaderMaterial = _make_mat(toon_shader, Color(0.84, 0.66, 0.28))

	# Legs
	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.11, 0.64, 0.0)
	body_root.add_child(left_leg)
	var leg_mesh: BoxMesh = BoxMesh.new()
	leg_mesh.size = Vector3(0.15, 0.48, 0.16)
	_add_part(left_leg, leg_mesh, mat_pants, Vector3(0.0, -0.24, 0.0))
	var boot_mesh: BoxMesh = BoxMesh.new()
	boot_mesh.size = Vector3(0.17, 0.20, 0.22)
	_add_part(left_leg, boot_mesh, mat_leather, Vector3(0.0, -0.54, 0.02))

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.11, 0.64, 0.0)
	body_root.add_child(right_leg)
	_add_part(right_leg, leg_mesh, mat_pants, Vector3(0.0, -0.24, 0.0))
	_add_part(right_leg, boot_mesh, mat_leather, Vector3(0.0, -0.54, 0.02))

	# Torso + frontier poncho coat + belt
	var torso_mesh: BoxMesh = BoxMesh.new()
	torso_mesh.size = Vector3(0.42, 0.56, 0.24)
	_add_part(body_root, torso_mesh, mat_shirt, Vector3(0.0, 0.94, 0.0))
	var coat_mesh: BoxMesh = BoxMesh.new()
	coat_mesh.size = Vector3(0.46, 0.48, 0.27)
	_add_part(body_root, coat_mesh, mat_coat, Vector3(0.0, 0.92, 0.0))
	var belt_mesh: BoxMesh = BoxMesh.new()
	belt_mesh.size = Vector3(0.47, 0.08, 0.28)
	_add_part(body_root, belt_mesh, mat_leather, Vector3(0.0, 0.72, 0.0))
	var buckle_mesh: BoxMesh = BoxMesh.new()
	buckle_mesh.size = Vector3(0.10, 0.08, 0.04)
	_add_part(body_root, buckle_mesh, mat_brass, Vector3(0.0, 0.72, 0.145))

	# Scarf
	var scarf_mesh: CylinderMesh = CylinderMesh.new()
	scarf_mesh.top_radius = 0.17
	scarf_mesh.bottom_radius = 0.21
	scarf_mesh.height = 0.12
	_add_part(body_root, scarf_mesh, mat_scarf, Vector3(0.0, 1.21, 0.0))

	# Head & explorer hat
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.17
	head_mesh.height = 0.34
	head_mesh.radial_segments = 14
	head_mesh.rings = 8
	_add_part(body_root, head_mesh, mat_skin, Vector3(0.0, 1.40, 0.0))

	var brim_mesh: CylinderMesh = CylinderMesh.new()
	brim_mesh.top_radius = 0.36
	brim_mesh.bottom_radius = 0.37
	brim_mesh.height = 0.045
	brim_mesh.radial_segments = 16
	_add_part(body_root, brim_mesh, mat_hat, Vector3(0.0, 1.51, 0.0), Vector3(-0.08, 0.0, 0.0))
	var crown_mesh: CylinderMesh = CylinderMesh.new()
	crown_mesh.top_radius = 0.16
	crown_mesh.bottom_radius = 0.20
	crown_mesh.height = 0.18
	crown_mesh.radial_segments = 14
	_add_part(body_root, crown_mesh, mat_hat, Vector3(0.0, 1.61, 0.0), Vector3(-0.08, 0.0, 0.0))
	var band_mesh: CylinderMesh = CylinderMesh.new()
	band_mesh.top_radius = 0.205
	band_mesh.bottom_radius = 0.205
	band_mesh.height = 0.045
	_add_part(body_root, band_mesh, mat_scarf, Vector3(0.0, 1.55, 0.0), Vector3(-0.08, 0.0, 0.0))

	# Arms
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.29, 1.15, 0.0)
	body_root.add_child(left_arm)
	var arm_mesh: BoxMesh = BoxMesh.new()
	arm_mesh.size = Vector3(0.12, 0.44, 0.13)
	_add_part(left_arm, arm_mesh, mat_coat, Vector3(0.0, -0.20, 0.0))

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.29, 1.15, 0.0)
	body_root.add_child(right_arm)
	_add_part(right_arm, arm_mesh, mat_coat, Vector3(0.0, -0.20, 0.0))

	# Fishing rod attached to right arm
	rod_pivot = Node3D.new()
	rod_pivot.position = Vector3(0.0, -0.38, 0.06)
	right_arm.add_child(rod_pivot)
	rod_pivot.visible = false

	var rod_handle: CylinderMesh = CylinderMesh.new()
	rod_handle.top_radius = 0.025
	rod_handle.bottom_radius = 0.032
	rod_handle.height = 0.36
	_add_part(rod_pivot, rod_handle, mat_leather, Vector3(0.0, 0.0, 0.14), Vector3(PI * 0.42, 0.0, 0.0))
	var reel_mesh: CylinderMesh = CylinderMesh.new()
	reel_mesh.top_radius = 0.055
	reel_mesh.bottom_radius = 0.055
	reel_mesh.height = 0.06
	_add_part(rod_pivot, reel_mesh, mat_brass, Vector3(0.0, -0.02, 0.28), Vector3(0.0, 0.0, PI * 0.5))

	var rod_shaft: CylinderMesh = CylinderMesh.new()
	rod_shaft.top_radius = 0.008
	rod_shaft.bottom_radius = 0.020
	rod_shaft.height = 1.65
	_add_part(rod_pivot, rod_shaft, mat_coat, Vector3(0.0, 0.34, 1.02), Vector3(PI * 0.39, 0.0, 0.0))

	rod_tip = Marker3D.new()
	rod_tip.position = Vector3(0.0, 0.62, 1.82)
	rod_pivot.add_child(rod_tip)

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

func update_on_foot(delta: float, move_dir: Vector3, sprinting: bool, lock_movement: bool) -> void:
	if is_on_boat:
		return

	var moved: bool = false
	if not lock_movement and move_dir.length_squared() > 0.001:
		var spd: float = sprint_speed if sprinting else walk_speed
		var step: Vector3 = move_dir.normalized() * spd * delta
		var cand: Vector3 = pos + step

		# Try full step, then axis-sliding
		if _can_stand_at(cand.x, cand.z):
			pos.x = cand.x
			pos.z = cand.z
			moved = true
		else:
			if _can_stand_at(cand.x, pos.z):
				pos.x = cand.x
				moved = true
			elif _can_stand_at(pos.x, cand.z):
				pos.z = cand.z
				moved = true

		# Smoothly face move direction
		var target_yaw: float = atan2(move_dir.x, move_dir.z)
		yaw = lerp_angle(yaw, target_yaw, minf(1.0, delta * 12.0))

	var target_y: float = _surface_height_at(pos.x, pos.z)
	pos.y = lerpf(pos.y, target_y, minf(1.0, delta * 18.0))
	position = pos
	rotation.y = yaw

	# Procedural limb animation
	if moved:
		var speed_mult: float = 11.5 if sprinting else 8.2
		_stride_phase += delta * speed_mult
		var s: float = sin(_stride_phase)
		left_leg.rotation.x = s * 0.58
		right_leg.rotation.x = -s * 0.58
		left_arm.rotation.x = -s * 0.45
		right_arm.rotation.x = (s * 0.25) if not is_fishing_equipped else -0.65
		body_root.position.y = absf(cos(_stride_phase)) * 0.045
		_step_cooldown -= delta
		if _step_cooldown <= 0.0:
			_step_cooldown = 0.28 if sprinting else 0.38
			emit_signal("step_sfx_requested", _is_on_pier(pos.x, pos.z))
	else:
		left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.0, minf(1.0, delta * 12.0))
		right_leg.rotation.x = lerpf(right_leg.rotation.x, 0.0, minf(1.0, delta * 12.0))
		left_arm.rotation.x = lerpf(left_arm.rotation.x, 0.0, minf(1.0, delta * 12.0))
		body_root.position.y = lerpf(body_root.position.y, 0.0, minf(1.0, delta * 12.0))
		var target_r_arm: float = 0.0
		if is_fishing_equipped:
			target_r_arm = -0.82 - sin(Time.get_ticks_msec() * 0.008) * (0.28 if is_reeling_anim else 0.03)
			if rod_cast_anim > 0.0:
				target_r_arm += sin(rod_cast_anim * PI) * 0.95
		right_arm.rotation.x = lerpf(right_arm.rotation.x, target_r_arm, minf(1.0, delta * 14.0))
		var target_tilt_arm: float = (-rod_tilt * 0.42) if is_fishing_equipped else 0.0
		right_arm.rotation.z = lerpf(right_arm.rotation.z, target_tilt_arm, minf(1.0, delta * 14.0))
		if rod_pivot != null:
			rod_pivot.rotation.z = lerpf(rod_pivot.rotation.z, (-rod_tilt * 0.35) if is_fishing_equipped else 0.0, minf(1.0, delta * 14.0))

	if rod_cast_anim > 0.0:
		rod_cast_anim = maxf(0.0, rod_cast_anim - delta * 3.0)

func update_on_boat(delta: float, seat_world_pos: Vector3, boat_yaw: float) -> void:
	pos = seat_world_pos
	yaw = boat_yaw
	global_position = seat_world_pos
	rotation.y = boat_yaw
	# Sitting posture
	left_leg.rotation.x = -0.85
	right_leg.rotation.x = -0.85
	left_arm.rotation.x = lerpf(left_arm.rotation.x, -0.25, minf(1.0, delta * 10.0))
	var target_r_arm: float = -0.85 if is_fishing_equipped else -0.25
	if is_fishing_equipped and is_reeling_anim:
		target_r_arm -= sin(Time.get_ticks_msec() * 0.012) * 0.28
	if rod_cast_anim > 0.0:
		target_r_arm += sin(rod_cast_anim * PI) * 0.95
	right_arm.rotation.x = lerpf(right_arm.rotation.x, target_r_arm, minf(1.0, delta * 14.0))
	right_arm.rotation.z = lerpf(right_arm.rotation.z, (-rod_tilt * 0.42) if is_fishing_equipped else 0.0, minf(1.0, delta * 14.0))
	if rod_pivot != null:
		rod_pivot.rotation.z = lerpf(rod_pivot.rotation.z, (-rod_tilt * 0.35) if is_fishing_equipped else 0.0, minf(1.0, delta * 14.0))
	body_root.position.y = -0.22
	if rod_cast_anim > 0.0:
		rod_cast_anim = maxf(0.0, rod_cast_anim - delta * 3.0)

func _can_stand_at(x: float, z: float) -> bool:
	# Walkable either on the pier OR on dry land inside camp bounds (y >= 0.22)
	if not _is_on_pier(x, z):
		if x < -1.0 or x > 22.0 or z < -16.0 or z > 16.0:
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
