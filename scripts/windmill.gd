@tool
extends Node3D
class_name WesternWindmill

@export_group("Aquarela (Wild Arms 3)")
@export_range(0.0, 0.6, 0.01) var watercolor_wash_strength: float = 0.22
@export_range(0.0, 0.25, 0.005) var watercolor_paper_strength: float = 0.045
@export_range(0.0, 0.6, 0.01) var pigment_edge_strength: float = 0.18
@export_range(0.0, 0.5, 0.01) var hatch_strength: float = 0.08

const WatercolorTexRes := preload("res://scripts/watercolor_tex.gd")

var _toon_shader: Shader
var _wc_paper_tex: Texture2D
var _wc_wash_tex: Texture2D
var _tex_wood: Texture2D
var _tex_stone: Texture2D
var _tex_shingles: Texture2D

var _mats: Array[ShaderMaterial] = []
var _rotor: Node3D
var _lantern_light: OmniLight3D
var _glow_mats: Array[StandardMaterial3D] = []

func configure_shared_resources(
	toon_shader: Shader,
	paper_tex: Texture2D,
	wash_tex: Texture2D,
	tex_wood: Texture2D,
	tex_stone: Texture2D,
	tex_shingles: Texture2D
) -> void:
	_toon_shader = toon_shader
	_wc_paper_tex = paper_tex
	_wc_wash_tex = wash_tex
	_tex_wood = tex_wood
	_tex_stone = tex_stone
	_tex_shingles = tex_shingles

func _ready() -> void:
	if _toon_shader == null:
		_toon_shader = load("res://shaders/wa_toon.gdshader") as Shader
	if _tex_wood == null:
		_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	if _tex_stone == null:
		_tex_stone = load("res://assets/textures/wa_stone_masonry.png") as Texture2D
	if _tex_shingles == null:
		_tex_shingles = load("res://assets/textures/wa_roof_shingles.png") as Texture2D
	if _wc_paper_tex == null or _wc_wash_tex == null:
		_wc_paper_tex = WatercolorTexRes.create_paper_texture(256)
		_wc_wash_tex = WatercolorTexRes.create_wash_texture(256)

	_lantern_light = get_node_or_null("LanternLight") as OmniLight3D
	_build_windmill()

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

func set_phase_lighting(phase_idx: int) -> void:
	var k: float = 1.55 if phase_idx == 2 else (0.80 if phase_idx == 1 else 0.30)
	if _lantern_light != null:
		_lantern_light.light_energy = k

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var t: float = Time.get_ticks_msec() * 0.001
	if _rotor != null:
		_rotor.rotation.z -= delta * (0.85 + sin(t * 0.4) * 0.16)
	for gm in _glow_mats:
		gm.emission_energy_multiplier = 1.35 + sin(t * 2.8) * 0.25

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.52, lift: float = 0.60) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _toon_shader
	m.set_shader_parameter("shadow_tint", Color(0.32, 0.30, 0.56, 1.0))
	m.set_shader_parameter("hatch_strength", hatch_strength)
	m.set_shader_parameter("watercolor_wash_strength", watercolor_wash_strength)
	m.set_shader_parameter("watercolor_paper_strength", watercolor_paper_strength)
	m.set_shader_parameter("pigment_edge_strength", pigment_edge_strength)
	if _wc_paper_tex != null and _wc_wash_tex != null:
		m.set_shader_parameter("paper_tex", _wc_paper_tex)
		m.set_shader_parameter("wash_tex", _wc_wash_tex)
		m.set_shader_parameter("use_wc_maps", true)
	if tex != null:
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("use_texture", true)
		m.set_shader_parameter("use_triplanar", true)
		m.set_shader_parameter("triplanar_scale", tri_scale)
		m.set_shader_parameter("base_color", col.lerp(Color.WHITE, lift) * 1.06)
	else:
		m.set_shader_parameter("use_texture", false)
		m.set_shader_parameter("base_color", col)
	_mats.append(m)
	return m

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

func _add_cyl(parent: Node3D, p: Vector3, rt: float, rb: float, h: float, segs: int, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = p
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _build_windmill() -> void:
	var old_vis: Node = get_node_or_null("WindmillVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()
	_glow_mats.clear()
	var vis: Node3D = Node3D.new()
	vis.name = "WindmillVisuals"
	add_child(vis)

	var m_stone: ShaderMaterial = _make_mat(Color(0.84, 0.72, 0.60), _tex_stone, 0.48, 0.72)
	var m_wood: ShaderMaterial = _make_mat(Color(0.68, 0.46, 0.26), _tex_wood, 0.56, 0.55)
	var m_beam: ShaderMaterial = _make_mat(Color(0.46, 0.28, 0.18), _tex_wood, 0.58, 0.40)
	var m_roof: ShaderMaterial = _make_mat(Color(0.74, 0.32, 0.28), _tex_shingles, 0.60, 0.68)
	var m_metal: ShaderMaterial = _make_mat(Color(0.46, 0.48, 0.54))
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))
	var m_sail: ShaderMaterial = _make_mat(Color(0.95, 0.91, 0.80))

	# Base de alvenaria escalonada encaixada no terreno
	_add_cyl(vis, Vector3(0.0, 0.22, 0.0), 1.48, 1.76, 0.76, 8, m_stone)
	_add_box(vis, Vector3(0.0, 0.66, 0.0), Vector3(1.96, 0.38, 1.96), m_stone)

	# Torre estrutural afunilada com diagonais visíveis
	for sx in [-0.72, 0.72]:
		for sz in [-0.72, 0.72]:
			var tilt_x: float = -7.0 if sz < 0.0 else 7.0
			var tilt_z: float = 7.0 if sx < 0.0 else -7.0
			_add_box(vis, Vector3(sx * 0.86, 2.35, sz * 0.86), Vector3(0.18, 3.05, 0.18), m_beam, Vector3(tilt_x, 0.0, tilt_z))
	_add_box(vis, Vector3(0.0, 1.78, 0.0), Vector3(1.52, 0.12, 1.52), m_wood)
	_add_box(vis, Vector3(0.0, 2.78, 0.0), Vector3(1.26, 0.12, 1.26), m_wood)
	for fz in [-0.66, 0.66]:
		_add_box(vis, Vector3(0.0, 2.28, fz), Vector3(1.38, 0.08, 0.07), m_beam, Vector3(0.0, 0.0, 36.0))
		_add_box(vis, Vector3(0.0, 2.28, fz), Vector3(1.38, 0.08, 0.07), m_beam, Vector3(0.0, 0.0, -36.0))

	# Cabine superior e telhado em duas águas + grimpa de latão
	_add_box(vis, Vector3(0.0, 3.72, 0.0), Vector3(1.22, 1.02, 1.22), m_wood)
	_add_box(vis, Vector3(-0.42, 4.38, 0.0), Vector3(0.92, 0.14, 1.48), m_roof, Vector3(0.0, 0.0, 28.0))
	_add_box(vis, Vector3( 0.42, 4.38, 0.0), Vector3(0.92, 0.14, 1.48), m_roof, Vector3(0.0, 0.0, -28.0))
	_add_box(vis, Vector3(0.0, 4.62, 0.0), Vector3(0.16, 0.12, 1.52), m_beam)
	_add_cyl(vis, Vector3(0.0, 4.82, -0.35), 0.04, 0.05, 0.36, 8, m_brass)

	# Eixo principal e lanterna traseira
	_add_box(vis, Vector3(0.0, 3.82, 0.68), Vector3(0.24, 0.24, 0.52), m_metal)
	_add_cyl(vis, Vector3(0.0, 3.82, 0.66), 0.26, 0.26, 0.16, 10, m_brass, Vector3(90.0, 0.0, 0.0))

	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.84, 0.46)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.84, 0.46)
	gm.emission_energy_multiplier = 1.6
	_glow_mats.append(gm)
	var orb_m: SphereMesh = SphereMesh.new()
	orb_m.radius = 0.09
	orb_m.height = 0.18
	var orb_mi: MeshInstance3D = MeshInstance3D.new()
	orb_mi.mesh = orb_m
	orb_mi.position = Vector3(0.0, 3.50, -0.64)
	orb_mi.material_override = gm
	vis.add_child(orb_mi)

	# Rotor de 4 pás amplas e proporcionais
	_rotor = Node3D.new()
	_rotor.position = Vector3(0.0, 3.82, 0.94)
	vis.add_child(_rotor)
	_add_cyl(_rotor, Vector3.ZERO, 0.26, 0.26, 0.26, 10, m_metal, Vector3(90.0, 0.0, 0.0))
	_add_cyl(_rotor, Vector3(0.0, 0.0, 0.14), 0.16, 0.20, 0.10, 10, m_brass, Vector3(90.0, 0.0, 0.0))

	for i in range(4):
		var arm: Node3D = Node3D.new()
		arm.rotation_degrees.z = float(i) * 90.0
		_rotor.add_child(arm)
		_add_box(arm, Vector3(0.0, 1.38, 0.0), Vector3(0.12, 2.72, 0.09), m_beam)
		_add_box(arm, Vector3(0.30, 1.62, 0.02), Vector3(0.52, 1.92, 0.03), m_sail)
		_add_box(arm, Vector3(0.56, 1.62, 0.0), Vector3(0.06, 1.96, 0.06), m_wood)
		for ry in [0.95, 1.40, 1.85, 2.30]:
			_add_box(arm, Vector3(0.30, ry, 0.01), Vector3(0.54, 0.05, 0.05), m_beam)
