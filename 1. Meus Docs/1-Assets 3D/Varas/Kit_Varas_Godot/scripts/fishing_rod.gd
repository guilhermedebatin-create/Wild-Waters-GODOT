class_name FlexibleFishingRod
extends Node3D
## Componente independente. O sistema de pesca existente é a autoridade da tensão.
## Entrada: posição global do anzol/peixe, tensão normalizada e estado de recolhimento.

@export var default_model: PackedScene
@export_file("*.json") var marker_file: String
@export var auto_update: bool = false

@export_range(0.1, 3.0) var stiffness: float = 1.0
@export_range(0.0, 140.0) var maximum_bend_degrees: float = 85.0
@export_range(1.0, 40.0) var spring_frequency: float = 14.0
@export_range(0.1, 2.0) var damping_ratio: float = 0.66
@export_range(0.0, 0.9) var slack_sag: float = 0.65
@export_range(0.0005, 0.015) var line_radius: float = 0.003
@export_range(0.0, 30.0) var reel_speed: float = 12.0

var skeleton: Skeleton3D
var _model: Node3D
var _line_mesh: MeshInstance3D
var _line_material: StandardMaterial3D
var _markers: Array = []
var _flex_ids: Array[int] = []
var _reel_id: int = -1
var _reel_angle: float = 0.0
var _bend: Vector3 = Vector3.ZERO
var _velocity: Vector3 = Vector3.ZERO
var _target: Vector3
var _tension: float = 0.0
var _reeling: bool = false
var _line_active: bool = false

func _ready() -> void:
	if default_model != null and not marker_file.is_empty():
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(marker_file))
		configure(default_model, data)

func _process(delta: float) -> void:
	if auto_update:
		update_rod(delta)

func configure(model: PackedScene, marker_data: Dictionary) -> void:
	if is_instance_valid(_model):
		remove_child(_model)
		_model.queue_free()
	_model = model.instantiate() as Node3D
	add_child(_model)
	skeleton = _find_skeleton(_model)
	assert(is_instance_valid(skeleton), "Modelo sem Skeleton3D")
	_flex_ids.clear()
	for i in range(12):
		var id := skeleton.find_bone("Flex_%02d" % i)
		assert(id >= 0, "Osso Flex ausente")
		_flex_ids.append(id)
	_reel_id = skeleton.find_bone("Crank")
	_markers = [marker_data["spool"]]
	_markers.append_array(marker_data["guides"])
	_bend = Vector3.ZERO
	_velocity = Vector3.ZERO
	_reel_angle = 0.0
	if not is_instance_valid(_line_mesh):
		_line_mesh = MeshInstance3D.new()
		_line_mesh.name = "DynamicFishingLine"
		_line_material = StandardMaterial3D.new()
		_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_line_material.albedo_color = Color(0.75, 0.91, 0.96)
		_line_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_line_mesh.material_override = _line_material
		_line_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_line_mesh)
	_line_mesh.visible = false

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var result := _find_skeleton(c)
		if result != null:
			return result
	return null

func set_fishing_state(target_global: Vector3, tension: float, reeling: bool = false, line_active: bool = true) -> void:
	_target = target_global
	_tension = clampf(tension, 0.0, 1.0)
	_reeling = reeling
	_line_active = line_active

## Pode ser chamada imediatamente após trocar de equipamento ou atualizar o peixe.
func update_rod(delta: float) -> void:
	if not is_instance_valid(skeleton):
		return
	var local_target := skeleton.to_local(_target)
	var direction := (local_target - Vector3(0.0, 0.0, -0.60)).normalized()
	# Direção da curvatura transversal no espaço local do esqueleto.
	var axis := Vector3.FORWARD.cross(direction)
	var magnitude := axis.length()
	var desired := Vector3.ZERO
	if magnitude > 0.00001 and _line_active:
		desired = axis.normalized() * deg_to_rad(maximum_bend_degrees) * clampf(_tension / stiffness, 0.0, 1.0) * magnitude
	# Integração amortecida com subpassos para estabilidade em variações de FPS.
	var remaining := minf(delta, 0.1)
	while remaining > 0.000001:
		var h := minf(remaining, 1.0 / 120.0)
		_velocity += ((desired - _bend) * spring_frequency * spring_frequency - 2.0 * damping_ratio * spring_frequency * _velocity) * h
		_bend += _velocity * h
		remaining -= h
	if _bend.length() > 2.65:
		_bend = _bend.normalized() * 2.65
	var axis_global := _bend.normalized() if _bend.length() > 0.00001 else Vector3.RIGHT
	# A ponta é mais flexível: distribuição crescente, soma = 1.
	var weight_sum := 0.0
	for i in range(_flex_ids.size()):
		weight_sum += 0.35 + 1.4 * float(i) / maxf(1.0, _flex_ids.size() - 1)
	for i in range(_flex_ids.size()):
		var bone := _flex_ids[i]
		var weight := (0.35 + 1.4 * float(i) / maxf(1.0, _flex_ids.size() - 1)) / weight_sum
		var axis_bone := (skeleton.get_bone_global_rest(bone).basis.inverse() * axis_global).normalized()
		var rest_rotation := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(bone, rest_rotation * Quaternion(axis_bone, _bend.length() * weight))
	if _reel_id >= 0 and _reeling:
		_reel_angle = fposmod(_reel_angle + reel_speed * delta, TAU)
	if _reel_id >= 0:
		var rest_rotation := skeleton.get_bone_rest(_reel_id).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(_reel_id, rest_rotation * Quaternion(Vector3.RIGHT, _reel_angle))
	skeleton.force_update_all_bone_transforms()
	_line_mesh.visible = _line_active
	if _line_active:
		_update_line()

func _marker_position(marker: Dictionary) -> Vector3:
	var p: Array = marker["position"]
	var rest := Vector3(p[0], p[1], p[2])
	var result := Vector3.ZERO
	var total := 0.0
	for entry in marker["weights"]:
		var id := skeleton.find_bone(entry[0])
		if id >= 0:
			var weight := float(entry[1])
			result += (skeleton.get_bone_global_pose(id) * skeleton.get_bone_global_rest(id).affine_inverse() * rest) * weight
			total += weight
	return to_local(skeleton.to_global(result / maxf(total, 0.000001)))

func get_line_guide_positions() -> PackedVector3Array:
	var pts := PackedVector3Array()
	for marker in _markers:
		pts.append(_marker_position(marker))
	return pts

func get_tip_global_position() -> Vector3:
	if _markers.is_empty() or not is_instance_valid(skeleton):
		return global_position
	return to_global(_marker_position(_markers.back()))

func _update_line() -> void:
	var points := get_line_guide_positions()
	if points.is_empty():
		return
	var start := points[points.size() - 1]
	var end := to_local(_target)
	var distance := start.distance_to(end)
	# A folga é visual, não uma simulação de corda com colisão.
	var gravity_local := (global_basis.inverse() * Vector3.DOWN).normalized()
	var sag := minf(slack_sag, distance * 0.25) * pow(1.0 - _tension, 1.5)
	for i in range(1, 33):
		var t := float(i) / 32.0
		points.append(start.lerp(end, t) + gravity_local * sag * 4.0 * t * (1.0 - t))
	_line_mesh.mesh = _make_tube(points)

func _make_tube(points: PackedVector3Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var sides := 6
	for i in range(points.size()):
		var tangent := (points[mini(i+1, points.size()-1)] - points[maxi(i-1, 0)]).normalized()
		if tangent.length_squared() < 0.01:
			tangent = Vector3.FORWARD
		var reference := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var u := tangent.cross(reference).normalized()
		var v := tangent.cross(u).normalized()
		for j in range(sides):
			var angle := TAU * float(j) / sides
			vertices.append(points[i] + (u * cos(angle) + v * sin(angle)) * line_radius)
			if i > 0:
				var a := (i-1)*sides+j
				var b := (i-1)*sides+(j+1)%sides
				var c := i*sides+j
				var d := i*sides+(j+1)%sides
				indices.append_array([a,c,b,b,c,d])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
