extends Node3D
## Pooled surface wakes and underwater bubbles for the hooked fish.

var _rings: Array[Dictionary] = []
var _bubbles: CPUParticles3D
var _spawn_clock := 0.0

func _ready() -> void:
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.94
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 6
	for i in range(12):
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.70, 0.96, 0.94, 0.0)
		ring.material_override = mat
		ring.visible = false
		add_child(ring)
		_rings.append({"node": ring, "mat": mat, "age": 1.0, "life": 0.65, "size": 1.0})
	_bubbles = CPUParticles3D.new()
	_bubbles.amount = 30
	_bubbles.lifetime = 0.8
	_bubbles.local_coords = false
	_bubbles.emitting = false
	_bubbles.direction = Vector3.UP
	_bubbles.spread = 32.0
	_bubbles.initial_velocity_min = 0.20
	_bubbles.initial_velocity_max = 0.60
	_bubbles.gravity = Vector3(0.0, 0.55, 0.0)
	_bubbles.scale_amount_min = 0.45
	_bubbles.scale_amount_max = 1.3
	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 0.025
	bubble_mesh.height = 0.05
	bubble_mesh.radial_segments = 6
	bubble_mesh.rings = 3
	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.albedo_color = Color(0.52, 0.90, 0.98, 0.65)
	bubble_mesh.material = bubble_mat
	_bubbles.mesh = bubble_mesh
	add_child(_bubbles)

func update_effects(delta: float, active: bool, pos: Vector3, velocity: Vector3, water_y: float, weight: float = 1.) -> void:
	for entry in _rings:
		var ring: MeshInstance3D = entry["node"]
		if not ring.visible:
			continue
		entry["age"] = float(entry["age"]) + delta
		var t := clampf(float(entry["age"]) / float(entry["life"]), 0.0, 1.0)
		if t >= 1.0:
			ring.visible = false
			continue
		var size := float(entry["size"]) * (0.35 + t * 1.7)
		ring.scale = Vector3(size * 0.68, 0.018, size * 1.3)
		var mat: StandardMaterial3D = entry["mat"]
		mat.albedo_color = Color(0.70, 0.96, 0.94, (1.0 - t) * 0.52)
	if _bubbles == null:
		return
	var depth := water_y - pos.y
	var speed := Vector2(velocity.x, velocity.z).length()
	_bubbles.global_position = pos
	_bubbles.emitting = active and depth > 0.20 and speed > 0.45
	if not active or speed < 0.35 or depth > 0.70:
		_spawn_clock = 0.0
		return
	_spawn_clock += delta
	if _spawn_clock < 0.13:
		return
	_spawn_clock = 0.0
	for entry in _rings:
		var ring: MeshInstance3D = entry["node"]
		if ring.visible:
			continue
		ring.global_position = Vector3(pos.x, water_y + 0.035, pos.z)
		ring.rotation.y = atan2(velocity.x, velocity.z)
		entry["age"] = 0.0
		entry["life"] = 0.60
		entry["size"] = clampf((.20 + speed * .10) * weight, .25, .98)
		ring.visible = true
		break

func clear_effects() -> void:
	_spawn_clock = 0.0
	if _bubbles != null:
		_bubbles.emitting = false
	for entry in _rings:
		(entry["node"] as MeshInstance3D).visible = false
