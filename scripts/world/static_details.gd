@tool
extends RefCounted

## Only direct, static primitive children. Leave animated pivots and collision nodes intact.
static func merge(parent: Node3D) -> void:
	var groups := {}
	for child in parent.get_children():
		if child is MeshInstance3D and child.mesh is PrimitiveMesh and child.material_override:
			var key := child.material_override as Material
			if not groups.has(key):
				groups[key] = []
			groups[key].append(child)
	for mat in groups:
		if groups[mat].size() < 2:
			continue
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in groups[mat]:
			surface.append_from(part.mesh,0,part.transform)
			parent.remove_child(part)
			part.queue_free()
		var batch := MeshInstance3D.new()
		batch.mesh = surface.commit()
		batch.material_override = mat
		parent.add_child(batch)
