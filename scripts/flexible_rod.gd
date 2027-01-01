extends Node3D
## A vara e seus passadores seguem a mesma curva que posiciona a ponta da linha.

const SEGMENTS := 9
var tip: Marker3D
var _segments: Array[MeshInstance3D] = []
var _guides: Array[MeshInstance3D] = []
var _load := 0.0
var _velocity := 0.0
var _clock := 0.0
var side_target := 0.
var _side := 0.
var _side_speed := 0.

func _init() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.48, 0.26, 0.10)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.65, 0.48, 0.23)
	metal.metallic = 0.55
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.27, 0.15, 0.07)
	var grip_mesh := CylinderMesh.new()
	grip_mesh.top_radius = 0.038
	grip_mesh.bottom_radius = 0.032
	grip_mesh.height = 0.28
	grip_mesh.radial_segments = 10
	var grip := MeshInstance3D.new()
	grip.mesh = grip_mesh
	grip.material_override = grip_mat
	grip.rotation.x = PI * 0.5
	grip.position.z = -0.075
	add_child(grip)
	_build_reel(metal, grip_mat)
	for i in range(SEGMENTS):
		var segment := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = lerpf(0.027, 0.008, float(i) / SEGMENTS)
		mesh.top_radius = lerpf(0.027, 0.008, float(i + 1) / SEGMENTS)
		mesh.height = 1.0
		mesh.radial_segments = 8
		segment.mesh = mesh
		segment.material_override = wood
		add_child(segment)
		_segments.append(segment)
		var guide := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.015
		ring.outer_radius = 0.024
		ring.rings = 8
		ring.ring_segments = 6
		guide.mesh = ring
		guide.material_override = metal
		add_child(guide)
		_guides.append(guide)
	tip = Marker3D.new()
	add_child(tip)
	_update_curve()

var has_reel := true
var _reel: Node3D
var _crank: Node3D
var _knob: MeshInstance3D

func _build_reel(metal: Material, grip_material: Material) -> void:
	_reel = Node3D.new()
	_reel.position = Vector3(0.045, -0.04, 0.035)
	add_child(_reel)
	var spool := CylinderMesh.new()
	spool.top_radius = 0.052
	spool.bottom_radius = 0.052
	spool.height = 0.075
	var body := MeshInstance3D.new()
	body.mesh = spool
	body.material_override = metal
	body.rotation.z = PI / 2.0
	_reel.add_child(body)
	_crank = Node3D.new()
	_crank.position.x = 0.055
	_reel.add_child(_crank)
	var lever := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(.012, .013, .057)
	lever.mesh = bar
	lever.material_override = metal
	lever.position.z = .0285
	_crank.add_child(lever)
	var handle := MeshInstance3D.new()
	_knob = handle
	var knob := SphereMesh.new()
	knob.radius = 0.018
	knob.height = 0.036
	handle.mesh = knob
	handle.material_override = grip_material
	handle.position = Vector3(.016,0,.057)
	handle.scale.x = 1.8
	_crank.add_child(handle)

func support_point(_reeling: float, _phase: float) -> Vector3:
	if has_reel and _knob != null:
		return _knob.global_position
	return to_global(Vector3(0, 0, 0.12))

func update_reel(phase: float) -> void:
	if _reel != null:
		_reel.visible = has_reel
	if _crank != null:
		_crank.rotation.x = phase

func update_load(delta: float, tension: float) -> void:
	_clock += delta
	if absf(_side) + absf(_side_speed) + absf(side_target) < .001 and tension <= 0.0 and _load < 0.001 and absf(_velocity) < 0.001:
		return
	# Mola amortecida com passos limitados para manter estabilidade em quadros lentos.
	var remaining := minf(delta, 0.08)
	while remaining > 0.0001:
		var dt := minf(remaining, 0.01)
		_side_speed += (side_target-_side)*150.*dt
		_side_speed *= exp(-14.*dt)
		_side += _side_speed*dt
		_velocity += (clampf(tension, 0.0, 1.0) - _load) * 85.0 * dt
		_velocity *= exp(-12.0 * dt)
		_load = clampf(_load + _velocity * dt, 0.0, 1.08)
		remaining -= dt
	_update_curve()

func _point(t: float) -> Vector3:
	var bend := _load * (.35 + .65*_load)
	var vibration := sin(_clock * 23.0) * 0.007 * bend
	var drag := clampf((_side-side_target)*.16 - .19*_side*bend,-.32,.32)
	return Vector3(drag*t*t, .62*t - (.84*bend - vibration)*t*t*(.27+.73*t),
		1.68 * t - 0.18 * bend * t * t * t)

func _update_curve() -> void:
	if tip == null:
		return
	for i in range(SEGMENTS):
		var a := _point(float(i) / SEGMENTS)
		var b := _point(float(i + 1) / SEGMENTS)
		var direction := (b - a).normalized()
		_segments[i].position = (a + b) * 0.5
		_segments[i].basis = Basis(Quaternion(Vector3.UP, direction)).scaled_local(Vector3(1.0, a.distance_to(b) * 1.035, 1.0))
		_guides[i].position = b
		_guides[i].basis = Basis(Quaternion(Vector3.UP, direction))
	tip.position = _point(1.0)
