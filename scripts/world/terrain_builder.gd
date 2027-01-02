@tool
extends RefCounted
## Constrói a malha e o material do terreno.

const WorldLayout := preload("res://scripts/world_layout.gd")

static func build(parent: Node3D, height: Callable, make_mat: Callable, tex_terrain: Texture2D, tex_lakebed: Texture2D) -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var xs := WorldLayout.terrain_axis(WorldLayout.TERRAIN_MIN.x, 60.0, 220)
	var zs := WorldLayout.terrain_axis(WorldLayout.TERRAIN_MIN.y, WorldLayout.TERRAIN_MAX.y, 180)
	var nx := xs.size() - 1
	var nz := zs.size() - 1

	for iz in range(nz + 1):
		var vz := float(iz) / float(nz)
		var z := zs[iz]
		for ix in range(nx + 1):
			var ux := float(ix) / float(nx)
			var x := xs[ix]
			var y: float = height.call(x, z)

			# Cores quentes e ricas (sem estourar claro!) estilo Wild Arms 2/3
			var col := Color(0.66, 0.45, 0.29) # Terra ocre quente da fronteira
			if y < 0.15:
				var deep_k := clampf((0.15 - y) / 3.4, 0.0, 1.0)
				col = Color(0.68, 0.59, 0.40).lerp(Color(0.20, 0.34, 0.38), deep_k)
			elif y < 0.75:
				var wet_k := clampf((0.75 - y) / 0.60, 0.0, 1.0)
				col = col.lerp(Color(0.50, 0.36, 0.24), wet_k)

			var sand := smoothstep(-0.08, 0.25, y) * (1.0 - smoothstep(0.78, 1.36, y))
			col = col.lerp(Color("d8b57f"), sand)
			st.set_color(col)
			st.set_uv(Vector2(ux * 14.0, vz * 14.0))
			var road := WorldLayout.road_distance(Vector2(x, z)) if x > 3.0 and x < 60.0 and absf(z) < 25.0 else 10.0
			st.set_uv2(Vector2(road, 0.0))
			st.add_vertex(Vector3(x, y, z))

	var stride := nx + 1
	for iz in range(nz):
		for ix in range(nx):
			var a := iz * stride + ix
			var b := a + 1
			var c := a + stride
			var d := c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "FilgaiaTerrain"
	mi.mesh = st.commit()
	var terrain_mat: ShaderMaterial = make_mat.call(Color(1.03, 1.01, 0.99), Color(0.36, 0.29, 0.52), 0.14)
	terrain_mat.set_shader_parameter("highlight_strength", 0.04)
	terrain_mat.set_shader_parameter("shade_softness", 0.18)
	if tex_terrain != null:
		terrain_mat.set_shader_parameter("albedo_tex", tex_terrain)
		terrain_mat.set_shader_parameter("use_texture", true)
		terrain_mat.set_shader_parameter("use_triplanar", true)
		terrain_mat.set_shader_parameter("triplanar_scale", 0.24)
	if tex_lakebed != null:
		terrain_mat.set_shader_parameter("secondary_tex", tex_lakebed)
		terrain_mat.set_shader_parameter("use_terrain_blend", true)
	mi.material_override = terrain_mat
	parent.add_child(mi)
	return terrain_mat
