@tool
extends Node3D
class_name PlayerHouse

@export_group("Aquarela (Wild Arms 3)")
@export_range(0.0, 0.6, 0.01) var watercolor_wash_strength: float = 0.24
@export_range(0.0, 0.25, 0.005) var watercolor_paper_strength: float = 0.045
@export_range(0.0, 0.6, 0.01) var pigment_edge_strength: float = 0.20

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
var house_lv: int = 1

func set_house_level(lv: int) -> void:
	var clamped: int = clampi(lv, 1, 3)
	if clamped == house_lv and (get_node_or_null("HouseVisuals") != null or (clamped == 1 and get_node_or_null("CabanaNivel1") != null)):
		return
	house_lv = clamped
	_build_architecture()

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

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _lantern_pivot != null:
		var t: float = Time.get_ticks_msec() * 0.001
		_lantern_pivot.rotation.z = sin(t * 1.9) * 0.045
		_lantern_pivot.rotation.x = cos(t * 1.4) * 0.03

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

	# 8. Lanterna pendurada com balanço sutil
	_lantern_pivot = Node3D.new()
	_lantern_pivot.position = Vector3(-0.82, 2.04, 2.18)
	mesh_root.add_child(_lantern_pivot)
	_add_cyl(_lantern_pivot, Vector3(0.0, -0.14, 0.0), 0.08, 0.10, 0.20, 8, win_mat)
	_add_box(_lantern_pivot, Vector3(0.0, -0.02, 0.0), Vector3(0.18, 0.04, 0.18), m_brass)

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
