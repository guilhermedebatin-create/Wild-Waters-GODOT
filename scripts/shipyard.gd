@tool
extends Node3D
class_name CanyonShipyard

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

var _mats: Array[ShaderMaterial] = []
var _lantern_light: OmniLight3D
var _gear_spin: Node3D
var _glow_mats: Array[StandardMaterial3D] = []
var assembly_stage: int = 0

func configure_shared_resources(
	toon_shader: Shader,
	paper_tex: Texture2D,
	wash_tex: Texture2D,
	tex_wood: Texture2D,
	tex_stone: Texture2D
) -> void:
	_toon_shader = toon_shader
	_wc_paper_tex = paper_tex
	_wc_wash_tex = wash_tex
	_tex_wood = tex_wood
	_tex_stone = tex_stone

func set_assembly_stage(stage: int) -> void:
	var clamped: int = clampi(stage, 0, 10)
	if clamped == assembly_stage and get_node_or_null("ShipyardVisuals") != null:
		return
	assembly_stage = clamped
	_build_shipyard()

func _ready() -> void:
	if _toon_shader == null:
		_toon_shader = load("res://shaders/wa_toon.gdshader") as Shader
	if _tex_wood == null:
		_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	if _tex_stone == null:
		_tex_stone = load("res://assets/textures/wa_stone_masonry.png") as Texture2D
	if _wc_paper_tex == null or _wc_wash_tex == null:
		_wc_paper_tex = WatercolorTexRes.create_paper_texture(256)
		_wc_wash_tex = WatercolorTexRes.create_wash_texture(256)

	_lantern_light = get_node_or_null("LanternLight") as OmniLight3D
	_build_shipyard()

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

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var t: float = Time.get_ticks_msec() * 0.001
	if _gear_spin != null:
		var spin_spd: float = 1.4 if assembly_stage >= 6 else 0.55
		_gear_spin.rotation.z += delta * spin_spd
	for gm in _glow_mats:
		gm.emission_energy_multiplier = 1.35 + sin(t * 2.8) * 0.25

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.54, lift: float = 0.56) -> ShaderMaterial:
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

func _build_shipyard() -> void:
	var old_vis: Node = get_node_or_null("ShipyardVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()
	_glow_mats.clear()
	var vis: Node3D = Node3D.new()
	vis.name = "ShipyardVisuals"
	add_child(vis)

	var m_stone: ShaderMaterial = _make_mat(Color(0.82, 0.70, 0.58), _tex_stone, 0.50, 0.68)
	var m_wood: ShaderMaterial = _make_mat(Color(0.64, 0.42, 0.24), _tex_wood, 0.56, 0.52)
	var m_keel: ShaderMaterial = _make_mat(Color(0.76, 0.52, 0.30), _tex_wood, 0.58, 0.58)
	var m_beam: ShaderMaterial = _make_mat(Color(0.44, 0.27, 0.17), _tex_wood, 0.58, 0.40)
	var m_metal: ShaderMaterial = _make_mat(Color(0.48, 0.52, 0.58))
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))
	var m_copper: ShaderMaterial = _make_mat(Color(0.66, 0.38, 0.24))
	var m_bp: ShaderMaterial = _make_mat(Color(0.18, 0.44, 0.72))

	# Base e berço de construção naval com costelas
	_add_box(vis, Vector3(0.0, 0.04, 0.0), Vector3(2.65, 0.08, 1.95), m_stone)
	_add_box(vis, Vector3(0.0, 0.10, 0.0), Vector3(2.45, 0.10, 1.65), m_wood)
	for cx in [-0.65, 0.0, 0.65]:
		_add_box(vis, Vector3(cx, 0.28, 0.0), Vector3(0.18, 0.34, 1.25), m_beam)
	# Etapa 1+: Quilha e cavernas em montagem
	_add_box(vis, Vector3(0.0, 0.46, 0.0), Vector3(1.90, 0.18, 0.22), m_keel)
	for rx in [-0.52, 0.0, 0.52]:
		_add_box(vis, Vector3(rx, 0.56, -0.34), Vector3(0.08, 0.36, 0.08), m_keel, Vector3(22.0, 0.0, 0.0))
		_add_box(vis, Vector3(rx, 0.56,  0.34), Vector3(0.08, 0.36, 0.08), m_keel, Vector3(-22.0, 0.0, 0.0))

	# Etapas 2..10: Montagem progressiva do Barco Escalador de Cachoeira no berço
	if assembly_stage >= 1:
		_add_box(vis, Vector3(0.0, 0.49, 0.0), Vector3(2.05, 0.20, 0.30), m_wood)
	if assembly_stage >= 2:
		_add_box(vis, Vector3(0.0, 0.58, -0.44), Vector3(1.85, 0.34, 0.14), m_wood, Vector3(-14.0, 0.0, 0.0))
		_add_box(vis, Vector3(0.0, 0.58,  0.44), Vector3(1.85, 0.34, 0.14), m_wood, Vector3(14.0, 0.0, 0.0))
		_add_box(vis, Vector3(0.0, 0.52, 0.0), Vector3(1.68, 0.08, 0.84), m_keel)
	if assembly_stage >= 3:
		_add_box(vis, Vector3(1.10, 0.62, 0.0), Vector3(0.46, 0.28, 0.52), m_brass, Vector3(0.0, 0.0, 12.0))
	if assembly_stage >= 4:
		_add_box(vis, Vector3(-0.62, 0.68, 0.0), Vector3(0.32, 0.12, 0.72), m_beam)
		_add_cyl(vis, Vector3(0.28, 0.82, 0.0), 0.18, 0.18, 0.05, 10, m_brass, Vector3(0.0, 0.0, 72.0))
	if assembly_stage >= 5:
		_add_cyl(vis, Vector3(-0.42, 0.72, -0.66), 0.20, 0.22, 0.76, 10, m_metal, Vector3(0.0, 0.0, 90.0))
		_add_box(vis, Vector3(-0.34, 0.66, -0.48), Vector3(0.34, 0.12, 0.24), m_copper)
	if assembly_stage >= 6:
		_add_cyl(vis, Vector3(-0.42, 0.72, 0.66), 0.20, 0.22, 0.76, 10, m_metal, Vector3(0.0, 0.0, 90.0))
		_add_box(vis, Vector3(-0.34, 0.66, 0.48), Vector3(0.34, 0.12, 0.24), m_copper)
	if assembly_stage >= 7:
		_add_box(vis, Vector3(0.02, 0.72, -0.66), Vector3(0.05, 0.34, 0.06), m_brass)
		_add_box(vis, Vector3(0.02, 0.72, -0.66), Vector3(0.05, 0.06, 0.34), m_brass)
		_add_box(vis, Vector3(0.02, 0.72,  0.66), Vector3(0.05, 0.34, 0.06), m_brass)
		_add_box(vis, Vector3(0.02, 0.72,  0.66), Vector3(0.05, 0.06, 0.34), m_brass)
	if assembly_stage >= 8:
		_add_cyl(vis, Vector3(-0.48, 0.78, 0.0), 0.22, 0.24, 0.48, 10, m_copper)
		_add_box(vis, Vector3(-0.48, 0.80, 0.0), Vector3(0.10, 0.08, 1.32), m_brass)
	if assembly_stage >= 9:
		_add_box(vis, Vector3(0.54, 0.56, -0.58), Vector3(0.36, 0.05, 0.28), m_brass, Vector3(0.0, 18.0, 0.0))
		_add_box(vis, Vector3(0.54, 0.56,  0.58), Vector3(0.36, 0.05, 0.28), m_brass, Vector3(0.0, -18.0, 0.0))

	var aether_glow: StandardMaterial3D = StandardMaterial3D.new()
	aether_glow.albedo_color = Color(0.24, 0.96, 0.92)
	aether_glow.emission_enabled = true
	aether_glow.emission = Color(0.22, 0.95, 0.90)
	aether_glow.emission_energy_multiplier = 1.9
	if assembly_stage >= 10:
		_glow_mats.append(aether_glow)
		_add_box(vis, Vector3(-0.48, 1.12, 0.0), Vector3(0.18, 0.24, 0.18), aether_glow, Vector3(14.0, 45.0, 14.0))
		_add_cyl(vis, Vector3(-0.82, 0.72, -0.66), 0.14, 0.14, 0.06, 8, aether_glow, Vector3(0.0, 0.0, 90.0))
		_add_cyl(vis, Vector3(-0.82, 0.72,  0.66), 0.14, 0.14, 0.06, 8, aether_glow, Vector3(0.0, 0.0, 90.0))

	# Pórtico de madeira com roldana e engrenagem giratória (estilo Wild Arms 2)
	_add_box(vis, Vector3(-1.08, 1.12, -0.72), Vector3(0.14, 2.08, 0.14), m_beam)
	_add_box(vis, Vector3( 1.08, 1.12, -0.72), Vector3(0.14, 2.08, 0.14), m_beam)
	_add_box(vis, Vector3(0.0, 2.12, -0.72), Vector3(2.38, 0.14, 0.16), m_beam)
	_gear_spin = Node3D.new()
	_gear_spin.position = Vector3(0.0, 1.88, -0.60)
	vis.add_child(_gear_spin)
	_add_cyl(_gear_spin, Vector3.ZERO, 0.22, 0.22, 0.06, 8, m_brass, Vector3(90.0, 0.0, 0.0))
	_add_box(_gear_spin, Vector3.ZERO, Vector3(0.50, 0.08, 0.05), m_metal)
	_add_box(_gear_spin, Vector3.ZERO, Vector3(0.08, 0.50, 0.05), m_metal)

	# Peça de turbina de cobre apoiada na bancada + placa "ESTALEIRO"
	_add_cyl(vis, Vector3(0.86, 0.34, 0.62), 0.18, 0.22, 0.42, 10, m_copper, Vector3(0.0, 0.0, 90.0))
	_add_box(vis, Vector3(0.0, 0.52, 1.02), Vector3(1.05, 0.76, 0.54), m_wood)
	_add_box(vis, Vector3(0.0, 0.92, 1.02), Vector3(0.84, 0.04, 0.42), m_bp)

	# Poste guindaste com lampião
	_add_box(vis, Vector3(-1.05, 1.02, 0.72), Vector3(0.12, 1.92, 0.12), m_metal)
	_add_box(vis, Vector3(-0.82, 1.94, 0.72), Vector3(0.54, 0.08, 0.10), m_metal)

	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.80, 0.38)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.80, 0.38)
	gm.emission_energy_multiplier = 1.6
	_glow_mats.append(gm)
	var orb_m: SphereMesh = SphereMesh.new()
	orb_m.radius = 0.09
	orb_m.height = 0.18
	var orb_mi: MeshInstance3D = MeshInstance3D.new()
	orb_mi.mesh = orb_m
	orb_mi.position = Vector3(-0.60, 1.82, 0.72)
	orb_mi.material_override = gm
	vis.add_child(orb_mi)
