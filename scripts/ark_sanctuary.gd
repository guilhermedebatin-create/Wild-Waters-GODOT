@tool
extends Node3D
class_name ArkSanctuary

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
var _tex_ruin: Texture2D

var _mats: Array[ShaderMaterial] = []
var _ark_head: Node3D
var _ark_arm_l: Node3D
var _ark_arm_r: Node3D
var _ark_gear: Node3D
var _glow_mats: Array[StandardMaterial3D] = []
var _lantern_light: OmniLight3D

func configure_shared_resources(
	toon_shader: Shader,
	paper_tex: Texture2D,
	wash_tex: Texture2D,
	tex_wood: Texture2D,
	tex_stone: Texture2D,
	tex_ruin: Texture2D
) -> void:
	_toon_shader = toon_shader
	_wc_paper_tex = paper_tex
	_wc_wash_tex = wash_tex
	_tex_wood = tex_wood
	_tex_stone = tex_stone
	_tex_ruin = tex_ruin

func _ready() -> void:
	if _toon_shader == null:
		_toon_shader = load("res://shaders/wa_toon.gdshader") as Shader
	if _tex_wood == null:
		_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	if _tex_stone == null:
		_tex_stone = load("res://assets/textures/wa_stone_masonry.png") as Texture2D
	if _tex_ruin == null:
		_tex_ruin = load("res://assets/textures/wa_ruin_stone.png") as Texture2D
	if _wc_paper_tex == null or _wc_wash_tex == null:
		_wc_paper_tex = WatercolorTexRes.create_paper_texture(256)
		_wc_wash_tex = WatercolorTexRes.create_wash_texture(256)

	_lantern_light = get_node_or_null("RuneLight") as OmniLight3D
	_build_ark()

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
	var k: float = 1.55 if phase_idx == 2 else (0.80 if phase_idx == 1 else 0.35)
	if _lantern_light != null:
		_lantern_light.light_energy = k

func get_interact_world_pos() -> Vector3:
	var m: Marker3D = get_node_or_null("InteractAnchor") as Marker3D
	return m.global_position if m != null else global_position

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var t: float = Time.get_ticks_msec() * 0.001
	if _ark_head != null:
		_ark_head.rotation.y = sin(t * 0.7) * 0.28
		_ark_head.rotation.x = sin(t * 1.6) * 0.05
	if _ark_arm_l != null and _ark_arm_r != null:
		_ark_arm_l.rotation.x = sin(t * 1.3) * 0.08
		_ark_arm_r.rotation.x = -sin(t * 1.3) * 0.08
	if _ark_gear != null:
		_ark_gear.rotation.z += delta * 1.1
	for gm in _glow_mats:
		gm.emission_energy_multiplier = 1.35 + sin(t * 2.8) * 0.25

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.52, lift: float = 0.62) -> ShaderMaterial:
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

func _add_glow_orb(parent: Node3D, p: Vector3, col: Color, radius: float = 0.08) -> void:
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = col
	gm.emission_enabled = true
	gm.emission = col
	gm.emission_energy_multiplier = 1.6
	_glow_mats.append(gm)
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = sm
	mi.position = p
	mi.material_override = gm
	parent.add_child(mi)

func _build_ark() -> void:
	var old_vis: Node = get_node_or_null("ArkVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()
	_glow_mats.clear()
	var vis: Node3D = Node3D.new()
	vis.name = "ArkVisuals"
	add_child(vis)

	var m_stone: ShaderMaterial = _make_mat(Color(0.84, 0.72, 0.60), _tex_stone, 0.48, 0.65)
	var m_ruin: ShaderMaterial = _make_mat(Color.WHITE, _tex_ruin, 0.52, 0.90)
	var m_wood: ShaderMaterial = _make_mat(Color(0.66, 0.44, 0.26), _tex_wood, 0.55, 0.54)
	var m_copper: ShaderMaterial = _make_mat(Color(0.56, 0.42, 0.30))
	var m_steel: ShaderMaterial = _make_mat(Color(0.46, 0.50, 0.56))
	var m_brass: ShaderMaterial = _make_mat(Color(0.86, 0.68, 0.30))
	var m_scarf: ShaderMaterial = _make_mat(Color(0.78, 0.24, 0.22))

	# Plataforma octogonal em 2 degraus + inscrições metálicas
	_add_cyl(vis, Vector3(0.0, 0.04, 0.0), 1.38, 1.48, 0.08, 8, m_stone)
	_add_cyl(vis, Vector3(0.0, 0.11, 0.0), 1.14, 1.24, 0.07, 8, m_ruin)

	# 4 pilares rúnicos nos cantos
	var corners: Array = [
		Vector2(-1.05, -1.05),
		Vector2( 1.05, -1.05),
		Vector2(-1.05,  1.05),
		Vector2( 1.05,  1.05),
	]
	for idx in range(corners.size()):
		var c: Vector2 = corners[idx]
		_add_box(vis, Vector3(c.x, 0.25, c.y), Vector3(0.26, 0.50, 0.26), m_ruin)
		_add_box(vis, Vector3(c.x, 0.52, c.y), Vector3(0.30, 0.06, 0.30), m_brass)
		if idx % 2 == 0:
			_add_glow_orb(vis, Vector3(c.x, 0.62, c.y), Color(0.24, 0.95, 0.88), 0.08)

	# Atril de missões ao lado do ARK
	_add_box(vis, Vector3(-1.15, 0.38, 0.42), Vector3(0.62, 0.72, 0.46), m_wood)
	_add_box(vis, Vector3(-1.15, 0.76, 0.42), Vector3(0.70, 0.06, 0.54), m_brass)

	# Golem ARK (companheiro mecânico estilo Wild Arms)
	var golem: Node3D = Node3D.new()
	golem.name = "ArkGolemNPC"
	golem.position = Vector3(0.0, 0.15, 0.0)
	vis.add_child(golem)

	_add_box(golem, Vector3(-0.22, 0.30, 0.0), Vector3(0.22, 0.58, 0.26), m_steel)
	_add_box(golem, Vector3( 0.22, 0.30, 0.0), Vector3(0.22, 0.58, 0.26), m_steel)
	_add_box(golem, Vector3(0.0, 0.92, 0.0), Vector3(0.76, 0.72, 0.48), m_copper)
	_add_box(golem, Vector3(0.0, 1.05, 0.25), Vector3(0.46, 0.32, 0.08), m_brass)
	_add_glow_orb(golem, Vector3(0.0, 1.04, 0.30), Color(0.22, 0.96, 0.90), 0.08)
	_add_box(golem, Vector3(0.0, 1.30, 0.0), Vector3(0.58, 0.12, 0.44), m_scarf)

	# Engrenagem giratória nas costas
	_ark_gear = Node3D.new()
	_ark_gear.position = Vector3(0.0, 1.02, -0.30)
	golem.add_child(_ark_gear)
	_add_cyl(_ark_gear, Vector3.ZERO, 0.26, 0.26, 0.08, 8, m_brass, Vector3(90.0, 0.0, 0.0))
	_add_box(_ark_gear, Vector3.ZERO, Vector3(0.64, 0.10, 0.06), m_steel)
	_add_box(_ark_gear, Vector3.ZERO, Vector3(0.10, 0.64, 0.06), m_steel)

	# Cabeça & visor luminoso
	_ark_head = Node3D.new()
	_ark_head.position = Vector3(0.0, 1.54, 0.0)
	golem.add_child(_ark_head)
	_add_box(_ark_head, Vector3.ZERO, Vector3(0.42, 0.36, 0.38), m_steel)
	_add_box(_ark_head, Vector3(0.0, 0.22, 0.0), Vector3(0.10, 0.16, 0.10), m_brass)
	_add_glow_orb(_ark_head, Vector3(-0.10, 0.03, 0.20), Color(0.32, 0.98, 0.92), 0.055)
	_add_glow_orb(_ark_head, Vector3( 0.10, 0.03, 0.20), Color(0.32, 0.98, 0.92), 0.055)

	# Braços articulados
	_ark_arm_l = Node3D.new()
	_ark_arm_l.position = Vector3(-0.52, 1.15, 0.0)
	golem.add_child(_ark_arm_l)
	_add_box(_ark_arm_l, Vector3(0.0, -0.28, 0.0), Vector3(0.22, 0.62, 0.24), m_steel)
	_add_box(_ark_arm_l, Vector3(0.0, 0.04, 0.0), Vector3(0.28, 0.18, 0.28), m_brass)

	_ark_arm_r = Node3D.new()
	_ark_arm_r.position = Vector3(0.52, 1.15, 0.0)
	golem.add_child(_ark_arm_r)
	_add_box(_ark_arm_r, Vector3(0.0, -0.28, 0.0), Vector3(0.22, 0.62, 0.24), m_steel)
	_add_box(_ark_arm_r, Vector3(0.0, 0.04, 0.0), Vector3(0.28, 0.18, 0.28), m_brass)
