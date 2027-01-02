@tool
extends Node3D

func _ready() -> void:
	_make_net()
	_make_goods()
	_make_hoops()
func _box(pos: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	mesh.material = material
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = pos
	add_child(item)
func _make_net() -> void:
	var rope := Color(0.75, 0.66, 0.46)
	for i in range(7):
		_box(Vector3(1.5 + 0.2 * i, 0.67, 3.5), Vector3(0.025, 0.025, 1.2), rope)
		_box(Vector3(2.1, 0.68, 2.9 + 0.2 * i), Vector3(1.2, 0.025, 0.025), rope)
func _make_goods() -> void:
	var colors := [Color(0.75, 0.14, 0.08), Color(0.96, 0.55, 0.08), Color(0.45, 0.64, 0.13)]
	for i in range(9):
		var mesh := SphereMesh.new()
		mesh.radius = 0.12
		mesh.height = 0.24
		mesh.radial_segments = 8
		mesh.rings = 4
		var material := StandardMaterial3D.new()
		material.albedo_color = colors[i % 3]
		material.roughness = 0.9
		mesh.material = material
		var item := MeshInstance3D.new()
		item.mesh = mesh
		item.position = Vector3(7.18 + 0.22 * (i % 3), 2.13, -7.62 + 0.22 * int(i / 3.0))
		add_child(item)

func _hoop(pos: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.31
	mesh.bottom_radius = 0.31
	mesh.height = 0.06
	mesh.radial_segments = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.55, 0.50, 0.42)
	material.roughness = 0.8
	mesh.material = material
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = pos
	add_child(item)
func _make_hoops() -> void:
	for b_name in ["Market_Barrel_1", "Market_Barrel_2"]:
		var barrel := get_parent().get_node(b_name) as Node3D
		_hoop(barrel.position + Vector3(0, 0.35, 0))
		_hoop(barrel.position + Vector3(0, -0.35, 0))
