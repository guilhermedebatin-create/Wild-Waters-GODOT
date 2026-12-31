extends Node3D
class_name BoatController

const Layout := preload("res://scripts/world_layout.gd")

var boat_node: Node3D
var seat_marker: Marker3D
var pos: Vector3 = Vector3(-1.35, 0.15, 5.15)
var yaw: float = deg_to_rad(72.0)
var velocity: float = 0.0
var turn_rate: float = 1.85
var max_speed: float = 6.8
var turbo_max_speed: float = 10.6
var reverse_speed: float = -2.8

var is_turbo_mode: bool = false
var turbo_unlocked: bool = false
var wood_boat_repaired: bool = false

var _toon_shader: Shader
var _wave_fn: Callable
var _terrain_fn: Callable
var _wake_emitter: CPUParticles3D
var _wake_turbo_l: CPUParticles3D
var _wake_turbo_r: CPUParticles3D
var _water_audio: AudioStreamPlayer3D
var _turbine_audio: AudioStreamPlayer3D

var _turbo_group: Node3D
var _rotor_l: Node3D
var _rotor_r: Node3D
var _rudder_l: Node3D
var _rudder_r: Node3D
var _core_mat: StandardMaterial3D
var _rotor_spin: float = 0.0

var _oar_pivot: Node3D
var _pennant_pivot: Node3D
var _skiff_lantern_pivot: Node3D

var _extra_obstacles: Array = [] # Array of {x, z, r}
var _pier_node: Node3D

func setup(
	boat_visual: Node3D,
	wave_fn: Callable,
	terrain_fn: Callable,
	toon_shader: Shader,
	water_lap_stream: AudioStream,
	turbine_stream: AudioStream
) -> void:
	boat_node = boat_visual
	_wave_fn = wave_fn
	_terrain_fn = terrain_fn
	_toon_shader = toon_shader
	pos = boat_node.position
	yaw = boat_node.rotation.y

	_oar_pivot = boat_node.get_node_or_null("OarPivot")
	_pennant_pivot = boat_node.get_node_or_null("PennantPivot")
	_skiff_lantern_pivot = boat_node.get_node_or_null("LanternPivot")

	seat_marker = Marker3D.new()
	seat_marker.position = Vector3(0.0, 0.30, 0.50)
	boat_node.add_child(seat_marker)

	_wake_emitter = _create_wake_emitter(Vector3(0.0, 0.05, 1.85), 24, Color(0.84, 0.96, 0.96, 0.72))
	_wake_turbo_l = _create_wake_emitter(Vector3(-1.02, 0.08, 1.56), 34, Color(0.45, 0.94, 0.96, 0.82))
	_wake_turbo_r = _create_wake_emitter(Vector3( 1.02, 0.08, 1.56), 34, Color(0.45, 0.94, 0.96, 0.82))

	_build_turbo_kit()

	if water_lap_stream != null:
		_water_audio = AudioStreamPlayer3D.new()
		_water_audio.stream = water_lap_stream
		_water_audio.volume_db = -18.0
		_water_audio.max_distance = 22.0
		boat_node.add_child(_water_audio)
		_water_audio.play()

	if turbine_stream != null:
		if "loop" in turbine_stream:
			turbine_stream.set("loop", true)
		_turbine_audio = AudioStreamPlayer3D.new()
		_turbine_audio.stream = turbine_stream
		_turbine_audio.volume_db = -28.0
		_turbine_audio.max_distance = 26.0
		boat_node.add_child(_turbine_audio)

func set_obstacles(obs: Array) -> void:
	_extra_obstacles = obs

func set_pier_node(p: Node3D) -> void:
	_pier_node = p

func set_turbo_mode(enabled: bool) -> void:
	is_turbo_mode = enabled
	if _turbo_group != null:
		_turbo_group.visible = enabled
	if _turbine_audio != null:
		if enabled and not _turbine_audio.playing:
			_turbine_audio.play()
		elif not enabled and _turbine_audio.playing:
			_turbine_audio.stop()

func _create_wake_emitter(local_pos: Vector3, amt: int, col: Color) -> CPUParticles3D:
	var em: CPUParticles3D = CPUParticles3D.new()
	em.position = local_pos
	em.amount = amt
	em.lifetime = 0.85
	em.emitting = false
	var wake_mesh: SphereMesh = SphereMesh.new()
	wake_mesh.radius = 0.095
	wake_mesh.height = 0.045
	var wake_mat: StandardMaterial3D = StandardMaterial3D.new()
	wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wake_mat.albedo_color = col
	wake_mat.vertex_color_use_as_albedo = true
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
	em.color_ramp = fade
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mesh.material = wake_mat
	em.mesh = wake_mesh
	em.direction = Vector3(0.0, 0.35, 1.0)
	em.spread = 52.0
	em.initial_velocity_min = 0.6
	em.initial_velocity_max = 1.6
	em.gravity = Vector3(0.0, -1.2, 0.0)
	em.scale_amount_min = 0.26
	em.scale_amount_max = 1.35
	boat_node.add_child(em)
	return em

func _make_mat(col: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _toon_shader
	m.set_shader_parameter("base_color", col)
	m.set_shader_parameter("use_texture", false)
	m.set_shader_parameter("shadow_tint", Color(0.32, 0.26, 0.48, 1.0))
	m.set_shader_parameter("hatch_strength", 0.22)
	return m

func _add_part(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = p
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _build_turbo_kit() -> void:
	_turbo_group = Node3D.new()
	_turbo_group.name = "SteampunkTwinTurbines"
	_turbo_group.visible = false
	boat_node.add_child(_turbo_group)

	var m_steel: ShaderMaterial = _make_mat(Color(0.34, 0.38, 0.44))
	var m_brass: ShaderMaterial = _make_mat(Color(0.86, 0.66, 0.28))
	var m_copper: ShaderMaterial = _make_mat(Color(0.64, 0.40, 0.25))
	var m_verdigris: ShaderMaterial = _make_mat(Color(0.30, 0.56, 0.52))

	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(0.26, 0.96, 0.92)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(0.22, 0.95, 0.90)
	_core_mat.emission_energy_multiplier = 2.0

	var lamp_mat: StandardMaterial3D = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.86, 0.42)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.78, 0.28)
	lamp_mat.emission_energy_multiplier = 2.2

	# Central pressure boiler, pressure gauge & Aether crystal core behind bench
	var boiler_m: CylinderMesh = CylinderMesh.new()
	boiler_m.top_radius = 0.30
	boiler_m.bottom_radius = 0.32
	boiler_m.height = 0.62
	boiler_m.radial_segments = 10
	_add_part(_turbo_group, boiler_m, m_copper, Vector3(0.0, 0.48, 1.05))
	var dome_m := SphereMesh.new(); dome_m.radius = 0.30; dome_m.height = 0.32
	_add_part(_turbo_group, dome_m, m_verdigris, Vector3(0.0, 0.78, 1.05))

	var core_m: BoxMesh = BoxMesh.new()
	core_m.size = Vector3(0.24, 0.34, 0.24)
	_add_part(_turbo_group, core_m, _core_mat, Vector3(0.0, 1.04, 1.05), Vector3(15.0, 45.0, 15.0))

	# Copper manifolds & rune energy conduits bridging out to Port & Starboard turbines
	var pipe_m: BoxMesh = BoxMesh.new()
	pipe_m.size = Vector3(2.08, 0.11, 0.13)
	_add_part(_turbo_group, pipe_m, m_brass, Vector3(0.0, 0.56, 1.00))
	var rune_strip := BoxMesh.new(); rune_strip.size = Vector3(0.06, 0.08, 1.75)
	_add_part(_turbo_group, rune_strip, _core_mat, Vector3(-0.84, 0.38, -0.05), Vector3(0.0, 10.0, 0.0))
	_add_part(_turbo_group, rune_strip, _core_mat, Vector3( 0.84, 0.38, -0.05), Vector3(0.0, -10.0, 0.0))

	# Prow armored brass nose + amber headlamp + hydrodynamic climb fins
	var prow_m := BoxMesh.new(); prow_m.size = Vector3(0.24, 0.32, 0.65)
	_add_part(_turbo_group, prow_m, m_brass, Vector3(0.0, 0.44, -1.88), Vector3(-16.0, 0.0, 0.0))
	var fin_m: BoxMesh = BoxMesh.new()
	fin_m.size = Vector3(0.48, 0.06, 0.62)
	_add_part(_turbo_group, fin_m, m_brass, Vector3(-0.88, 0.26, -0.52), Vector3(0.0, 20.0, -14.0))
	_add_part(_turbo_group, fin_m, m_brass, Vector3( 0.88, 0.26, -0.52), Vector3(0.0, -20.0, 14.0))

	var bow_lamp: SphereMesh = SphereMesh.new()
	bow_lamp.radius = 0.11
	bow_lamp.height = 0.22
	_add_part(_turbo_group, bow_lamp, lamp_mat, Vector3(0.0, 0.64, -1.96))

	# Twin side nacelles with oxidized copper intakes, brass bands, glowing pipes & spinning rotors
	for side in [-1.0, 1.0]:
		var nx: float = side * 1.04
		var pylon: BoxMesh = BoxMesh.new()
		pylon.size = Vector3(0.36, 0.18, 0.52)
		_add_part(_turbo_group, pylon, m_steel, Vector3(side * 0.76, 0.46, 0.76))

		var barrel: CylinderMesh = CylinderMesh.new()
		barrel.top_radius = 0.28
		barrel.bottom_radius = 0.30
		barrel.height = 1.08
		barrel.radial_segments = 10
		_add_part(_turbo_group, barrel, m_steel, Vector3(nx, 0.48, 0.78), Vector3(90.0, 0.0, 0.0))

		var cowl: CylinderMesh = CylinderMesh.new()
		cowl.top_radius = 0.35
		cowl.bottom_radius = 0.28
		cowl.height = 0.24
		cowl.radial_segments = 10
		_add_part(_turbo_group, cowl, m_verdigris, Vector3(nx, 0.48, 0.18), Vector3(90.0, 0.0, 0.0))

		var collar: CylinderMesh = CylinderMesh.new()
		collar.top_radius = 0.32
		collar.bottom_radius = 0.32
		collar.height = 0.10
		collar.radial_segments = 10
		_add_part(_turbo_group, collar, m_brass, Vector3(nx, 0.48, 0.34), Vector3(90.0, 0.0, 0.0))
		_add_part(_turbo_group, collar, m_brass, Vector3(nx, 0.48, 0.78), Vector3(90.0, 0.0, 0.0))
		_add_part(_turbo_group, collar, m_brass, Vector3(nx, 0.48, 1.26), Vector3(90.0, 0.0, 0.0))

		# Thruster exhaust glow disc
		var nozzle: CylinderMesh = CylinderMesh.new()
		nozzle.top_radius = 0.20
		nozzle.bottom_radius = 0.20
		nozzle.height = 0.06
		_add_part(_turbo_group, nozzle, _core_mat, Vector3(nx, 0.48, 1.34), Vector3(90.0, 0.0, 0.0))

		# Rear steering hydro-rudder
		var rud_piv := Node3D.new()
		rud_piv.position = Vector3(nx, 0.28, 1.32)
		_turbo_group.add_child(rud_piv)
		var rud_m := BoxMesh.new(); rud_m.size = Vector3(0.05, 0.38, 0.28)
		_add_part(rud_piv, rud_m, m_copper, Vector3(0.0, 0.0, 0.12))
		if side < 0.0:
			_rudder_l = rud_piv
		else:
			_rudder_r = rud_piv

		# Rotor hub + 4 blades
		var rotor: Node3D = Node3D.new()
		rotor.position = Vector3(nx, 0.48, 0.10)
		_turbo_group.add_child(rotor)
		var blade_m: BoxMesh = BoxMesh.new()
		blade_m.size = Vector3(0.46, 0.09, 0.04)
		_add_part(rotor, blade_m, m_brass, Vector3.ZERO)
		_add_part(rotor, blade_m, m_brass, Vector3.ZERO, Vector3(0.0, 0.0, 90.0))
		if side < 0.0:
			_rotor_l = rotor
		else:
			_rotor_r = rotor

func get_seat_world_position() -> Vector3:
	if seat_marker != null:
		return seat_marker.global_position
	return pos + Vector3(0.0, 0.30, 0.50)

func update_boat(delta: float, elapsed: float, is_piloted: bool, throttle_input: float, steer_input: float) -> void:
	var wooden_max: float = max_speed if wood_boat_repaired else 4.9
	var active_max: float = turbo_max_speed if is_turbo_mode else wooden_max
	if is_piloted:
		if absf(throttle_input) > 0.05:
			var target_v: float = active_max if throttle_input > 0.0 else reverse_speed
			velocity = lerpf(velocity, target_v * absf(throttle_input), minf(1.0, delta * (4.2 if is_turbo_mode else 3.2)))
		else:
			velocity = lerpf(velocity, 0.0, minf(1.0, delta * 2.4))

		var speed_factor: float = 0.45 + 0.55 * minf(1.0, absf(velocity) / active_max)
		if absf(steer_input) > 0.001:
			var next_yaw := yaw + steer_input * turn_rate * speed_factor * delta
			if _can_hull_at(pos.x, pos.z, next_yaw):
				yaw = next_yaw
	else:
		velocity = lerpf(velocity, 0.0, minf(1.0, delta * 4.0))

	var fwd: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right_dir: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))

	if absf(velocity) > 0.02:
		var motion := fwd * velocity * delta
		var steps := maxi(1, ceili(motion.length() / 0.25))
		var step := motion / float(steps)
		for _i in range(steps):
			var cand := pos + step
			if _can_hull_at(cand.x, cand.z, yaw):
				pos.x = cand.x
				pos.z = cand.z
			elif _can_hull_at(cand.x, pos.z, yaw):
				pos.x = cand.x
				velocity *= 0.65
				break
			elif _can_hull_at(pos.x, cand.z, yaw):
				pos.z = cand.z
				velocity *= 0.65
				break
			else:
				velocity *= -0.12
				break

	var wh: float = float(_wave_fn.call(pos.x, pos.z, elapsed))
	var wh_f: float = float(_wave_fn.call(pos.x + fwd.x * 0.9, pos.z + fwd.z * 0.9, elapsed))
	var wh_r: float = float(_wave_fn.call(pos.x + right_dir.x * 0.65, pos.z + right_dir.z * 0.65, elapsed))

	boat_node.position = Vector3(pos.x, wh + 0.07, pos.z)
	boat_node.rotation.y = yaw
	var stab: float = 0.65 if is_turbo_mode else 1.0
	var target_pitch: float = (wh_f - wh) * 0.22 * stab - clampf(velocity / active_max, -0.3, 1.0) * (0.06 if is_turbo_mode else 0.04)
	var target_roll: float = (wh - wh_r) * 0.25 * stab - (steer_input * 0.11 if is_piloted else 0.0)
	boat_node.rotation.x = lerpf(boat_node.rotation.x, target_pitch, minf(1.0, delta * 6.0))
	boat_node.rotation.z = lerpf(boat_node.rotation.z, target_roll, minf(1.0, delta * 6.0))

	var moving: bool = absf(velocity) > 0.75
	if _wake_emitter != null:
		_wake_emitter.emitting = moving and not is_turbo_mode
	if _wake_turbo_l != null and _wake_turbo_r != null:
		_wake_turbo_l.emitting = moving and is_turbo_mode
		_wake_turbo_r.emitting = moving and is_turbo_mode

	var spd_ratio: float = clampf(absf(velocity) / active_max, 0.0, 1.0)
	if _oar_pivot != null:
		var target_oar_y: float = -steer_input * 0.42 if is_piloted else 0.0
		var stroke: float = sin(elapsed * (4.5 + spd_ratio * 4.5)) * (0.10 + spd_ratio * 0.24) if moving else sin(elapsed * 1.4) * 0.03
		_oar_pivot.rotation.y = lerpf(_oar_pivot.rotation.y, target_oar_y + stroke, minf(1.0, delta * 8.0))
	if _pennant_pivot != null:
		_pennant_pivot.rotation.y = sin(elapsed * (3.2 + spd_ratio * 5.0)) * (0.18 + spd_ratio * 0.16)
		_pennant_pivot.rotation.x = cos(elapsed * 2.5) * 0.06
	if _skiff_lantern_pivot != null:
		_skiff_lantern_pivot.rotation.z = sin(elapsed * 2.3) * 0.08 - target_roll * 0.65
		_skiff_lantern_pivot.rotation.x = cos(elapsed * 1.9) * 0.06 - target_pitch * 0.65

	if is_turbo_mode:
		_rotor_spin = lerpf(_rotor_spin, 4.5 + spd_ratio * 22.0, minf(1.0, delta * 6.0))
		if _rotor_l != null and _rotor_r != null:
			_rotor_l.rotation.z += delta * _rotor_spin
			_rotor_r.rotation.z -= delta * _rotor_spin
		if _rudder_l != null and _rudder_r != null:
			var rud_y: float = -steer_input * 0.38 if is_piloted else 0.0
			_rudder_l.rotation.y = lerpf(_rudder_l.rotation.y, rud_y, minf(1.0, delta * 10.0))
			_rudder_r.rotation.y = lerpf(_rudder_r.rotation.y, rud_y, minf(1.0, delta * 10.0))
		if _core_mat != null:
			_core_mat.emission_energy_multiplier = 1.8 + spd_ratio * 1.4 + sin(elapsed * 5.0) * 0.25

	if _water_audio != null:
		_water_audio.volume_db = lerpf(-24.0, -7.0, spd_ratio)
		_water_audio.pitch_scale = lerpf(0.9, 1.32, spd_ratio)
	if _turbine_audio != null and is_turbo_mode:
		_turbine_audio.volume_db = lerpf(-22.0, -8.5, spd_ratio)
		_turbine_audio.pitch_scale = lerpf(0.85, 1.45, spd_ratio)

func touches_pier(x: float, z: float, heading: float) -> bool:
	if _pier_node == null:
		return false
	var local := _pier_node.to_local(Vector3(x, _pier_node.global_position.y, z))
	if absf(local.x) > 8.5 or absf(local.z) > 9.2:
		return false
	var center := Vector2(local.x, local.z)
	var forward := Vector2(-sin(heading), -cos(heading)).rotated(_pier_node.global_rotation.y)
	# Circles follow the broad stern and narrow towards the bow.
	for sample in [Vector2(-1.38, 0.78), Vector2(-0.62, 1.0), Vector2(0.25, 0.97), Vector2(1.05, 0.73), Vector2(1.8, 0.38)]:
		var point: Vector2 = center + forward * sample.x
		var radius: float = 1.44 if is_turbo_mode and sample.x == -0.62 else sample.y
		for deck: Rect2 in ArtisanalPier.DECKS:
			if point.distance_squared_to(point.clamp(deck.position, deck.end)) < radius * radius:
				return true
	return false

func _can_hull_at(x: float, z: float, heading: float) -> bool:
	if touches_pier(x, z, heading):
		return false
	var forward := Vector2(-sin(heading), -cos(heading))
	var right := Vector2(cos(heading), -sin(heading))
	var center := Vector2(x, z)
	var half_width := 1.03 if is_turbo_mode else 0.70
	for offset in [Vector2.ZERO, forward * 1.38, -forward * 1.27, right * half_width, -right * half_width]:
		var point: Vector2 = center + offset
		if not _can_sail_at(point.x, point.y):
			return false
	return true

func _can_sail_at(x: float, z: float) -> bool:
	# Expanded Lagoon 1.0 navigation bounds
	if not Layout.in_lake_bounds(x, z):
		return false
	# Keep away from pier deck box (dynamic local-space check when Pier node is bound)
	if _pier_node != null:
		var lp: Vector3 = _pier_node.to_local(Vector3(x, _pier_node.global_position.y, z))
		if ArtisanalPier.covers(Vector2(lp.x, lp.z), 0.18):
			return false
	elif x > -0.8 and x < 4.5 and z > 2.0 and z < 4.9:
		return false
	# Dynamic obstacles from WorldLakeProps (ruins, portals, lever, golem, waterfall flanks)
	for o_raw in _extra_obstacles:
		var o: Dictionary = o_raw
		var dx: float = x - float(o["x"])
		var dz: float = z - float(o["z"])
		var r: float = float(o["r"]) + 0.18
		if dx * dx + dz * dz < r * r:
			return false
	var th: float = float(_terrain_fn.call(x, z))
	if th > -0.22:
		return false
	return true
