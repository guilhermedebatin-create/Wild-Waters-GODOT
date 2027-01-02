extends Node3D
## Trilhas ambientais. Cada uma percorre o mundo e desaparece nas extremidades do ciclo.

const WIND_SHADER := preload("res://shaders/wa_dynamic_wind_trail.gdshader")

@export_group("Vento ambiente")
@export_range(0, 64, 1) var quantidade := 18
@export var direcao := Vector3.RIGHT
@export_range(0.1, 12.0, 0.1, "suffix:m/s") var velocidade := 4.0
@export_range(0.0, 1.0, 0.01) var opacidade := 0.24
@export_range(0.0, 1.0, 0.01) var proporcao_curvas := 0.22
@export var cor := Color(0.93, 0.86, 0.69, 1.0)
@export var centro := Vector3(-25, 2.5, 0)
@export var area := Vector3(70, 4, 54)

var _strength := 0.0
var _material := ShaderMaterial.new()
var _trails: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 7831
	_material.shader = WIND_SHADER
	_material.set_shader_parameter("wind_color", Color(cor, opacidade))
	var mesh := _make_tube()
	for i in quantidade:
		var trail := MeshInstance3D.new()
		trail.mesh = mesh
		trail.material_override = _material
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Inclui os vértices deslocados pelo shader no cálculo de visibilidade.
		trail.custom_aabb = AABB(Vector3(-2, -4, -4), Vector3(14, 8, 8))
		add_child(trail)
		var data := {"node": trail, "age": 0.0, "duration": 1.0, "start": Vector3.ZERO,
			"length": 4.0, "speed": 4.0}
		_restart(data)
		data.age = _rng.randf_range(0.0, data.duration)
		_trails.append(data)
		_place(data)
	visible = _strength > 0.001

func set_strength(value: float) -> void:
	_strength = clampf(value, 0.0, 1.0)
	visible = _strength > 0.001
	if is_inside_tree() and get_tree().paused:
		for data in _trails:
			_place(data)

func _process(delta: float) -> void:
	if _strength <= 0.001: return
	for data in _trails:
		data.age += delta
		if data.age >= data.duration:
			_restart(data)
		_place(data)

func _restart(data: Dictionary) -> void:
	var axis := direcao.normalized() if direcao.length_squared() > 0.001 else Vector3.RIGHT
	data.start = centro + Vector3(_rng.randf_range(-area.x * 0.5, area.x * 0.5),
		_rng.randf_range(-area.y * 0.5, area.y * 0.5), _rng.randf_range(-area.z * 0.5, area.z * 0.5))
	data.speed = velocidade * _rng.randf_range(0.75, 1.25)
	data.duration = _rng.randf_range(2.5, 5.0)
	data.age = 0.0
	data.length = _rng.randf_range(2.5, 5.5)
	data.axis = axis
	data.phase = _rng.randf_range(0.0, TAU)
	data.curl = data.length * _rng.randf_range(0.24, 0.38) if _rng.randf() < proporcao_curvas else 0.0

func _place(data: Dictionary) -> void:
	var trail: MeshInstance3D = data.node
	var axis: Vector3 = data.axis
	var age: float = data.age
	var progress := clampf(age / float(data.duration), 0.0, 1.0)
	var fade := smoothstep(0.0, 0.22, progress) * (1.0 - smoothstep(0.68, 1.0, progress))
	trail.position = data.start + axis * float(data.speed) * age
	trail.basis = Basis(Quaternion(Vector3.RIGHT, axis))
	trail.set_instance_shader_parameter("trail_length", data.length)
	trail.set_instance_shader_parameter("curl", data.curl)
	trail.set_instance_shader_parameter("phase", data.phase)
	trail.set_instance_shader_parameter("life_fade", fade * _strength)

static func _make_tube() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	const RINGS := 24
	const SIDES := 6
	for ring in range(RINGS + 1):
		for side in SIDES:
			var angle := TAU * float(side) / float(SIDES)
			vertices.append(Vector3(float(ring) / float(RINGS), cos(angle), sin(angle)))
			if ring < RINGS:
				var a := ring * SIDES + side
				var b := ring * SIDES + (side + 1) % SIDES
				indices.append_array(PackedInt32Array([a, b, a + SIDES, b, b + SIDES, a + SIDES]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
