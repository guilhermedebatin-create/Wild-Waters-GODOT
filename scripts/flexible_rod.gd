extends Node3D
## Prefab do kit. O cabo fica na origem, a haste aponta para -Z.
## Em jogo o controlador avança o esqueleto depois da pose das mãos.

@export var default_model: PackedScene
@export var markers: Dictionary
@export var auto_update := true:
	set(value):
		auto_update = value
		set_process(value)
@export_group("Encaixe")
@export_range(0.5, 4.0, 0.01, "suffix:m") var length_m := 2.05
@export var grip_offset := 0.0
@export var mirror_handle := false
@export_range(0.0, 0.5) var warm_fill := 0.0
@export var knob_rest: Vector3
@export_group("Resposta visual")
@export_range(0.1, 3.0) var stiffness := 1.0
@export_range(0.1, 3.0) var resistance := 1.0
@export_range(0.1, 2.0) var sensitivity := 1.0
@export_range(0.0, 140.0) var maximum_bend_degrees := 85.0
@export_range(1.0, 40.0) var spring_frequency := 14.0
@export_range(0.1, 2.0) var damping_ratio := 0.66
@export_range(0.0, 30.0) var reel_speed := 12.0
@export_range(0.0005, 0.015) var line_radius := 0.0033
@export_range(0.0, 0.9) var slack_sag := 0.28

var skeleton: Skeleton3D
var tip := Marker3D.new()
var _knob := Marker3D.new()
var _model: Node3D
var _flex_ids: Array[int] = []
var _reel_id: int
var _knob_local: Vector3
var _markers: Array = []
var _bend := Vector3.ZERO
var _velocity := Vector3.ZERO
var _clock := 0.0
var _target := Vector3.ZERO
var _tension := 0.0
var _reeling := false
var _line_active := false
var reel_angle := 0.0
var _line_mesh := MeshInstance3D.new()
var _tube := ArrayMesh.new()
var _line_material := StandardMaterial3D.new()
var _indices := PackedInt32Array()
const SIDES := 6

func _ready() -> void:
	set_process(auto_update)
	_model = default_model.instantiate()
	add_child(_model)
	var ratio := length_m / float(markers.length)
	_model.scale = Vector3(-ratio if mirror_handle else ratio, ratio, ratio)
	_model.position.z = grip_offset * ratio
	skeleton = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i in range(12):
		var id := skeleton.find_bone("Flex_%02d" % i)
		assert(id >= 0, "Osso Flex ausente")
		_flex_ids.append(id)
	_reel_id = skeleton.find_bone("Crank")
	_knob_local = skeleton.get_bone_global_rest(_reel_id).affine_inverse() * knob_rest
	tip.name = "Tip"
	_knob.name = "Knob"
	add_child(tip)
	add_child(_knob)
	set_crank_angle(0.0)
	# Os pontos do JSON são gravados nos prefabs para entrarem também no PCK.
	for marker in [markers.spool] + markers.guides:
		var pos: Array = marker.position
		var bindings := []
		for entry in marker.weights:
			var id := skeleton.find_bone(entry[0])
			var rest := skeleton.get_bone_global_rest(id).affine_inverse() * Vector3(pos[0], pos[1], pos[2])
			bindings.append([id, rest, float(entry[1])])
		_markers.append(bindings)
	_line_mesh.name = "DynamicFishingLine"
	_line_mesh.mesh = _tube
	_line_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_material.vertex_color_use_as_albedo = true
	_line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_line_material.render_priority = 10
	_line_mesh.material_override = _line_material
	add_child(_line_mesh)
	update_rod(0.0)

func apply_watercolor(template: ShaderMaterial) -> void:
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for i in range(part.mesh.get_surface_count()):
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if not source: continue
			var paint := template.duplicate() as ShaderMaterial
			paint.set_shader_parameter("base_color", source.albedo_color)
			if warm_fill > 0.:
				# A madeira escura do kit perde os veios na sombra do cânion.
				paint.set_shader_parameter("emissive_color", Color(0.50, 0.31, 0.16))
				paint.set_shader_parameter("emissive_strength", warm_fill)
			paint.set_shader_parameter("albedo_tex", source.albedo_texture)
			paint.set_shader_parameter("use_texture", source.albedo_texture != null)
			paint.set_shader_parameter("use_triplanar", false)
			paint.set_shader_parameter("rim_strength", 0.12)
			part.set_surface_override_material(i, paint)

func set_fishing_state(target_world: Vector3, tension: float, reeling := false, active := true) -> void:
	_target = target_world
	_tension = clampf(tension, 0.0, 1.0)
	_reeling = reeling
	_line_active = active

func _process(delta: float) -> void:
	update_rod(delta)

func reset_bend() -> void:
	_bend = Vector3.ZERO
	_velocity = Vector3.ZERO
	update_rod(0.0)

func update_rod(delta: float) -> void:
	_clock += delta
	# Durante o arremesso a inércia atua para baixo. Quando a linha estica,
	# a direção passa a ser a da boca do peixe, no espaço do esqueleto.
	var direction := Vector3.DOWN
	if _line_active:
		direction = (skeleton.to_local(_target) - Vector3.FORWARD * float(markers.flex_start)).normalized()
	var axis := Vector3.FORWARD.cross(direction)
	# A rigidez regula a resposta inicial e a resistência reduz a flexão perto do limite.
	var compliance := lerpf(1.0, 1.0 / resistance, _tension * _tension)
	var force := pow(_tension, 1.0 / sensitivity) * compliance / stiffness
	var extent := deg_to_rad(maximum_bend_degrees) * minf(1.0, force)
	var desired := axis * extent / maxf(0.55, axis.length())
	var remaining := minf(delta, 0.1)
	while remaining > 0.000001:
		var h := minf(remaining, 1.0 / 120.0)
		_velocity += ((desired - _bend) * spring_frequency * spring_frequency - 2.0 * damping_ratio * spring_frequency * _velocity) * h
		_bend += _velocity * h
		remaining -= h
	_bend = _bend.limit_length(deg_to_rad(maximum_bend_degrees))
	var vibration := 0.018 * sin(_clock * 24.0) * _bend.length() + 0.008 * sin(_clock * 31.0) * minf(_velocity.length(), 2.0)
	var bend_axis := _bend.normalized() if _bend.length() > 0.00001 else Vector3.RIGHT
	for i in range(_flex_ids.size()):
		var bone := _flex_ids[i]
		var t := float(i) / (_flex_ids.size() - 1)
		var weight := (0.35 + 1.4 * t) / (1.05 * _flex_ids.size())
		var axis_bone := (skeleton.get_bone_global_rest(bone).basis.inverse() * bend_axis).normalized()
		var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(bone, rest * Quaternion(axis_bone, (_bend.length() + vibration * t * t) * weight))
	if auto_update:
		set_crank_angle(reel_angle + (reel_speed * delta if _reeling else 0.0))
	skeleton.force_update_all_bone_transforms()
	tip.position = _marker_position(_markers.back())
	if not _line_active:
		_line_mesh.hide()
	elif auto_update:
		var span := PackedVector3Array()
		for i in range(1, 33):
			var t := i / 32.0
			span.append(tip.global_position.lerp(_target, t) + Vector3.DOWN * slack_sag * (1.0 - _tension) * 4.0 * t * (1.0 - t))
		draw_line(span, PackedColorArray(), Color.WHITE)

func _marker_position(bindings: Array) -> Vector3:
	var p := Vector3.ZERO
	for entry in bindings:
		p += (skeleton.get_bone_global_pose(entry[0]) * entry[1]) * entry[2]
	return to_local(skeleton.to_global(p))

func get_line_guide_positions() -> PackedVector3Array:
	var points := PackedVector3Array()
	for bindings in _markers:
		points.append(_marker_position(bindings))
	return points

func set_crank_angle(angle: float) -> void:
	reel_angle = fposmod(angle, TAU)
	var rest := skeleton.get_bone_rest(_reel_id).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(_reel_id, rest * Quaternion(Vector3.RIGHT, reel_angle))
	_knob.position = to_local(skeleton.to_global(skeleton.get_bone_global_pose(_reel_id) * _knob_local))

func support_point() -> Vector3:
	return _knob.global_position

## Tubo único desde o carretel, sem uma segunda linha sobreposta na ponta.
func draw_line(span: PackedVector3Array, colors: PackedColorArray, tint: Color) -> void:
	var points := get_line_guide_positions()
	var inverse := global_transform.affine_inverse()
	for point in span:
		points.append(inverse * point)
	_line_material.albedo_color = tint
	_line_mesh.show()
	var vertices := PackedVector3Array()
	var shades := PackedColorArray()
	vertices.resize(points.size() * SIDES)
	shades.resize(vertices.size())
	if _indices.size() != (points.size() - 1) * SIDES * 6:
		_indices.clear()
		for i in range(1, points.size()):
			for j in range(SIDES):
				var a := (i - 1) * SIDES + j
				var b := (i - 1) * SIDES + (j + 1) % SIDES
				_indices.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	# Conserva o fio legível na câmera de batalha, mesmo longe do jogador.
	var camera := get_viewport().get_camera_3d()
	var pixel := 0.0
	var eye := Vector3.ZERO
	if camera:
		eye = to_local(camera.global_position)
		pixel = 2.0 * tan(deg_to_rad(camera.fov * 0.5)) / maxf(1.0, get_viewport().get_visible_rect().size.y)
	var normal := Vector3.RIGHT
	for i in range(points.size()):
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if tangent.is_zero_approx(): tangent = Vector3.FORWARD
		if absf(normal.dot(tangent)) > 0.98:
			normal = Vector3.UP if absf(tangent.y) < 0.95 else Vector3.RIGHT
		var binormal := tangent.cross(normal).normalized()
		normal = binormal.cross(tangent)
		var radius := maxf(line_radius, minf(0.012, pixel * 0.62 * eye.distance_to(points[i])))
		var shade := colors[i - _markers.size()] if i >= _markers.size() and not colors.is_empty() else Color.WHITE
		for j in range(SIDES):
			var angle := TAU * j / SIDES
			vertices[i * SIDES + j] = points[i] + (normal * cos(angle) + binormal * sin(angle)) * radius
			shades[i * SIDES + j] = shade
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_INDEX] = _indices
	_tube.clear_surfaces()
	_tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
