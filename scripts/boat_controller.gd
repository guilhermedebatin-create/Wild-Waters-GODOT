extends Node3D
class_name BoatController

var boat_node: Node3D
var seat_marker: Marker3D
var pos: Vector3 = Vector3(-1.35, 0.15, 5.15)
var yaw: float = deg_to_rad(72.0)
var velocity: float = 0.0
var turn_rate: float = 1.85
var max_speed: float = 6.8
var reverse_speed: float = -2.6

var _wave_fn: Callable
var _terrain_fn: Callable
var _wake_emitter: CPUParticles3D
var _water_audio: AudioStreamPlayer3D

func setup(boat_visual: Node3D, wave_fn: Callable, terrain_fn: Callable, water_lap_stream: AudioStream) -> void:
	boat_node = boat_visual
	_wave_fn = wave_fn
	_terrain_fn = terrain_fn
	pos = boat_node.position
	yaw = boat_node.rotation.y

	seat_marker = Marker3D.new()
	seat_marker.position = Vector3(0.0, 0.26, 0.38)
	boat_node.add_child(seat_marker)

	# Stylized painted wake particles behind the stern (+Z)
	_wake_emitter = CPUParticles3D.new()
	_wake_emitter.position = Vector3(0.0, 0.05, 1.52)
	_wake_emitter.amount = 28
	_wake_emitter.lifetime = 0.85
	_wake_emitter.emitting = false
	var wake_mesh: SphereMesh = SphereMesh.new()
	wake_mesh.radius = 0.14
	wake_mesh.height = 0.10
	var wake_mat: StandardMaterial3D = StandardMaterial3D.new()
	wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wake_mat.albedo_color = Color(0.84, 0.96, 0.96, 0.72)
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mesh.material = wake_mat
	_wake_emitter.mesh = wake_mesh
	_wake_emitter.direction = Vector3(0.0, 0.35, 1.0)
	_wake_emitter.spread = 32.0
	_wake_emitter.initial_velocity_min = 0.6
	_wake_emitter.initial_velocity_max = 1.4
	_wake_emitter.gravity = Vector3(0.0, -1.2, 0.0)
	_wake_emitter.scale_amount_min = 0.55
	_wake_emitter.scale_amount_max = 1.25
	boat_node.add_child(_wake_emitter)

	if water_lap_stream != null:
		_water_audio = AudioStreamPlayer3D.new()
		_water_audio.stream = water_lap_stream
		_water_audio.volume_db = -18.0
		_water_audio.max_distance = 20.0
		boat_node.add_child(_water_audio)
		_water_audio.play()

func get_seat_world_position() -> Vector3:
	if seat_marker != null:
		return seat_marker.global_position
	return pos + Vector3(0.0, 0.26, 0.0)

func update_boat(delta: float, elapsed: float, is_piloted: bool, throttle_input: float, steer_input: float) -> void:
	if is_piloted:
		if absf(throttle_input) > 0.05:
			var target_v: float = max_speed if throttle_input > 0.0 else reverse_speed
			velocity = lerpf(velocity, target_v * absf(throttle_input), minf(1.0, delta * 3.2))
		else:
			velocity = lerpf(velocity, 0.0, minf(1.0, delta * 2.4))

		var speed_factor: float = 0.45 + 0.55 * minf(1.0, absf(velocity) / max_speed)
		yaw += steer_input * turn_rate * speed_factor * delta
	else:
		velocity = lerpf(velocity, 0.0, minf(1.0, delta * 4.0))

	var fwd: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right_dir: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))

	if absf(velocity) > 0.02:
		var cand: Vector3 = pos + fwd * velocity * delta
		if _can_sail_at(cand.x, cand.z):
			pos.x = cand.x
			pos.z = cand.z
		else:
			if _can_sail_at(cand.x, pos.z):
				pos.x = cand.x
				velocity *= 0.45
			elif _can_sail_at(pos.x, cand.z):
				pos.z = cand.z
				velocity *= 0.45
			else:
				velocity *= -0.15

	# Float smoothly on Gerstner waves
	var wh: float = float(_wave_fn.call(pos.x, pos.z, elapsed))
	var wh_f: float = float(_wave_fn.call(pos.x + fwd.x * 0.9, pos.z + fwd.z * 0.9, elapsed))
	var wh_r: float = float(_wave_fn.call(pos.x + right_dir.x * 0.65, pos.z + right_dir.z * 0.65, elapsed))

	boat_node.position = Vector3(pos.x, wh + 0.07, pos.z)
	boat_node.rotation.y = yaw
	var target_pitch: float = (wh_f - wh) * 0.22 - clampf(velocity / max_speed, -0.3, 1.0) * 0.04
	var target_roll: float = (wh - wh_r) * 0.25 - (steer_input * 0.10 if is_piloted else 0.0)
	boat_node.rotation.x = lerpf(boat_node.rotation.x, target_pitch, minf(1.0, delta * 6.0))
	boat_node.rotation.z = lerpf(boat_node.rotation.z, target_roll, minf(1.0, delta * 6.0))

	if _wake_emitter != null:
		_wake_emitter.emitting = absf(velocity) > 0.8

	if _water_audio != null:
		var spd_ratio: float = clampf(absf(velocity) / max_speed, 0.0, 1.0)
		_water_audio.volume_db = lerpf(-24.0, -7.5, spd_ratio)
		_water_audio.pitch_scale = lerpf(0.9, 1.25, spd_ratio)

func _can_sail_at(x: float, z: float) -> bool:
	# Lagoon bounds
	if x < -25.0 or x > 3.2 or z < -17.0 or z > 17.0:
		return false
	# Keep away from pier deck box
	if x > -0.8 and x < 4.5 and z > 2.0 and z < 4.9:
		return false
	# Keep away from central sunken ruin pillar at (-9.0, -7.2)
	var dx_r: float = x - (-9.0)
	var dz_r: float = z - (-7.2)
	if dx_r * dx_r + dz_r * dz_r < 2.2 * 2.2:
		return false
	# Must stay in water deeper than -0.22
	var th: float = float(_terrain_fn.call(x, z))
	if th > -0.22:
		return false
	return true
