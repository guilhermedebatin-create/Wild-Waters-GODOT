@tool
extends RefCounted
## Cria a superfície e a textura de profundidade usando o perfil do terreno.

const WorldLayout := preload("res://scripts/world_layout.gd")

static func build(parent: Node3D, height: Callable, shader: Shader) -> ShaderMaterial:
	var pm := PlaneMesh.new()
	var extent := WorldLayout.TERRAIN_MAX - WorldLayout.TERRAIN_MIN
	pm.size = extent
	pm.subdivide_width = 144
	pm.subdivide_depth = 144

	var water_mat := ShaderMaterial.new()
	water_mat.shader = shader
	# Profundidade em coordenadas do mapa evita descontinuidades do depth buffer
	# nas bordas da tela e mantém a cor coerente ao girar a câmera.
	var depth_image := Image.create(256, 256, false, Image.FORMAT_R8)
	for iz in range(256):
		var z := WorldLayout.TERRAIN_MIN.y + extent.y * (float(iz) + 0.5) / 256.0
		for ix in range(256):
			var x := WorldLayout.TERRAIN_MIN.x + extent.x * (float(ix) + 0.5) / 256.0
			var depth := clampf((0.08 - height.call(x, z)) / 6.0, 0.0, 1.0)
			depth_image.set_pixel(ix, iz, Color(depth, 0.0, 0.0))
	water_mat.set_shader_parameter("bed_depth_tex", ImageTexture.create_from_image(depth_image))

	var water := MeshInstance3D.new()
	water.name = "LagoonWater"
	water.mesh = pm
	var center := (WorldLayout.TERRAIN_MIN + WorldLayout.TERRAIN_MAX) * 0.5
	water.position = Vector3(center.x, 0.08, center.y)
	water.material_override = water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)
	return water_mat
