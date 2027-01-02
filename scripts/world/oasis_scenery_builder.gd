@tool
extends RefCounted
## Monta a paisagem e os limites da margem.

const OasisLandscape := preload("res://scripts/oasis_landscape.gd")

static func build(parent: Node3D, height: Callable, make_mat: Callable, terrain_mat: Material) -> void:
	OasisLandscape.build(parent, height, make_mat, terrain_mat)
	_build_shore_details(parent, height, make_mat)

	# Mureta de arenito e cerca de fronteira na borda oeste do acampamento (abertura livre no Píer!)
	var rim_root := Node3D.new()
	rim_root.name = "CampCliffCoping"
	parent.add_child(rim_root)
	var m_fence: ShaderMaterial = make_mat.call(Color(0.54, 0.36, 0.22), Color(0.34, 0.27, 0.48), 0.12, 0.0, false, 1)
	var rim_spans := [[-12.5, 0.3], [4.8, 13.5]]
	for span in rim_spans:
		var start_z: float = span[0]
		var end_z: float = span[1]
		var sections := int(ceil((end_z - start_z) / 1.6))
		for i in range(sections + 1):
			var z: float = lerpf(start_z, end_z, float(i) / float(sections))
			var x: float = 4.25 + sin(z * 0.42) * 0.25
			var y: float = height.call(x, z)
			var post := MeshInstance3D.new()
			var post_mesh := BoxMesh.new()
			post_mesh.size = Vector3(0.16, 1.15, 0.16)
			post.mesh = post_mesh
			post.position = Vector3(x, y + 0.575, z)
			post.material_override = m_fence
			rim_root.add_child(post)
			if i == sections:
				continue
			var nz: float = lerpf(start_z, end_z, float(i + 1) / float(sections))
			var nx: float = 4.25 + sin(nz * 0.42) * 0.25
			var ny: float = height.call(nx, nz)
			var dx: float = nx - x
			var dy: float = ny - y
			var dz: float = nz - z
			var horizontal: float = Vector2(dx, dz).length()
			var section_length: float = Vector3(dx, dy, dz).length()
			var center := Vector3((x + nx) * 0.5, (y + ny) * 0.5, (z + nz) * 0.5)
			var rot := Vector3(-atan2(dy, horizontal), atan2(dx, dz), 0.0)
			_add_box(rim_root, make_mat, center + Vector3(0.0, 0.16, 0.0), Vector3(0.46, 0.34, section_length + 0.02), Color(0.84, 0.68, 0.52), Vector3(rad_to_deg(rot.x), rad_to_deg(rot.y), 0.0), Color(0.36, 0.28, 0.52))
			for rail_height in [0.55, 0.95]:
				var rail := MeshInstance3D.new()
				var rail_mesh := BoxMesh.new()
				rail_mesh.size = Vector3(0.12, 0.12, section_length + 0.03)
				rail.mesh = rail_mesh
				rail.position = center + Vector3(0.0, rail_height, 0.0)
				rail.rotation = rot
				rail.material_override = m_fence
				rim_root.add_child(rail)
				

static func _add_box(parent: Node3D, make_mat: Callable, pos: Vector3, size: Vector3, col: Color, rot_deg := Vector3.ZERO, shadow_tint := Color(0.38, 0.32, 0.56), paint_mode := 0) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = make_mat.call(col, shadow_tint, 0.22, 0.0, false, paint_mode)
	parent.add_child(mi)
	return mi
static func _build_shore_details(parent: Node3D, height: Callable, make_mat: Callable) -> void:
	var root := Node3D.new()
	root.name = "ShoreDetails"
	parent.add_child(root)
	var wood: Material = make_mat.call(Color(0.43, 0.31, 0.21), Color(0.30, 0.24, 0.32), 0.12, 0.0, false, 1)
	var clay: Material = make_mat.call(Color(0.72, 0.37, 0.24), Color(0.38, 0.25, 0.32), 0.12, 0.0, false, 0)
	var cloth: Material = make_mat.call(Color(0.34, 0.61, 0.58), Color(0.28, 0.35, 0.40), 0.12, 0.0, false, 0)
	var center := Vector2(-26.46, 0.0)
	for i in range(24):
		var a := TAU * (float(i) + 0.28 * sin(float(i) * 7.1)) / 24.0
		var outward := Vector2.from_angle(a)
		var shore := center
		while OasisLandscape.coast_distance(shore.x, shore.y) > 0.0 and shore.distance_to(center) < 48.0:
			shore += outward * 0.25
		var p := shore + outward * (0.9 + 0.3 * sin(float(i) * 3.7))
		if p.x > -2.0 and absf(p.y) < 24.0:
			continue
		var y: float = height.call(p.x, p.y)
		if y < 0.08 or y > 4.0:
			continue
		var tangent := outward.orthogonal()
		var neighbor: float = height.call(p.x + tangent.x * 0.8, p.y + tangent.y * 0.8)
		if absf(neighbor - y) > 0.4:
			continue
		if i % 3 == 0:
			_shore_logs(root, p, y, a, wood, height)
		elif i % 3 == 1:
			_shore_pots(root, p, y, clay)
		else:
			_shore_marker(root, p, y, a, wood, cloth)
static func _shore_piece(root: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = pos
	piece.rotation = rot
	piece.material_override = mat
	root.add_child(piece)
static func _shore_cylinder(root: Node3D, top: float, bottom: float, length: float, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = length
	mesh.radial_segments = 10
	_shore_piece(root, mesh, pos, rot, mat)
static func _shore_logs(root: Node3D, p: Vector2, y: float, a: float, wood: Material, height: Callable) -> void:
	var tangent := Vector2.from_angle(a).orthogonal()
	var y0: float = height.call(p.x - tangent.x * 0.8, p.y - tangent.y * 0.8)
	var y1: float = height.call(p.x + tangent.x * 0.8, p.y + tangent.y * 0.8)
	if absf(y0 - y) < 0.15 and absf(y1 - y) < 0.15:
		_shore_cylinder(root, 0.12, 0.16, 1.8, Vector3(p.x, y + 0.12, p.y), Vector3(0.0, -a + PI * 0.5, PI * 0.5), wood)
	var q := p + Vector2.from_angle(a) * 0.45
	var h: float = height.call(q.x, q.y)
	var h0: float = height.call(q.x - tangent.x * 0.5, q.y - tangent.y * 0.5)
	var h1: float = height.call(q.x + tangent.x * 0.5, q.y + tangent.y * 0.5)
	if h > 0.08 and absf(h0 - h) < 0.12 and absf(h1 - h) < 0.12:
		_shore_cylinder(root, 0.07, 0.10, 1.1, Vector3(q.x, h + 0.08, q.y), Vector3(0.0, -a + PI * 0.5, PI * 0.5), wood)
static func _shore_pots(root: Node3D, p: Vector2, y: float, clay: Material) -> void:
	var body := SphereMesh.new()
	body.radius = 0.32
	body.height = 0.58
	body.radial_segments = 12
	body.rings = 6
	_shore_piece(root, body, Vector3(p.x, y + 0.29, p.y), Vector3.ZERO, clay)
	_shore_cylinder(root, 0.16, 0.19, 0.18, Vector3(p.x, y + 0.61, p.y), Vector3.ZERO, clay)
	_shore_cylinder(root, 0.20, 0.20, 0.05, Vector3(p.x, y + 0.72, p.y), Vector3.ZERO, clay)
static func _shore_marker(root: Node3D, p: Vector2, y: float, a: float, wood: Material, cloth: Material) -> void:
	_shore_cylinder(root, 0.065, 0.09, 1.35, Vector3(p.x, y + 0.675, p.y), Vector3.ZERO, wood)
	_shore_cylinder(root, 0.04, 0.04, 0.9, Vector3(p.x, y + 1.16, p.y), Vector3(0.0, -a, PI * 0.5), wood)
	var flag := BoxMesh.new()
	flag.size = Vector3(0.46, 0.34, 0.035)
	var side := Vector2.from_angle(a) * 0.23
	_shore_piece(root, flag, Vector3(p.x + side.x, y + 0.98, p.y + side.y), Vector3(0.0, -a, 0.0), cloth)
