@tool
extends Node3D
class_name BestiaryStand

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
var _plaque_mats: Array[ShaderMaterial] = []
var _glow_mats: Array[StandardMaterial3D] = []
var _lantern_light: OmniLight3D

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
	_build_bestiary()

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

func update_discovered_count(caught_species_count: int) -> void:
	for i in range(_plaque_mats.size()):
		var unlocked: bool = i < caught_species_count
		var pm: ShaderMaterial = _plaque_mats[i]
		pm.set_shader_parameter("base_color", Color(0.92, 0.76, 0.36) if unlocked else Color(0.28, 0.27, 0.32))
		pm.set_shader_parameter("emissive_color", Color(0.96, 0.78, 0.28) if unlocked else Color.BLACK)
		pm.set_shader_parameter("emissive_strength", 0.38 if unlocked else 0.0)

func get_interact_world_pos() -> Vector3:
	var m: Marker3D = get_node_or_null("InteractAnchor") as Marker3D
	return m.global_position if m != null else global_position

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var t: float = Time.get_ticks_msec() * 0.001
	for gm in _glow_mats:
		gm.emission_energy_multiplier = 1.35 + sin(t * 2.8) * 0.25

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.54, lift: float = 0.58) -> ShaderMaterial:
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

func _build_bestiary() -> void:
	var old_vis: Node = get_node_or_null("BestiaryVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()
	_plaque_mats.clear()
	_glow_mats.clear()
	var vis: Node3D = Node3D.new()
	vis.name = "BestiaryVisuals"
	add_child(vis)

	var m_stone: ShaderMaterial = _make_mat(Color(0.80, 0.68, 0.56), _tex_stone, 0.50, 0.68)
	var m_wood: ShaderMaterial = _make_mat(Color(0.64, 0.42, 0.24), _tex_wood, 0.58, 0.54)
	var m_beam: ShaderMaterial = _make_mat(Color(0.42, 0.26, 0.16), _tex_wood, 0.58, 0.40)
	var m_roof: ShaderMaterial = _make_mat(Color(0.76, 0.34, 0.26), _tex_shingles, 0.60, 0.66)
	var m_brass: ShaderMaterial = _make_mat(Color(0.86, 0.68, 0.30))

	# Pedestal, postes e painel expositor com cobertura
	_add_box(vis, Vector3(0.0, 0.04, 0.0), Vector3(2.25, 0.08, 0.96), m_stone)
	_add_box(vis, Vector3(-0.92, 1.05, 0.0), Vector3(0.16, 2.02, 0.16), m_beam)
	_add_box(vis, Vector3( 0.92, 1.05, 0.0), Vector3(0.16, 2.02, 0.16), m_beam)
	_add_box(vis, Vector3(0.0, 1.18, 0.0), Vector3(1.72, 1.18, 0.12), m_wood)
	_add_box(vis, Vector3(0.0, 2.22, -0.05), Vector3(2.34, 0.16, 0.74), m_roof, Vector3(8.0, 0.0, 0.0))

	# Cabeçalho de latão + letreiro legível
	_add_box(vis, Vector3(0.0, 1.76, 0.08), Vector3(1.38, 0.24, 0.06), m_brass)
	var title_lbl: Label3D = Label3D.new()
	title_lbl.text = "BESTIÁRIO"
	title_lbl.position = Vector3(0.0, 1.76, 0.13)
	title_lbl.pixel_size = 0.0052
	title_lbl.font_size = 34
	title_lbl.outline_size = 5
	title_lbl.modulate = Color(0.20, 0.12, 0.08)
	title_lbl.outline_modulate = Color(0.96, 0.86, 0.56)
	vis.add_child(title_lbl)

	# 4 placas emolduradas com silhueta estilizada de peixe
	_plaque_mats.clear()
	for i in range(4):
		var px: float = -0.57 + float(i) * 0.38
		_add_box(vis, Vector3(px, 1.16, 0.07), Vector3(0.32, 0.48, 0.04), m_brass)
		var pm: ShaderMaterial = _make_mat(Color(0.28, 0.27, 0.32))
		_add_box(vis, Vector3(px, 1.16, 0.095), Vector3(0.25, 0.40, 0.04), pm)
		# Pequena silhueta estilizada em baixo-relevo no centro da placa
		_add_box(vis, Vector3(px - 0.02, 1.18, 0.12), Vector3(0.12, 0.07, 0.02), m_beam)
		_add_box(vis, Vector3(px + 0.06, 1.18, 0.12), Vector3(0.05, 0.10, 0.02), m_beam, Vector3(0.0, 0.0, 35.0))
		_plaque_mats.append(pm)

	# Orbe luminoso de exibição
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.80, 0.38)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.80, 0.38)
	gm.emission_energy_multiplier = 1.6
	_glow_mats.append(gm)
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	var orb: MeshInstance3D = MeshInstance3D.new()
	orb.mesh = sm
	orb.position = Vector3(0.0, 1.98, 0.32)
	orb.material_override = gm
	vis.add_child(orb)
