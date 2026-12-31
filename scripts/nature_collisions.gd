@tool
extends Node3D
## Gera colisões simples para rochas e cactos posicionados em NatureAssets.
## Relva e folhagem baixa permanecem atravessáveis.

@export_range(0.25, 0.5, 0.01) var rock_radius_factor := 0.43:
	set(value):
		rock_radius_factor = value
		if is_node_ready():
			_rebuild.call_deferred()
@export_range(0.1, 0.5, 0.01) var cactus_radius_factor := 0.25:
	set(value):
		cactus_radius_factor = value
		if is_node_ready():
			_rebuild.call_deferred()
var _rock_shapes: Array[CollisionShape3D] = []

func _ready() -> void:
	_rebuild()

func _mesh_bounds(node: Node, transform_to_item: Transform3D, boxes: Array[AABB]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		boxes.append(transform_to_item * (node as MeshInstance3D).get_aabb())
	for child in node.get_children():
		var child_transform := transform_to_item
		if child is Node3D:
			child_transform = transform_to_item * (child as Node3D).transform
		_mesh_bounds(child, child_transform, boxes)

func _rebuild() -> void:
	_rock_shapes.clear()
	for group in get_children():
		if not group is Node3D:
			continue
		for item in group.get_children():
			if not item is Node3D:
				continue
			for existing in item.get_children(true):
				if existing.has_meta("nature_collision"):
					item.remove_child(existing)
					existing.queue_free()
			var label := str(item.name).to_lower()
			var rock := label.begins_with("rock")
			var cactus := label.begins_with("cactus")
			if not rock and not cactus:
				continue
			var boxes: Array[AABB] = []
			_mesh_bounds(item, Transform3D.IDENTITY, boxes)
			if boxes.is_empty():
				continue
			var bounds := boxes[0]
			for box in boxes:
				bounds = bounds.merge(box)
			var radius := minf(bounds.size.x, bounds.size.z) * (rock_radius_factor if rock else cactus_radius_factor)
			if radius < 0.04:
				continue
			var body := StaticBody3D.new()
			body.name = "NatureCollision"
			item.add_child(body, false, Node.INTERNAL_MODE_BACK)
			var shape_node := CollisionShape3D.new()
			var cylinder := CylinderShape3D.new()
			cylinder.radius = radius
			cylinder.height = maxf(0.2, bounds.size.y * 0.8)
			shape_node.shape = cylinder
			shape_node.position = bounds.get_center()
			body.add_child(shape_node)
			body.set_meta("nature_collision", true)
			if rock:
				_rock_shapes.append(shape_node)

func get_water_obstacles() -> Array:
	var result: Array = []
	for shape_node in _rock_shapes:
		if not is_instance_valid(shape_node):
			continue
		var cylinder := shape_node.shape as CylinderShape3D
		var basis := shape_node.global_basis
		var center := shape_node.global_position
		var half_height := cylinder.height * 0.5 * basis.y.length()
		if center.y + half_height < -0.45 or center.y - half_height > 0.5:
			continue
		var radius := cylinder.radius * maxf(basis.x.length(), basis.z.length())
		result.append({"x": center.x, "z": center.z, "r": radius})
	return result
