extends Node3D
## Cardumes ambientais são instanciados e nunca entram na lista de capturas.

const Layout := preload("res://scripts/world_layout.gd")

const SCHOOL_COUNT := 4
const FISH_PER_SCHOOL := 12
const CENTERS := [
	Vector3(-6.5, -0.55, -10.0), Vector3(-8.5, -0.8, 7.0),
	Vector3(-15.0, -1.2, 1.0), Vector3(-25.0, -1.7, -7.0)
]
var _bodies: MultiMeshInstance3D
var _tails: MultiMeshInstance3D
var _accum := 0.0
var _dispersion := 1.0
var _floor: Callable

static func activity(species: Dictionary, phase: int, weather: int) -> float:
	var time_kind := str(species.get("time", "BOTH"))
	var value := 1.0
	if time_kind == "NIGHT":
		value = 1.30 if phase == 3 else 0.78
	elif time_kind == "DAY":
		value = 0.82 if phase == 3 else 1.16
	if weather == 1 and str(species.get("hab", "")) in ["SHALLOWS", "ROCKY"]:
		value *= 1.12
	if weather == 2 and str(species.get("type", "")) in ["ÚNICO", "LENDÁRIO"]:
		value *= 1.22
	return value

static func migration(home: Vector3, elapsed: float, phase: int, weather: int, seed: float) -> Vector3:
	# Rotas lentas e limitadas, com mudança de amplitude conforme o clima.
	var spread := 1.0 + (0.28 if weather == 1 else 0.0)
	var angle := elapsed * 0.055 + seed + float(phase) * 0.35
	return home + Vector3(cos(angle) * 1.25 * spread, 0.0, sin(angle * 0.83) * 1.5 * spread)

func setup(floor_fn: Callable) -> void:
	_floor = floor_fn
	var body := SphereMesh.new()
	body.radius = 0.065
	body.height = 0.13
	body.radial_segments = 8
	body.rings = 4
	var tail := PrismMesh.new()
	tail.size = Vector3(0.10, 0.12, 0.075)
	_bodies = _make_instances(body, Color(0.42, 0.79, 0.78))
	_tails = _make_instances(tail, Color(0.30, 0.66, 0.69))

func _make_instances(mesh: Mesh, color: Color) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = SCHOOL_COUNT * FISH_PER_SCHOOL
	node.multimesh = batch
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func update_schools(delta: float, elapsed: float, phase: int, weather: int) -> void:
	if _bodies == null:
		return
	_accum += delta
	if _accum < 1.0 / 15.0:
		return
	_dispersion = lerpf(_dispersion, 1.20 if weather == 1 else (0.88 if phase == 3 else 1.0), 1.0 - exp(-2.0 * _accum))
	_accum = 0.0
	for school in range(SCHOOL_COUNT):
		var center: Vector3 = Layout.lake_point(CENTERS[school])
		var angle := elapsed * (0.15 + school * 0.012) + school * 1.7
		center.x += cos(angle) * 2.1
		center.z += sin(angle) * 2.1
		var forward := Vector3(-sin(angle), 0.0, cos(angle))
		var right := Vector3(forward.z, 0.0, -forward.x)
		var yaw := atan2(forward.x, forward.z)
		for j in range(FISH_PER_SCHOOL):
			var id := school * FISH_PER_SCHOOL + j
			var row := floorf(float(j) / 3.0)
			var side := float(j % 3) - 1.0
			var p := center - forward * row * 0.42 * _dispersion + right * side * 0.36 * _dispersion
			p.y += sin(elapsed * 1.8 + float(id) * 1.7) * 0.13
			var floor_y := float(_floor.call(p.x, p.z)) if _floor.is_valid() else -10.0
			var scale_factor := 1.0 + 0.16 * sin(float(id) * 2.4)
			if p.y < floor_y + 0.12 or p.y > -0.16:
				scale_factor = 0.0
			var basis := Basis(Vector3.UP, yaw + sin(elapsed * 7.0 + float(id)) * 0.12)
			var body_basis := basis.scaled_local(Vector3(0.72, 0.72, 2.1) * scale_factor)
			_bodies.multimesh.set_instance_transform(id, Transform3D(body_basis, p))
			var tail_pos := p - basis.z * 0.15 * scale_factor
			_tails.multimesh.set_instance_transform(id, Transform3D(basis.scaled_local(Vector3.ONE * scale_factor), tail_pos))
