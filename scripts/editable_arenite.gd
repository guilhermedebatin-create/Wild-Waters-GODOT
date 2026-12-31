@tool
extends Node3D
## Marco editável do cenário. A geometria é reconstruída a partir do Inspector.

enum Form { ROCK, WALL, GATE }
@export var form: Form = Form.ROCK:
	set(value):
		form = value
		_schedule_rebuild()
@export var dimensions := Vector3(8, 6, 8):
	set(value):
		dimensions = value
		_schedule_rebuild()
@export var variation := 1.0:
	set(value):
		variation = value
		_schedule_rebuild()

const Landscape := preload("res://scripts/oasis_landscape.gd")
static var _stone: ShaderMaterial
var _generated: Node3D

func _schedule_rebuild() -> void:
	if is_node_ready():
		_rebuild.call_deferred()

func _ready() -> void:
	_rebuild()

func _material() -> ShaderMaterial:
	if _stone == null:
		_stone = ShaderMaterial.new()
		_stone.shader = preload("res://shaders/wa_toon.gdshader")
		_stone.set_shader_parameter("base_color", Color(0.82, 0.55, 0.40))
		_stone.set_shader_parameter("shadow_tint", Color(0.38, 0.29, 0.48))
		_stone.set_shader_parameter("albedo_tex", preload("res://assets/textures/wa_sandstone_cliff.png"))
		_stone.set_shader_parameter("use_texture", true)
		_stone.set_shader_parameter("use_triplanar", true)
		_stone.set_shader_parameter("triplanar_scale", 0.12)
		_stone.set_shader_parameter("strata_strength", 0.72)
	return _stone

func _box(p: Vector3, size: Vector3) -> void:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	item.mesh = mesh
	item.position = p
	item.material_override = _material()
	_generated.add_child(item)

func _rebuild() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_generated):
		remove_child(_generated)
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "GeometriaGerada"
	add_child(_generated, false, Node.INTERNAL_MODE_BACK)
	var d := dimensions.abs().max(Vector3.ONE * 0.1)
	if form == Form.ROCK:
		Landscape.rock_mass(_generated, Vector3.ZERO, Vector2(d.x, d.z) * 0.5, d.y, _material(), variation)
		Landscape.rock_mass(_generated, Vector3(d.x * 0.20, 0.1, d.z * 0.15),
			Vector2(d.x, d.z) * 0.30, d.y * 0.65, _material(), variation + 1.0)
	elif form == Form.WALL:
		var count := maxi(1, roundi(d.x / 1.55))
		for tier in range(3):
			for i in range(count):
				_box(Vector3(-d.x * 0.5 + (i + 0.5) * d.x / count, d.y * (tier + 0.5) / 3.0, 0),
					Vector3(d.x / count - 0.025, d.y / 3.0 - 0.01, d.z))
	else:
		for side in [-1.0, 1.0]:
			for tier in range(5):
				_box(Vector3(0, d.y * (tier + 0.5) / 5.0, side * (d.z * 0.5 - d.x * 0.43)),
					Vector3(d.x, d.y / 5.0 - 0.015, d.x * 0.86))
		_box(Vector3(0, d.y + 0.35, 0), Vector3(d.x * 1.1, 0.8, d.z))

func walk_colliders() -> Array:
	var d := dimensions.abs()
	if form == Form.ROCK:
		return [{"type": "ellipse", "x": global_position.x, "z": global_position.z,
			"rx": d.x * 0.43 * global_basis.x.length(), "rz": d.z * 0.43 * global_basis.z.length(),
			"ux": global_basis.x.normalized().x, "uz": global_basis.x.normalized().z,
			"vx": global_basis.z.normalized().x, "vz": global_basis.z.normalized().z}]
	var result: Array = []
	if form == Form.WALL:
		result.append(_box_collider(Vector3.ZERO, d.x * 0.5, d.z * 0.5))
	else:
		for side in [-1.0, 1.0]:
			result.append(_box_collider(Vector3(0, 0, side * (d.z * 0.5 - d.x * 0.43)), d.x * 0.5, d.x * 0.43))
	return result

func _box_collider(offset: Vector3, hx: float, hz: float) -> Dictionary:
	var p := to_global(offset)
	var x := global_basis.x
	var z := global_basis.z
	return {"type": "obb", "x": p.x, "z": p.z, "hx": hx * x.length(), "hz": hz * z.length(),
		"rx": x.normalized().x, "rz": x.normalized().z, "fx": z.normalized().x, "fz": z.normalized().z}
