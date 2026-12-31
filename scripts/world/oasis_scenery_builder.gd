@tool
extends RefCounted
## Monta a paisagem e os limites da margem.

const OasisLandscape := preload("res://scripts/oasis_landscape.gd")
const CanyonGeometry := preload("res://scripts/world/canyon_geometry.gd")

static func build(parent: Node3D, height: Callable, make_mat: Callable, terrain_mat: Material) -> void:
	OasisLandscape.build(parent, height, make_mat, Callable(CanyonGeometry, "add_sculpted_butte"), terrain_mat)

	# Mureta de arenito e cerca de fronteira na borda oeste do acampamento (abertura livre no Píer!)
	var rim_root := Node3D.new()
	rim_root.name = "CampCliffCoping"
	parent.add_child(rim_root)
	var m_fence: ShaderMaterial = make_mat.call(Color(0.54, 0.36, 0.22), Color(0.34, 0.27, 0.48), 0.12, 0.0, false, 1)
	var rim_spans := [
		[-11.2, -7.8, -4.4, -1.0],
		[6.1, 9.2, 12.2],
	]
	for span_idx in range(rim_spans.size()):
		var z_list: Array = rim_spans[span_idx]
		for zi in range(z_list.size()):
			var rz: float = float(z_list[zi])
			var rx: float = 4.25 + sin(rz * 0.42) * 0.25
			var ry: float = height.call(rx, rz)
			_add_box(rim_root, make_mat, Vector3(rx, ry + 0.16, rz), Vector3(0.46, 0.34, 2.65), Color(0.84, 0.68, 0.52), Vector3(0.0, sin(rz * 0.3) * 4.5, 0.0), Color(0.36, 0.28, 0.52), 3)
			var post := MeshInstance3D.new()
			var pm_r := CylinderMesh.new(); pm_r.top_radius = 0.065; pm_r.bottom_radius = 0.085; pm_r.height = 0.88; pm_r.radial_segments = 6
			post.mesh = pm_r
			post.position = Vector3(rx + 0.16, ry + 0.44, rz - 1.05)
			post.material_override = m_fence
			rim_root.add_child(post)
			if zi < z_list.size() - 1:
				var next_z: float = float(z_list[zi + 1])
				var mid_z: float = (rz + next_z) * 0.5 - 1.05
				var rail := MeshInstance3D.new()
				var rb := BoxMesh.new(); rb.size = Vector3(0.06, 0.07, absf(next_z - rz) + 0.15)
				rail.mesh = rb
				rail.position = Vector3(rx + 0.16, ry + 0.72, mid_z)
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
