@tool
extends Node3D
class_name PlayerHouse

@export_group("Aquarela (Wild Arms 3)")
@export_range(0.0, 0.6, 0.01) var watercolor_wash_strength: float = 0.24
@export_range(0.0, 0.25, 0.005) var watercolor_paper_strength: float = 0.045
@export_range(0.0, 0.6, 0.01) var pigment_edge_strength: float = 0.20

@export_group("Ambiente da casa")
@export var chimney_smoke_enabled := true
@export_range(0.0, 2.0, 0.05) var wind_strength := 1.0
@export_range(0.0, 3.0, 0.05) var lantern_night_energy := 1.15

const WatercolorTexRes := preload("res://scripts/watercolor_tex.gd")

var _toon_shader: Shader
var _wc_paper_tex: Texture2D
var _wc_wash_tex: Texture2D
var _tex_wood: Texture2D
var _tex_shingles: Texture2D
var _tex_stone: Texture2D

var _mats: Array[ShaderMaterial] = []
var _lantern_pivot: Node3D
var _lantern_light: OmniLight3D
var _lantern_glow: StandardMaterial3D
var _house_fx: Node3D
var _smoke: Node3D
var _smoke_sprites: Array[Sprite3D] = []
var _cabin_sway: MeshInstance3D
var _ambient_phase := 1
var _weather := 0
var _fx_time := 0.0
static var _sway_mesh: ArrayMesh
static var _smoke_texture: ImageTexture
const CABIN_LAMP_PIVOT := Vector3(-0.64, 1.82, 1.94)
var house_lv: int = 1

func set_house_level(lv: int) -> void:
	var clamped: int = clampi(lv, 1, 3)
	if clamped == house_lv and (get_node_or_null("HouseVisuals") != null or (clamped == 1 and get_node_or_null("CabanaNivel1") != null)):
		return
	house_lv = clamped
	_build_architecture()
	_refresh_house_effects()

func _ready() -> void:
	if _toon_shader == null:
		_toon_shader = load("res://shaders/wa_toon.gdshader") as Shader
	if _tex_wood == null:
		_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	if _tex_shingles == null:
		_tex_shingles = load("res://assets/textures/wa_roof_shingles.png") as Texture2D
	if _tex_stone == null:
		_tex_stone = load("res://assets/textures/wa_stone_masonry.png") as Texture2D
	if _wc_paper_tex == null or _wc_wash_tex == null:
		_wc_paper_tex = WatercolorTexRes.create_paper_texture(256)
		_wc_wash_tex = WatercolorTexRes.create_wash_texture(256)

	_lantern_light = get_node_or_null("LanternLight") as OmniLight3D
	_build_architecture()
	_refresh_house_effects()

func configure_shared_resources(
	toon_shader: Shader,
	paper_tex: Texture2D,
	wash_tex: Texture2D,
	tex_wood: Texture2D,
	tex_shingles: Texture2D,
	tex_stone: Texture2D
) -> void:
	_toon_shader = toon_shader
	_wc_paper_tex = paper_tex
	_wc_wash_tex = wash_tex
	_tex_wood = tex_wood
	_tex_shingles = tex_shingles
	_tex_stone = tex_stone

func set_watercolor_params(wash_s: float, paper_s: float, edge_s: float) -> void:
	watercolor_wash_strength = wash_s
	watercolor_paper_strength = paper_s
	pigment_edge_strength = edge_s
	for m in _mats:
		m.set_shader_parameter("watercolor_wash_strength", wash_s)
		m.set_shader_parameter("watercolor_paper_strength", paper_s)
		m.set_shader_parameter("pigment_edge_strength", edge_s)

func get_lantern_light() -> OmniLight3D:
	return _lantern_light

func get_interact_world_pos() -> Vector3:
	var m: Marker3D = get_node_or_null("DoorAnchor") as Marker3D
	return m.global_position if m != null else global_position

func set_ambient_phase(phase: int, weather: int = 0) -> void:
	_ambient_phase = clampi(phase, 0, 3)
	_weather = weather

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_fx_time += delta
	_animate_smoke()
	var wind := wind_strength * (1.55 if _weather == 1 else (1.25 if _weather == 2 else 1.0))
	var sway_z := (sin(_fx_time * 1.45) * 0.65 + sin(_fx_time * 2.7 + 0.8) * 0.35) * wind
	var sway_x := cos(_fx_time * 1.15 + 0.6) * wind * 0.65
	if is_instance_valid(_cabin_sway):
		_cabin_sway.set_blend_shape_value(0, clampf(sway_z, -1.0, 1.0))
		_cabin_sway.set_blend_shape_value(1, clampf(sway_x, -1.0, 1.0))
	if _lantern_pivot != null:
		_lantern_pivot.rotation = Vector3(sway_x * 0.10, 0.0, sway_z * 0.16)
		if is_instance_valid(_lantern_light):
			_lantern_light.position = _lantern_pivot.transform * Vector3(0, -0.23, 0.02)
	var strength := lantern_night_energy if _ambient_phase == 3 else (0.72 if _ambient_phase in [0, 2] else 0.08)
	var flicker := 1.0 + 0.055 * sin(_fx_time * 7.3) + 0.035 * sin(_fx_time * 12.1 + 1.0)
	if is_instance_valid(_lantern_light):
		_lantern_light.light_color = Color(1.0, 0.43, 0.16) if _ambient_phase == 3 else Color(1.0, 0.72, 0.36)
		_lantern_light.light_energy = strength * flicker
	if _lantern_glow != null:
		_lantern_glow.emission = Color(1.0, 0.23, 0.05) if _ambient_phase == 3 else Color(1.0, 0.45, 0.12)
		_lantern_glow.emission_energy_multiplier = (0.20 + strength * 1.6) * flicker

func _refresh_house_effects() -> void:
	if Engine.is_editor_hint():
		return
	if is_instance_valid(_house_fx):
		remove_child(_house_fx)
		_house_fx.queue_free()
	_house_fx = Node3D.new()
	_house_fx.name = "HouseAtmosphere"
	add_child(_house_fx)
	_cabin_sway = null
	_smoke = null
	_smoke_sprites.clear()
	_lantern_pivot = Node3D.new()
	_lantern_pivot.name = "HangingLantern"
	_lantern_pivot.position = CABIN_LAMP_PIVOT if house_lv == 1 else Vector3(-0.82, 2.04, 2.18)
	_house_fx.add_child(_lantern_pivot)
	_lantern_glow = StandardMaterial3D.new()
	_lantern_glow.albedo_color = Color(1.0, 0.52, 0.16)
	_lantern_glow.emission_enabled = true
	_lantern_glow.emission = Color(1.0, 0.32, 0.07)
	if house_lv == 1:
		_apply_cabin_sway()
		# Small glint on the painted glass of the imported lantern.
		var glint := SphereMesh.new()
		glint.radius = 0.018
		glint.height = 0.060
		var flame := MeshInstance3D.new()
		flame.mesh = glint
		flame.material_override = _lantern_glow
		flame.position = Vector3(0.03, -0.23, 0.055)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lantern_pivot.add_child(flame)
	else:
		_build_hanging_lantern()
	if is_instance_valid(_lantern_light):
		_lantern_light.omni_range = 4.2
		_lantern_light.shadow_enabled = true
		_lantern_light.position = _lantern_pivot.position + Vector3(0, -0.23, 0.02)
	if chimney_smoke_enabled:
		_make_chimney_smoke()

func _build_hanging_lantern() -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.35, 0.20, 0.10)
	brass.metallic = 0.55
	brass.roughness = 0.55
	_add_cyl(_lantern_pivot, Vector3(0, -0.05, 0), 0.015, 0.015, 0.10, 6, brass)
	_add_cyl(_lantern_pivot, Vector3(0, -0.12, 0), 0.045, 0.13, 0.08, 8, brass)
	_add_cyl(_lantern_pivot, Vector3(0, -0.24, 0), 0.075, 0.065, 0.18, 8, _lantern_glow)
	_add_cyl(_lantern_pivot, Vector3(0, -0.35, 0), 0.10, 0.065, 0.05, 8, brass)
	for i in range(4):
		var angle := TAU * float(i) / 4.0
		_add_cyl(_lantern_pivot, Vector3(cos(angle) * 0.083, -0.24, sin(angle) * 0.083), 0.009, 0.009, 0.20, 5, brass)

func _apply_cabin_sway() -> void:
	var cabin := get_node_or_null("CabanaNivel1") as Node3D
	if cabin == null:
		return
	var meshes := cabin.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	_cabin_sway = meshes[0] as MeshInstance3D
	if _cabin_sway == null or _cabin_sway.mesh == null:
		return
	if _sway_mesh == null:
		var tr := Transform3D.IDENTITY
		var node: Node = _cabin_sway
		while node != null and node != self:
			if node is Node3D:
				tr = (node as Node3D).transform * tr
			node = node.get_parent()
		_sway_mesh = _make_sway_mesh(_cabin_sway.mesh, tr)
	if _sway_mesh != null:
		_cabin_sway.mesh = _sway_mesh

func _make_sway_mesh(source: Mesh, tr: Transform3D) -> ArrayMesh:
	var result := ArrayMesh.new()
	result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	result.add_blend_shape("LanternWindZ")
	result.add_blend_shape("LanternWindX")
	var inv := tr.affine_inverse()
	var normal_basis := tr.basis.inverse().transposed()
	var normal_inv := normal_basis.inverse()
	for surface in range(source.get_surface_count()):
		var arrays := source.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var shapes: Array = []
		for axis in [Vector3.BACK, Vector3.RIGHT]:
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			var sv := verts.duplicate()
			var sn := normals.duplicate()
			var st := tangents.duplicate()
			for i in range(verts.size()):
				var p: Vector3 = tr * verts[i]
				var radial := Vector2((p.x + 0.64) / 0.19, (p.z - 1.96) / 0.19).length()
				var weight := (1.0 - smoothstep(0.72, 1.22, radial)) * smoothstep(1.40, 1.45, p.y) * (1.0 - smoothstep(1.76, 1.84, p.y))
				if weight <= 0.0:
					continue
				var angle: float = (0.16 if axis == Vector3.BACK else 0.10) * weight
				var rot := Basis(axis, angle)
				sv[i] = inv * (CABIN_LAMP_PIVOT + rot * (p - CABIN_LAMP_PIVOT))
				if i < normals.size():
					sn[i] = (normal_inv * (rot * (normal_basis * normals[i]))).normalized()
				if st.size() >= i * 4 + 4:
					var tangent := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
					tangent = (inv.basis * (rot * (tr.basis * tangent))).normalized()
					st[i * 4] = tangent.x
					st[i * 4 + 1] = tangent.y
					st[i * 4 + 2] = tangent.z
			shape[Mesh.ARRAY_VERTEX] = sv
			if not sn.is_empty(): shape[Mesh.ARRAY_NORMAL] = sn
			if not st.is_empty(): shape[Mesh.ARRAY_TANGENT] = st
			shapes.append(shape)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
		result.surface_set_material(surface, source.surface_get_material(surface))
	return result

func _make_chimney_smoke() -> void:
	if _smoke_texture == null:
		const SIZE := 64
		var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		var noise := FastNoiseLite.new()
		noise.seed = 417
		noise.frequency = 0.085
		for y in range(SIZE):
			for x in range(SIZE):
				var uv := (Vector2(x, y) + Vector2(0.5, 0.5)) / float(SIZE) * 2.0 - Vector2.ONE
				var edge := 1.0 - smoothstep(0.30, 1.0, uv.length())
				var grain := 0.78 + 0.22 * noise.get_noise_2d(x, y)
				image.set_pixel(x, y, Color(1, 1, 1, clampf(edge * grain, 0.0, 1.0)))
		_smoke_texture = ImageTexture.create_from_image(image)
	_smoke = Node3D.new()
	_smoke.name = "ChimneySmoke"
	_smoke.position = Vector3(0.45, 3.60, -1.13) if house_lv == 1 else Vector3(1.58, 4.30, -0.92)
	_house_fx.add_child(_smoke)
	for i in range(18):
		var puff := Sprite3D.new()
		puff.texture = _smoke_texture
		puff.pixel_size = 0.01
		puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		puff.shaded = false
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_smoke.add_child(puff)
		_smoke_sprites.append(puff)
	_animate_smoke()

func _animate_smoke() -> void:
	if not is_instance_valid(_smoke):
		return
	var wind := wind_strength * (1.55 if _weather == 1 else (1.25 if _weather == 2 else 1.0))
	var drift := (global_basis.inverse() * Vector3(1.0, 0.0, 0.24)).normalized()
	for i in range(_smoke_sprites.size()):
		var puff := _smoke_sprites[i]
		var age := fposmod(_fx_time / 4.6 + float(i) / float(_smoke_sprites.size()), 1.0)
		var curl := sin(age * 8.0 + float(i) * 2.4)
		puff.position = Vector3(0, age * 2.25, 0) + drift * (pow(age, 1.65) * 1.25 * wind)
		puff.position += Vector3(curl, 0.0, cos(age * 7.0 + float(i))) * (0.035 + age * 0.13)
		puff.scale = Vector3.ONE * (0.18 + age * 1.45)
		var alpha := sin(age * PI) * 0.20
		puff.modulate = Color(0.66, 0.62, 0.57, alpha)

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.56, lift: float = 0.62) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _toon_shader
	mat.set_shader_parameter("shadow_tint", Color(0.32, 0.30, 0.56, 1.0))
	mat.set_shader_parameter("hatch_strength", 0.08)
	mat.set_shader_parameter("watercolor_wash_strength", watercolor_wash_strength)
	mat.set_shader_parameter("watercolor_paper_strength", watercolor_paper_strength)
	mat.set_shader_parameter("pigment_edge_strength", pigment_edge_strength)
	if _wc_paper_tex != null and _wc_wash_tex != null:
		mat.set_shader_parameter("paper_tex", _wc_paper_tex)
		mat.set_shader_parameter("wash_tex", _wc_wash_tex)
		mat.set_shader_parameter("use_wc_maps", true)
	if tex != null:
		mat.set_shader_parameter("albedo_tex", tex)
		mat.set_shader_parameter("use_texture", true)
		mat.set_shader_parameter("use_triplanar", true)
		mat.set_shader_parameter("triplanar_scale", tri_scale)
		mat.set_shader_parameter("base_color", col.lerp(Color.WHITE, lift) * 1.08)
	else:
		mat.set_shader_parameter("use_texture", false)
		mat.set_shader_parameter("base_color", col)
	_mats.append(mat)
	return mat

func _add_box(parent: Node3D, p: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = p
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, p: Vector3, rt: float, rb: float, h: float, segs: int, mat: Material) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _build_architecture() -> void:
	var old_vis: Node = get_node_or_null("HouseVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()
	_lantern_pivot = null
	var cabin: Node3D = get_node_or_null("CabanaNivel1") as Node3D
	if cabin != null:
		cabin.visible = house_lv == 1
		if house_lv == 1:
			return
	var mesh_root: Node3D = Node3D.new()
	mesh_root.name = "HouseVisuals"
	add_child(mesh_root)

	var m_stone: ShaderMaterial = _make_mat(Color(0.84, 0.72, 0.62), _tex_stone, 0.48, 0.70)
	var m_wall: ShaderMaterial = _make_mat(Color(0.86, 0.70, 0.50), _tex_wood, 0.54, 0.62)
	var m_beam: ShaderMaterial = _make_mat(Color(0.48, 0.30, 0.19), _tex_wood, 0.58, 0.42)
	var m_deck: ShaderMaterial = _make_mat(Color(0.68, 0.48, 0.30), _tex_wood, 0.56, 0.54)
	var m_roof: ShaderMaterial = _make_mat(Color(0.74, 0.32, 0.28), _tex_shingles, 0.64, 0.68)
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))

	# 1. Fundação de alvenaria & degraus da varanda
	_add_cyl(mesh_root, Vector3(0.0, 0.16, 0.12), 3.18, 3.38, 0.34, 8, m_stone)
	_add_box(mesh_root, Vector3(0.0, 0.10, 2.58), Vector3(1.62, 0.18, 0.58), m_stone)
	_add_box(mesh_root, Vector3(0.0, 0.22, 2.16), Vector3(1.62, 0.20, 0.50), m_stone)

	# 2. Assoalho da varanda com tábuas individuais sutis + degrau de entrada
	_add_box(mesh_root, Vector3(0.0, 0.34, 1.56), Vector3(4.36, 0.10, 1.28), m_deck)
	_add_box(mesh_root, Vector3(0.0, 0.40, 2.16), Vector3(4.40, 0.05, 0.14), m_beam)

	# 3. Corpo principal da cabana & empenas de madeira
	_add_box(mesh_root, Vector3(0.0, 1.50, -0.25), Vector3(4.10, 2.30, 2.75), m_wall)
	var gable_st: SurfaceTool = SurfaceTool.new()
	gable_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gz in [-1.62, 1.12]:
		var z_dir: float = -1.0 if gz < 0.0 else 1.0
		var v_l: Vector3 = Vector3(-2.05, 2.65, gz)
		var v_r: Vector3 = Vector3( 2.05, 2.65, gz)
		var v_t: Vector3 = Vector3( 0.00, 3.90, gz)
		if z_dir > 0.0:
			gable_st.add_vertex(v_l); gable_st.add_vertex(v_t); gable_st.add_vertex(v_r)
		else:
			gable_st.add_vertex(v_l); gable_st.add_vertex(v_r); gable_st.add_vertex(v_t)
	gable_st.generate_normals()
	var gables: MeshInstance3D = MeshInstance3D.new()
	gables.mesh = gable_st.commit()
	gables.material_override = m_wall
	mesh_root.add_child(gables)

	# Pilares estruturais externos & cintas de carpintaria
	for bx in [-2.02, 2.02]:
		for bz in [-1.58, 1.08]:
			_add_box(mesh_root, Vector3(bx, 1.50, bz), Vector3(0.20, 2.34, 0.20), m_beam)
	_add_box(mesh_root, Vector3(0.0, 2.64, -0.25), Vector3(4.24, 0.14, 2.88), m_beam)
	# Travessa western escalonada + janela em losango no oitão
	_add_box(mesh_root, Vector3(0.0, 2.98, 1.15), Vector3(2.80, 0.14, 0.12), m_beam)
	_add_box(mesh_root, Vector3(0.0, 3.34, 1.15), Vector3(0.14, 0.68, 0.10), m_beam)
	_add_box(mesh_root, Vector3(0.0, 3.30, 1.17), Vector3(0.42, 0.42, 0.08), m_beam, Vector3(0.0, 0.0, 45.0))
	_add_box(mesh_root, Vector3(0.0, 3.30, 1.19), Vector3(0.28, 0.28, 0.06), m_brass, Vector3(0.0, 0.0, 45.0))

	# 4. Telhado duas águas com irregularidade artesanal e caibros aparentes
	_add_box(mesh_root, Vector3(-1.28, 3.26, -0.25), Vector3(2.90, 0.15, 3.40), m_roof, Vector3(0.0, 0.0, 30.0))
	_add_box(mesh_root, Vector3( 1.28, 3.26, -0.25), Vector3(2.90, 0.15, 3.40), m_roof, Vector3(0.0, 0.0, -30.0))
	# Cumeeira com leve variação rústica + caibros nas extremidades
	_add_box(mesh_root, Vector3(0.0, 3.94, -0.25), Vector3(0.26, 0.16, 3.46), m_beam, Vector3(0.4, 0.0, 0.0))
	for rz in [-1.85, -0.85, 0.15, 1.35]:
		_add_box(mesh_root, Vector3(-1.82, 2.82, rz), Vector3(0.75, 0.10, 0.10), m_beam, Vector3(0.0, 0.0, 30.0))
		_add_box(mesh_root, Vector3( 1.82, 2.82, rz), Vector3(0.75, 0.10, 0.10), m_beam, Vector3(0.0, 0.0, -30.0))

	# Cobertura inclinada da varanda com vigas aparentes
	_add_box(mesh_root, Vector3(0.0, 2.30, 1.65), Vector3(4.50, 0.12, 1.40), m_roof, Vector3(14.0, 0.0, 0.0))
	_add_box(mesh_root, Vector3(0.0, 2.08, 2.12), Vector3(4.36, 0.12, 0.12), m_beam)

	# 4 pilares da varanda + mãos-francesas de carpintaria + guarda-corpo
	for px in [-2.00, -0.82, 0.82, 2.00]:
		_add_cyl(mesh_root, Vector3(px, 1.24, 2.10), 0.08, 0.10, 1.76, 10, m_beam)
		_add_box(mesh_root, Vector3(px, 0.42, 2.10), Vector3(0.22, 0.12, 0.22), m_stone)
		_add_box(mesh_root, Vector3(px, 1.92, 1.90), Vector3(0.08, 0.08, 0.36), m_beam, Vector3(-42.0, 0.0, 0.0))

	_add_box(mesh_root, Vector3(-1.42, 0.94, 2.10), Vector3(1.18, 0.08, 0.09), m_deck)
	_add_box(mesh_root, Vector3( 1.42, 0.94, 2.10), Vector3(1.18, 0.08, 0.09), m_deck)
	for rx in [-1.72, -1.42, -1.12, 1.12, 1.42, 1.72]:
		_add_box(mesh_root, Vector3(rx, 0.66, 2.10), Vector3(0.06, 0.50, 0.06), m_beam)

	# 5. Chaminé de pedra com cinta metálica
	_add_box(mesh_root, Vector3(1.58, 2.30, -0.92), Vector3(0.66, 3.65, 0.66), m_stone)
	_add_box(mesh_root, Vector3(1.58, 4.18, -0.92), Vector3(0.78, 0.16, 0.78), m_beam)
	_add_box(mesh_root, Vector3(1.58, 3.92, -0.92), Vector3(0.70, 0.08, 0.70), m_brass)

	# 6. Porta de entrada + dobradiças e maçaneta de latão + janelas com moldura em cruz
	_add_box(mesh_root, Vector3(0.0, 1.18, 1.15), Vector3(1.08, 1.68, 0.10), m_beam)
	_add_box(mesh_root, Vector3(0.0, 1.16, 1.17), Vector3(0.88, 1.54, 0.10), m_deck)
	_add_box(mesh_root, Vector3(0.30, 1.12, 1.24), Vector3(0.10, 0.10, 0.08), m_brass)
	_add_box(mesh_root, Vector3(-0.34, 1.56, 1.23), Vector3(0.18, 0.05, 0.03), m_brass)
	_add_box(mesh_root, Vector3(-0.34, 0.80, 1.23), Vector3(0.18, 0.05, 0.03), m_brass)

	var win_mat: StandardMaterial3D = StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.88, 0.56)
	win_mat.emission_enabled = true
	win_mat.emission = Color(0.98, 0.76, 0.36)
	win_mat.emission_energy_multiplier = 1.10
	var wins: Array = [
		{"p": Vector3(-1.32, 1.48, 1.16), "s": Vector3(0.76, 0.78, 0.08), "f": Vector3(0.92, 0.94, 0.07), "side": false},
		{"p": Vector3( 1.32, 1.48, 1.16), "s": Vector3(0.76, 0.78, 0.08), "f": Vector3(0.92, 0.94, 0.07), "side": false},
		{"p": Vector3(-2.08, 1.52, -0.25), "s": Vector3(0.08, 0.78, 0.82), "f": Vector3(0.07, 0.94, 0.98), "side": true},
	]
	for w_raw in wins:
		var wp: Dictionary = w_raw
		var p: Vector3 = wp["p"]
		var s: Vector3 = wp["s"]
		var f: Vector3 = wp["f"]
		var is_side: bool = bool(wp["side"])
		_add_box(mesh_root, p, f, m_beam)
		var wbm: BoxMesh = BoxMesh.new()
		wbm.size = s
		var wmi: MeshInstance3D = MeshInstance3D.new()
		wmi.mesh = wbm
		wmi.position = p
		wmi.material_override = win_mat
		mesh_root.add_child(wmi)
		if is_side:
			_add_box(mesh_root, p + Vector3(-0.045, 0.0, 0.0), Vector3(0.03, 0.80, 0.05), m_beam)
			_add_box(mesh_root, p + Vector3(-0.045, 0.0, 0.0), Vector3(0.03, 0.05, 0.84), m_beam)
		else:
			_add_box(mesh_root, p + Vector3(0.0, 0.0, 0.045), Vector3(0.05, 0.80, 0.03), m_beam)
			_add_box(mesh_root, p + Vector3(0.0, 0.0, 0.045), Vector3(0.78, 0.05, 0.03), m_beam)

	# 7. Mobília rústica da varanda (banco e baú de equipamentos)
	_add_box(mesh_root, Vector3(-1.42, 0.56, 1.58), Vector3(0.95, 0.24, 0.36), m_deck)
	_add_box(mesh_root, Vector3( 1.45, 0.58, 1.55), Vector3(0.58, 0.38, 0.42), m_beam, Vector3(0.0, -12.0, 0.0))

	# Nível 2: Oficina de Pesca na Varanda (toldo frontal, varas, barril de iscas & emblema dourado)
	if house_lv >= 2:
		var m_awning_r: ShaderMaterial = _make_mat(Color(0.80, 0.30, 0.22))
		var m_awning_w: ShaderMaterial = _make_mat(Color(0.92, 0.84, 0.68))
		for s_i in range(5):
			var ax: float = -1.6 + float(s_i) * 0.80
			_add_box(mesh_root, Vector3(ax, 2.02, 2.38), Vector3(0.78, 0.05, 0.56), m_awning_r if s_i % 2 == 0 else m_awning_w, Vector3(18.0, 0.0, 0.0))
		# Barril de equipamentos & caixote + 2 varas apoiadas na varanda
		_add_cyl(mesh_root, Vector3(-1.85, 0.66, 1.48), 0.22, 0.24, 0.52, 10, m_beam)
		_add_cyl(mesh_root, Vector3(-1.85, 0.66, 1.48), 0.25, 0.25, 0.06, 10, m_brass)
		_add_cyl(mesh_root, Vector3( 1.92, 1.18, 1.32), 0.025, 0.035, 1.68, 6, m_deck)
		_add_cyl(mesh_root, Vector3( 1.78, 1.16, 1.28), 0.022, 0.032, 1.62, 6, m_wall)
		# Emblema de peixe em latão no alto do oitão
		_add_box(mesh_root, Vector3(0.0, 3.66, 1.18), Vector3(0.56, 0.18, 0.08), m_brass)

	# Nível 3: Torre de Observação Filgaia & Farol de Éter
	if house_lv >= 3:
		_add_box(mesh_root, Vector3(-0.72, 4.18, -0.35), Vector3(1.52, 1.05, 1.42), m_wall)
		_add_box(mesh_root, Vector3(-0.72, 4.78, -0.35), Vector3(1.88, 0.16, 1.78), m_roof, Vector3(8.0, 0.0, 0.0))
		_add_box(mesh_root, Vector3(-0.72, 4.18, 0.37), Vector3(0.58, 0.54, 0.08), m_beam)
		var cup_w: MeshInstance3D = _add_box(mesh_root, Vector3(-0.72, 4.18, 0.38), Vector3(0.44, 0.40, 0.08), win_mat)
		cup_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var aether_mat: StandardMaterial3D = StandardMaterial3D.new()
		aether_mat.albedo_color = Color(0.24, 0.96, 0.92)
		aether_mat.emission_enabled = true
		aether_mat.emission = Color(0.20, 0.94, 0.90)
		aether_mat.emission_energy_multiplier = 2.0
		_add_box(mesh_root, Vector3(-0.72, 5.12, -0.35), Vector3(0.22, 0.36, 0.22), aether_mat, Vector3(0.0, 45.0, 0.0))
		# Segunda lanterna simétrica à direita da varanda
		_add_cyl(mesh_root, Vector3(0.82, 1.90, 2.18), 0.08, 0.10, 0.20, 8, win_mat)
		_add_box(mesh_root, Vector3(0.82, 2.02, 2.18), Vector3(0.18, 0.04, 0.18), m_brass)
