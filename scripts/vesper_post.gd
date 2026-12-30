@tool
extends Node3D
class_name VesperPost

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
var _tex_awning: Texture2D

var _mats: Array[ShaderMaterial] = []
var _vesper_head: Node3D
var _compass_needle: Node3D
var _canopy_pivot: Node3D
var _glow_mats: Array[StandardMaterial3D] = []
var _lantern_light: OmniLight3D

func configure_shared_resources(
	toon_shader: Shader,
	paper_tex: Texture2D,
	wash_tex: Texture2D,
	tex_wood: Texture2D,
	tex_stone: Texture2D,
	tex_awning: Texture2D
) -> void:
	_toon_shader = toon_shader
	_wc_paper_tex = paper_tex
	_wc_wash_tex = wash_tex
	_tex_wood = tex_wood
	_tex_stone = tex_stone
	_tex_awning = tex_awning

func _ready() -> void:
	if _toon_shader == null:
		_toon_shader = load("res://shaders/wa_toon.gdshader") as Shader
	if _tex_wood == null:
		_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	if _tex_stone == null:
		_tex_stone = load("res://assets/textures/wa_stone_masonry.png") as Texture2D
	if _tex_awning == null:
		_tex_awning = load("res://assets/textures/wa_canvas_awning.png") as Texture2D
	if _wc_paper_tex == null or _wc_wash_tex == null:
		_wc_paper_tex = WatercolorTexRes.create_paper_texture(256)
		_wc_wash_tex = WatercolorTexRes.create_wash_texture(256)

	_lantern_light = get_node_or_null("LanternLight") as OmniLight3D
	_build_vesper_post()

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

func get_interact_world_pos() -> Vector3:
	var m: Marker3D = get_node_or_null("InteractAnchor") as Marker3D
	return m.global_position if m != null else global_position

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var t: float = Time.get_ticks_msec() * 0.001
	if _compass_needle != null:
		_compass_needle.rotation.y = sin(t * 1.4) * 0.25 + cos(t * 0.5) * 0.15
	if _vesper_head != null:
		_vesper_head.rotation.y = sin(t * 0.85) * 0.22
	if _canopy_pivot != null:
		_canopy_pivot.rotation_degrees.z = -6.0 + sin(t * 1.8) * 1.1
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

func _build_vesper_post() -> void:
	var old_vis: Node = get_node_or_null("VesperPostVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()
	_glow_mats.clear()
	var vis: Node3D = Node3D.new()
	vis.name = "VesperPostVisuals"
	add_child(vis)

	var m_stone: ShaderMaterial = _make_mat(Color(0.84, 0.72, 0.60), _tex_stone, 0.50, 0.68)
	var m_wood: ShaderMaterial = _make_mat(Color(0.66, 0.44, 0.26), _tex_wood, 0.55, 0.54)
	var m_awning: ShaderMaterial = _make_mat(Color.WHITE, _tex_awning, 0.48, 0.92)
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))
	var m_parchment: ShaderMaterial = _make_mat(Color(0.95, 0.89, 0.74))

	# Base de arenito e cobertura em lona listrada
	_add_box(vis, Vector3(0.20, 0.02, 0.0), Vector3(2.35, 0.05, 2.15), m_stone)
	for px in [-0.75, 0.95]:
		for pz in [-0.85, 0.85]:
			_add_box(vis, Vector3(px, 0.96, pz), Vector3(0.11, 1.88, 0.11), m_wood)

	_canopy_pivot = Node3D.new()
	_canopy_pivot.position = Vector3(0.10, 1.92, 0.0)
	_canopy_pivot.rotation_degrees = Vector3(0.0, 0.0, -6.0)
	vis.add_child(_canopy_pivot)
	_add_box(_canopy_pivot, Vector3.ZERO, Vector3(2.05, 0.08, 2.05), m_awning)

	# Mesa inclinada de cartografia + pergaminho + caixa de instrumentos
	_add_box(vis, Vector3(0.25, 0.42, 0.0), Vector3(0.68, 0.82, 0.88), m_wood)
	_add_box(vis, Vector3(0.25, 0.86, 0.0), Vector3(0.84, 0.07, 1.02), m_wood, Vector3(0.0, 0.0, 10.0))
	_add_box(vis, Vector3(0.23, 0.91, 0.0), Vector3(0.62, 0.03, 0.78), m_parchment, Vector3(0.0, 0.0, 10.0))
	_add_box(vis, Vector3(0.80, 0.22, -0.58), Vector3(0.46, 0.34, 0.36), m_wood, Vector3(0.0, 18.0, 0.0))
	_add_box(vis, Vector3(0.80, 0.40, -0.58), Vector3(0.48, 0.04, 0.38), m_brass, Vector3(0.0, 18.0, 0.0))

	# Bússola ornamental giratória
	_add_box(vis, Vector3(-0.35, 0.46, -0.58), Vector3(0.24, 0.88, 0.24), m_wood)
	_add_cyl(vis, Vector3(-0.35, 0.93, -0.58), 0.18, 0.18, 0.06, 8, m_brass)
	_compass_needle = Node3D.new()
	_compass_needle.position = Vector3(-0.35, 0.97, -0.58)
	vis.add_child(_compass_needle)
	_add_box(_compass_needle, Vector3.ZERO, Vector3(0.04, 0.03, 0.26), _make_mat(Color(0.88, 0.26, 0.20)))

	# Suporte de rolos de mapas
	_add_box(vis, Vector3(0.82, 0.62, 0.48), Vector3(0.30, 1.20, 0.56), m_wood)
	for sy in [0.42, 0.75, 1.05]:
		_add_cyl(vis, Vector3(0.82, sy, 0.48), 0.055, 0.055, 0.48, 8, m_parchment, Vector3(90.0, 0.0, 0.0))

	# Lanterna cálida
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.78, 0.34)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.78, 0.34)
	gm.emission_energy_multiplier = 1.6
	_glow_mats.append(gm)
	var orb_m: SphereMesh = SphereMesh.new()
	orb_m.radius = 0.08
	orb_m.height = 0.16
	var orb: MeshInstance3D = MeshInstance3D.new()
	orb.mesh = orb_m
	orb.position = Vector3(-0.68, 1.65, 0.78)
	orb.material_override = gm
	vis.add_child(orb)

	# NPC Vesper Cartógrafo
	var npc: Node3D = Node3D.new()
	npc.name = "VesperNPC"
	npc.position = Vector3(-0.32, 0.05, 0.35)
	npc.rotation_degrees.y = -55.0
	vis.add_child(npc)
	var m_coat: ShaderMaterial = _make_mat(Color(0.24, 0.46, 0.52))
	var m_skin: ShaderMaterial = _make_mat(Color(0.92, 0.76, 0.62))
	var m_hat: ShaderMaterial = _make_mat(Color(0.36, 0.24, 0.16))
	_add_box(npc, Vector3(0.0, 0.34, 0.0), Vector3(0.34, 0.62, 0.22), _make_mat(Color(0.28, 0.22, 0.18)))
	_add_box(npc, Vector3(0.0, 0.90, 0.0), Vector3(0.44, 0.54, 0.26), m_coat)
	_vesper_head = Node3D.new()
	_vesper_head.position = Vector3(0.0, 1.32, 0.0)
	npc.add_child(_vesper_head)
	_add_cyl(_vesper_head, Vector3.ZERO, 0.16, 0.16, 0.28, 10, m_skin)
	_add_cyl(_vesper_head, Vector3(0.0, 0.14, 0.0), 0.32, 0.32, 0.04, 12, m_hat)
	_add_cyl(_vesper_head, Vector3(0.0, 0.22, 0.0), 0.15, 0.19, 0.16, 10, m_hat)
