@tool
extends Node3D
class_name BaitShop

@export_group("Aquarela (Wild Arms 3)")
@export_range(0.0, 0.6, 0.01) var watercolor_wash_strength: float = 0.24
@export_range(0.0, 0.25, 0.005) var watercolor_paper_strength: float = 0.045
@export_range(0.0, 0.6, 0.01) var pigment_edge_strength: float = 0.20
@export_range(0.0, 0.5, 0.01) var hatch_strength: float = 0.08

const WatercolorTexRes := preload("res://scripts/watercolor_tex.gd")

var _toon_shader: Shader
var _wc_paper_tex: Texture2D
var _wc_wash_tex: Texture2D
var _tex_wood: Texture2D
var _tex_shingles: Texture2D
var _tex_stone: Texture2D
var _tex_awning: Texture2D

var _mats: Array[ShaderMaterial] = []
var _awning_pivot: Node3D
var _lantern_pivot: Node3D
var _lantern_light: OmniLight3D

func configure_shared_resources(
	toon_shader: Shader,
	paper_tex: Texture2D,
	wash_tex: Texture2D,
	tex_wood: Texture2D,
	tex_shingles: Texture2D,
	tex_stone: Texture2D,
	tex_awning: Texture2D
) -> void:
	_toon_shader = toon_shader
	_wc_paper_tex = paper_tex
	_wc_wash_tex = wash_tex
	_tex_wood = tex_wood
	_tex_shingles = tex_shingles
	_tex_stone = tex_stone
	_tex_awning = tex_awning

func _ready() -> void:
	if _toon_shader == null:
		_toon_shader = load("res://shaders/wa_toon.gdshader") as Shader
	if _tex_wood == null:
		_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	if _tex_shingles == null:
		_tex_shingles = load("res://assets/textures/wa_roof_shingles.png") as Texture2D
	if _tex_stone == null:
		_tex_stone = load("res://assets/textures/wa_stone_masonry.png") as Texture2D
	if _tex_awning == null:
		_tex_awning = load("res://assets/textures/wa_canvas_awning.png") as Texture2D
	if _wc_paper_tex == null or _wc_wash_tex == null:
		_wc_paper_tex = WatercolorTexRes.create_paper_texture(256)
		_wc_wash_tex = WatercolorTexRes.create_wash_texture(256)

	_lantern_light = get_node_or_null("LanternLight") as OmniLight3D
	_build_shop()

func set_watercolor_params(wash_s: float, paper_s: float, edge_s: float, hatch_s: float = 0.08) -> void:
	watercolor_wash_strength = wash_s
	watercolor_paper_strength = paper_s
	pigment_edge_strength = edge_s
	hatch_strength = hatch_s
	for m in _mats:
		m.set_shader_parameter("watercolor_wash_strength", wash_s)
		m.set_shader_parameter("watercolor_paper_strength", paper_s)
		m.set_shader_parameter("pigment_edge_strength", edge_s)
		m.set_shader_parameter("hatch_strength", hatch_s)

func get_lantern_light() -> OmniLight3D:
	return _lantern_light

func get_interact_world_pos() -> Vector3:
	var m: Marker3D = get_node_or_null("InteractAnchor") as Marker3D
	return m.global_position if m != null else global_position

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var t: float = Time.get_ticks_msec() * 0.001
	if _awning_pivot != null:
		_awning_pivot.rotation_degrees.x = 16.0 + sin(t * 2.1) * 1.15
	if _lantern_pivot != null:
		_lantern_pivot.rotation.z = sin(t * 1.7 + 0.8) * 0.045
		_lantern_pivot.rotation.x = cos(t * 1.3 + 0.4) * 0.03

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.50, lift: float = 0.60, custom_shader: Shader = null) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = custom_shader if custom_shader != null else _toon_shader
	mat.set_shader_parameter("shadow_tint", Color(0.32, 0.30, 0.56, 1.0))
	mat.set_shader_parameter("hatch_strength", hatch_strength)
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
		mat.set_shader_parameter("base_color", col.lerp(Color.WHITE, lift) * 1.06)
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

func _build_shop() -> void:
	var old_vis: Node = get_node_or_null("BaitShopVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()
	var vis: Node3D = Node3D.new()
	vis.name = "BaitShopVisuals"
	add_child(vis)

	var m_stone: ShaderMaterial = _make_mat(Color(0.84, 0.72, 0.60), _tex_stone, 0.48, 0.68)
	var m_wood: ShaderMaterial = _make_mat(Color(0.70, 0.50, 0.34), _tex_wood, 0.56, 0.58)
	var m_beam: ShaderMaterial = _make_mat(Color(0.45, 0.28, 0.18), _tex_wood, 0.58, 0.40)
	var m_step1: ShaderMaterial = _make_mat(Color(0.74, 0.54, 0.35), _tex_wood, 0.56, 0.58)
	var m_step2: ShaderMaterial = _make_mat(Color(0.79, 0.59, 0.39), _tex_wood, 0.56, 0.58)
	var m_step3: ShaderMaterial = _make_mat(Color(0.85, 0.65, 0.44), _tex_wood, 0.56, 0.58)
	var m_roof: ShaderMaterial = _make_mat(Color(0.70, 0.32, 0.28), _tex_shingles, 0.64, 0.66)
	var m_brass: ShaderMaterial = _make_mat(Color(0.86, 0.68, 0.30))
	var m_dark: ShaderMaterial = _make_mat(Color(0.24, 0.16, 0.14))
	var m_awning: ShaderMaterial = _make_mat(Color(1.0, 0.98, 0.96), _tex_awning, 0.50, 0.92, preload("res://shaders/wa_cloth.gdshader"))

	# Fundação de alvenaria e arenito integrada ao solo
	_add_cyl(vis, Vector3(0.0, 0.14, 0.0), 2.38, 2.58, 0.28, 8, m_stone)

	# Corpo principal & vigas de canto
	_add_box(vis, Vector3(0.0, 1.28, -0.35), Vector3(3.35, 2.02, 1.95), m_wood)
	_add_box(vis, Vector3(-1.62, 1.32, 0.62), Vector3(0.18, 2.08, 0.18), m_beam)
	_add_box(vis, Vector3( 1.62, 1.32, 0.62), Vector3(0.18, 2.08, 0.18), m_beam)

	# Platibanda western escalonada em 3 degraus
	_add_box(vis, Vector3(0.0, 2.52, 0.54), Vector3(3.58, 0.52, 0.22), m_step1)
	_add_box(vis, Vector3(0.0, 2.94, 0.54), Vector3(2.42, 0.36, 0.22), m_step2)
	_add_box(vis, Vector3(0.0, 3.24, 0.54), Vector3(1.26, 0.24, 0.22), m_step3)
	_add_box(vis, Vector3(0.0, 3.38, 0.54), Vector3(1.36, 0.08, 0.26), m_beam)

	# Letreiro frontal legível com moldura de latão + emblema
	_add_box(vis, Vector3(0.0, 2.66, 0.68), Vector3(2.22, 0.48, 0.07), m_brass)
	_add_box(vis, Vector3(0.0, 2.66, 0.70), Vector3(2.08, 0.38, 0.06), m_dark)
	var sign_lbl: Label3D = Label3D.new()
	sign_lbl.text = "ISCAS • FILGAIA"
	sign_lbl.position = Vector3(0.0, 2.66, 0.755)
	sign_lbl.pixel_size = 0.0065
	sign_lbl.font_size = 42
	sign_lbl.outline_size = 6
	sign_lbl.modulate = Color(0.98, 0.90, 0.68)
	sign_lbl.outline_modulate = Color(0.16, 0.10, 0.08)
	vis.add_child(sign_lbl)
	_add_box(vis, Vector3(0.0, 3.16, 0.68), Vector3(0.36, 0.16, 0.06), m_brass)

	# Telhado inclinado encaixado atrás da platibanda frontal
	_add_box(vis, Vector3(0.0, 2.38, -0.58), Vector3(3.82, 0.15, 1.98), m_roof, Vector3(-10.0, 0.0, 0.0))

	# Toldo de lona listrada apoiado em braços de madeira com leve brisa
	_awning_pivot = Node3D.new()
	_awning_pivot.position = Vector3(0.0, 2.18, 0.58)
	_awning_pivot.rotation_degrees = Vector3(16.0, 0.0, 0.0)
	vis.add_child(_awning_pivot)
	var awning_mesh_instance: MeshInstance3D = _add_box(_awning_pivot, Vector3(0.0, 0.0, 0.56), Vector3(3.55, 0.07, 1.15), m_awning)
	var cloth_mesh: BoxMesh = awning_mesh_instance.mesh as BoxMesh
	cloth_mesh.subdivide_width = 24
	cloth_mesh.subdivide_depth = 8
	for ax in [-1.62, 1.62]:
		_add_box(vis, Vector3(ax, 1.84, 1.12), Vector3(0.09, 0.09, 1.12), m_beam, Vector3(16.0, 0.0, 0.0))

	# Balcão de madeira + pequeno barril lateral
	_add_box(vis, Vector3(0.58, 0.66, 0.76), Vector3(1.90, 0.76, 0.44), m_wood)
	_add_box(vis, Vector3(0.58, 1.07, 0.78), Vector3(2.05, 0.08, 0.54), m_step1)
	_add_cyl(vis, Vector3(1.88, 0.52, 0.62), 0.28, 0.30, 0.54, 10, m_beam)
	_add_cyl(vis, Vector3(1.88, 0.52, 0.62), 0.30, 0.30, 0.07, 10, m_brass)

	# Janela com moldura em cruz e luz interna quente
	var win_mat: StandardMaterial3D = StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.86, 0.52)
	win_mat.emission_enabled = true
	win_mat.emission = Color(0.96, 0.74, 0.32)
	win_mat.emission_energy_multiplier = 1.10
	_add_box(vis, Vector3(-0.92, 1.38, 0.62), Vector3(0.96, 0.98, 0.07), m_beam)
	_add_box(vis, Vector3(-0.92, 1.38, 0.63), Vector3(0.82, 0.84, 0.08), win_mat)
	_add_box(vis, Vector3(-0.92, 1.38, 0.675), Vector3(0.05, 0.84, 0.03), m_beam)
	_add_box(vis, Vector3(-0.92, 1.38, 0.675), Vector3(0.82, 0.05, 0.03), m_beam)

	# Lanterna pendurada com balanço sutil
	_lantern_pivot = Node3D.new()
	_lantern_pivot.position = Vector3(0.0, 2.02, 1.48)
	vis.add_child(_lantern_pivot)
	_add_cyl(_lantern_pivot, Vector3(0.0, -0.10, 0.0), 0.08, 0.10, 0.18, 8, win_mat)
