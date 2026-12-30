@tool
extends Node3D
class_name ArtisanalPier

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

var _mats: Array[ShaderMaterial] = []
var _lantern_pivot: Node3D
var _lantern_light: OmniLight3D

func configure_shared_resources(
	toon_shader: Shader,
	paper_tex: Texture2D,
	wash_tex: Texture2D,
	tex_wood: Texture2D
) -> void:
	_toon_shader = toon_shader
	_wc_paper_tex = paper_tex
	_wc_wash_tex = wash_tex
	_tex_wood = tex_wood

func _ready() -> void:
	if _toon_shader == null:
		_toon_shader = load("res://shaders/wa_toon.gdshader") as Shader
	if _tex_wood == null:
		_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	if _wc_paper_tex == null or _wc_wash_tex == null:
		_wc_paper_tex = WatercolorTexRes.create_paper_texture(256)
		_wc_wash_tex = WatercolorTexRes.create_wash_texture(256)

	_lantern_light = get_node_or_null("LanternLight") as OmniLight3D
	_build_pier()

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

func get_board_world_pos() -> Vector3:
	var m: Marker3D = get_node_or_null("BoardAnchor") as Marker3D
	return m.global_position if m != null else global_position

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _lantern_pivot != null:
		var t: float = Time.get_ticks_msec() * 0.001
		_lantern_pivot.rotation.z = sin(t * 2.0) * 0.055
		_lantern_pivot.rotation.x = cos(t * 1.5) * 0.035

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.56, lift: float = 0.52) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _toon_shader
	mat.set_shader_parameter("shadow_tint", Color(0.34, 0.30, 0.56, 1.0))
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
		mat.set_shader_parameter("base_color", col.lerp(Color.WHITE, lift) * 1.04)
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

func _build_pier() -> void:
	var old_vis: Node = get_node_or_null("PierVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()
	var vis: Node3D = Node3D.new()
	vis.name = "PierVisuals"
	add_child(vis)

	var pier_y: float = 0.56
	var m_pile: ShaderMaterial = _make_mat(Color(0.44, 0.29, 0.19), _tex_wood, 0.58, 0.42)
	var m_wet: ShaderMaterial = _make_mat(Color(0.28, 0.19, 0.14), _tex_wood, 0.62, 0.30)
	var m_beam: ShaderMaterial = _make_mat(Color(0.50, 0.33, 0.20), _tex_wood, 0.56, 0.46)
	var m_rope: ShaderMaterial = _make_mat(Color(0.76, 0.66, 0.44))
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))

	# Estacas cilíndricas profundas com faixa de umidade junto à água
	for px in [3.6, 1.8, 0.0]:
		for pz in [-1.05, 1.05]:
			_add_cyl(vis, Vector3(px, -0.32, pz), 0.14, 0.17, 2.95, 10, m_pile)
			_add_cyl(vis, Vector3(px, 0.02, pz), 0.155, 0.165, 0.52, 10, m_wet)
			# Amarração de corda nos cabeços frontais e médios
			if px <= 1.8:
				_add_cyl(vis, Vector3(px, pier_y + 0.18, pz), 0.165, 0.165, 0.14, 10, m_rope)

	# Longarinas inferiores e defensas laterais
	_add_box(vis, Vector3(1.85, pier_y - 0.12, -0.85), Vector3(4.5, 0.14, 0.16), m_beam)
	_add_box(vis, Vector3(1.85, pier_y - 0.12,  0.85), Vector3(4.5, 0.14, 0.16), m_beam)
	_add_box(vis, Vector3(1.75, pier_y - 0.04, -1.16), Vector3(3.9, 0.10, 0.10), m_beam)
	_add_box(vis, Vector3(1.75, pier_y - 0.04,  1.16), Vector3(3.9, 0.10, 0.10), m_beam)

	# Tábuas individuais com variação de comprimento, altura e pigmentação
	var plank_cols: Array[Color] = [
		Color(0.68, 0.46, 0.28),
		Color(0.60, 0.40, 0.24),
		Color(0.73, 0.51, 0.32),
		Color(0.56, 0.37, 0.23),
	]
	var plank_mats: Array[ShaderMaterial] = []
	for pc in plank_cols:
		plank_mats.append(_make_mat(pc, _tex_wood, 0.58, 0.52))
	for i in range(13):
		var px: float = 4.05 - float(i) * 0.35
		var p_len: float = 2.36 + sin(float(i) * 2.1) * 0.08
		var p_y: float = pier_y + cos(float(i) * 3.7) * 0.012
		_add_box(vis, Vector3(px, p_y, 0.0), Vector3(0.30, 0.08, p_len), plank_mats[i % plank_mats.size()], Vector3(0.0, sin(float(i) * 1.4) * 0.9, 0.0))

	# Rampa natural descendo até a terra firme no leste
	_add_box(vis, Vector3(4.78, 0.86, 0.0), Vector3(1.65, 0.11, 2.15), m_beam, Vector3(0.0, 0.0, 22.0))

	# Pequena escada de embarque na lateral norte + caixote de iscas no canto
	for sy in [0.12, 0.34]:
		_add_box(vis, Vector3(0.85, sy, -1.20), Vector3(0.52, 0.05, 0.08), m_beam)
	_add_box(vis, Vector3(0.58, pier_y + 0.18, -0.78), Vector3(0.46, 0.32, 0.36), m_beam, Vector3(0.0, 14.0, 0.0))
	_add_box(vis, Vector3(0.58, pier_y + 0.36, -0.78), Vector3(0.48, 0.04, 0.38), m_brass, Vector3(0.0, 14.0, 0.0))

	# Passarela & Mirante Norte (local z = -1.05 .. -5.9 -> world z = +2.45 .. -2.4)
	_add_box(vis, Vector3(1.80, pier_y - 0.10, -3.15), Vector3(0.14, 0.12, 4.30), m_beam)
	_add_box(vis, Vector3(1.80, pier_y, -3.15), Vector3(1.14, 0.08, 4.28), plank_mats[0])
	_add_box(vis, Vector3(1.75, pier_y, -5.25), Vector3(1.82, 0.09, 1.52), plank_mats[2])
	for nx in [1.02, 2.48]:
		_add_cyl(vis, Vector3(nx, -0.35, -5.85), 0.12, 0.15, 2.75, 8, m_pile)
		_add_cyl(vis, Vector3(nx, 0.02, -5.85), 0.135, 0.145, 0.48, 8, m_wet)
		_add_cyl(vis, Vector3(nx, pier_y + 0.32, -5.85), 0.11, 0.12, 0.64, 8, m_pile)
		_add_cyl(vis, Vector3(nx, pier_y + 0.46, -5.85), 0.125, 0.125, 0.10, 8, m_rope)
	_add_box(vis, Vector3(1.75, pier_y + 0.56, -5.88), Vector3(1.62, 0.07, 0.08), m_beam)
	_add_box(vis, Vector3(0.92, pier_y + 0.32, -5.25), Vector3(0.08, 0.58, 1.32), m_beam)
	_add_box(vis, Vector3(0.92, pier_y + 0.58, -5.25), Vector3(0.09, 0.07, 1.38), m_beam)

	# Passarela & Mirante Sul (local z = +1.05 .. +5.5 -> world z = +4.55 .. +9.0)
	_add_box(vis, Vector3(1.80, pier_y - 0.10, 2.95), Vector3(0.14, 0.12, 3.85), m_beam)
	_add_box(vis, Vector3(1.80, pier_y, 2.95), Vector3(1.14, 0.08, 3.84), plank_mats[1])
	_add_box(vis, Vector3(1.75, pier_y, 4.85), Vector3(1.82, 0.09, 1.46), plank_mats[3])
	for sx in [1.02, 2.48]:
		_add_cyl(vis, Vector3(sx, -0.35, 5.42), 0.12, 0.15, 2.75, 8, m_pile)
		_add_cyl(vis, Vector3(sx, 0.02, 5.42), 0.135, 0.145, 0.48, 8, m_wet)
		_add_cyl(vis, Vector3(sx, pier_y + 0.32, 5.42), 0.11, 0.12, 0.64, 8, m_pile)
		_add_cyl(vis, Vector3(sx, pier_y + 0.46, 5.42), 0.125, 0.125, 0.10, 8, m_rope)
	_add_box(vis, Vector3(1.75, pier_y + 0.56, 5.46), Vector3(1.62, 0.07, 0.08), m_beam)
	_add_box(vis, Vector3(0.92, pier_y + 0.32, 4.85), Vector3(0.08, 0.58, 1.26), m_beam)
	_add_box(vis, Vector3(0.92, pier_y + 0.58, 4.85), Vector3(0.09, 0.07, 1.32), m_beam)

	# Pórtico Rústico de Entrada do Píer (lado leste junto à rampa, passagem central aberta!)
	for gz in [-1.18, 1.18]:
		_add_cyl(vis, Vector3(4.15, pier_y + 1.12, gz), 0.11, 0.13, 2.45, 8, m_pile)
		_add_cyl(vis, Vector3(4.15, pier_y + 0.42, gz), 0.135, 0.135, 0.14, 8, m_rope)
		_add_box(vis, Vector3(4.15, pier_y + 2.02, gz * 0.72), Vector3(0.10, 0.10, 0.64), m_beam, Vector3(38.0 * signf(gz), 0.0, 0.0))
	_add_box(vis, Vector3(4.15, pier_y + 2.34, 0.0), Vector3(0.18, 0.16, 2.75), m_beam)
	_add_box(vis, Vector3(4.15, pier_y + 2.16, 0.0), Vector3(0.08, 0.22, 1.10), m_brass)

	# Balde de Peixes e Rolo de Cordas no píer com água e aros de latão
	_add_cyl(vis, Vector3(2.35, pier_y + 0.22, -0.72), 0.22, 0.18, 0.36, 10, m_beam)
	_add_cyl(vis, Vector3(2.35, pier_y + 0.32, -0.72), 0.225, 0.225, 0.04, 10, m_brass)
	_add_cyl(vis, Vector3(2.35, pier_y + 0.14, -0.72), 0.195, 0.195, 0.04, 10, m_brass)
	_add_cyl(vis, Vector3(2.35, pier_y + 0.37, -0.72), 0.19, 0.19, 0.02, 10, _make_mat(Color(0.18, 0.62, 0.72)))
	_add_cyl(vis, Vector3(0.85, pier_y + 0.08, 0.78), 0.24, 0.28, 0.12, 12, m_rope)
	_add_box(vis, Vector3(3.15, pier_y + 0.15, 0.80), Vector3(0.38, 0.26, 0.32), m_beam, Vector3(0.0, -18.0, 0.0))

	# Poste com lampião balançando na ponta do píer
	_add_box(vis, Vector3(-0.02, pier_y + 0.95, -1.05), Vector3(0.11, 1.9, 0.11), m_pile)
	_add_box(vis, Vector3(0.18, pier_y + 1.82, -1.05), Vector3(0.45, 0.08, 0.08), m_pile)

	var lan_mat: StandardMaterial3D = StandardMaterial3D.new()
	lan_mat.albedo_color = Color(1.0, 0.82, 0.38)
	lan_mat.emission_enabled = true
	lan_mat.emission = Color(1.0, 0.72, 0.28)
	lan_mat.emission_energy_multiplier = 2.4

	_lantern_pivot = Node3D.new()
	_lantern_pivot.position = Vector3(0.36, pier_y + 1.78, -1.05)
	vis.add_child(_lantern_pivot)
	_add_cyl(_lantern_pivot, Vector3(0.0, -0.14, 0.0), 0.09, 0.11, 0.22, 8, lan_mat)
	_add_cyl(_lantern_pivot, Vector3(0.0, -0.02, 0.0), 0.13, 0.09, 0.05, 8, m_brass)
