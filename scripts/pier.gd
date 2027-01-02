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

const DECKS := [
	Rect2(-0.3, -1.2, 3.75, 2.4),
	Rect2(0.85, -4.0, 1.9, 2.8),
	Rect2(0.85, 1.2, 1.9, 2.8),
	Rect2(-0.3, -6.2, 3.4, 2.2),
	Rect2(-0.3, 4.0, 3.4, 2.2)
]
const RAMP := Rect2(3.45, -1.2, 2.05, 2.4)

static func covers(point: Vector2, margin: float = 0.0) -> bool:
	if RAMP.grow(margin).has_point(point):
		return true
	for deck: Rect2 in DECKS:
		if deck.grow(margin).has_point(point):
			return true
	return false

static func walkable(point: Vector2) -> bool:
	for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		if not covers(point + offset * 0.29):
			return false
	if absf(point.y) > 5.65 or (point.x > 1.90 and absf(point.y) > 4.27):
		return false
	if point.x < 0.38 and absf(point.y) > 0.60 and absf(point.y) < 1.2:
		return false
	return true

func closest_landing(world: Vector3) -> Vector3:
	var p := to_local(world)
	var z := clampf(roundf(p.z / 5.1), -1.0, 1.0) * 5.1
	return to_global(Vector3(0.45, 0.60, z))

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

	# Tábuas individuais com variação de comprimento, altura e pigmentação
	var plank_cols: Array[Color] = [
		Color(0.68, 0.46, 0.28),
		Color(0.60, 0.40, 0.24),
		Color(0.73, 0.51, 0.32),
		Color(0.56, 0.37, 0.23),
	]
	var plank_mats: Array[ShaderMaterial] = []
	for pc in plank_cols:
		var wood := _make_mat(pc, _tex_wood, 0.42, 0.62)
		wood.set_shader_parameter("shadow_tint",Color("996957"))
		plank_mats.append(wood)
	for index in range(DECKS.size()):
		var deck: Rect2 = DECKS[index]
		var center := deck.get_center()
		var across := index == 1 or index == 2
		var length := deck.size.y if across else deck.size.x
		var width := deck.size.x if across else deck.size.y
		var platform := Node3D.new()
		platform.position = Vector3(center.x, 0, center.y)
		platform.rotation.y = PI * 0.5 if across else 0.0
		vis.add_child(platform)
		var count := ceili(length / 0.29)
		var step := length / count
		for i in range(count):
			var x := step * (i + 0.5) - length * 0.5
			var tint := (i * 3 + index + i / 3) % plank_mats.size()
			_add_box(platform, Vector3(x, pier_y, 0), Vector3(step - 0.009, 0.08, width + 0.024 * sin(i * 2.7)), plank_mats[tint])
		for side in [-1.0, 1.0]:
			var z: float = side * (width * 0.5 - 0.19)
			_add_box(platform, Vector3(0, 0.44, z), Vector3(length, 0.16, 0.16), m_beam)
			for end in [-1.0, 1.0]:
				var x: float = end * (length * 0.5 - 0.21)
				_add_cyl(platform, Vector3(x, -1.32, z), 0.13, 0.17, 3.44, 9, m_pile)
				_add_cyl(platform, Vector3(x, 0.02, z), 0.15, 0.16, 0.48, 9, m_wet)

	var slope := atan2(0.72, RAMP.size.x)
	_add_box(vis, Vector3(RAMP.get_center().x, 0.91, 0), Vector3(RAMP.size.x / cos(slope), 0.10, RAMP.size.y), m_beam, Vector3(0, 0, rad_to_deg(slope)))
	for side in [-1.0, 1.0]:
		var z: float = side * 6.08
		for x in [-0.13, 1.37, 2.93]:
			_add_cyl(vis, Vector3(x, 0.84, z), 0.095, 0.11, 0.73, 9, m_pile)
			for y in [0.97, 1.02, 1.07]:
				_add_cyl(vis, Vector3(x, y, z), 0.11, 0.11, 0.038, 10, m_rope)
		for x in [0.62, 2.15]:
			for half in [-1.0, 1.0]:
				_add_cyl(vis, Vector3(x + half * 0.38, 0.94, z), 0.023, 0.023, 0.8, 6, m_rope, Vector3(0, 0, 90 + half * 13))
		var cargo := Vector3(2.72, 0.6, side * 5.43)
		_add_box(vis, cargo + Vector3.UP * 0.26, Vector3(0.56, 0.52, 0.55), plank_mats[2])
		for y in [0.05, 0.47]:
			_add_box(vis, cargo + Vector3.UP * y, Vector3(0.59, 0.07, 0.58), m_beam)
		cargo.x -= 0.29
		cargo.z -= side * 0.62
		_add_cyl(vis, cargo + Vector3.UP * 0.31, 0.24, 0.25, 0.62, 12, m_beam)
		for y in [0.09, 0.53]:
			_add_cyl(vis, cargo + Vector3.UP * y, 0.26, 0.26, 0.045, 12, m_brass)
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

	for side in [-1.0, 1.0]:
		var lamp := Vector3(-0.13, 1.33, side * 6.08)
		_add_cyl(vis, lamp, 0.09, 0.11, 0.26, 8, lan_mat)
		_add_cyl(vis, lamp + Vector3.UP * 0.16, 0.055, 0.15, 0.09, 8, m_brass)
		_add_cyl(vis, Vector3(-0.08, 0.77, side * 1.02), 0.09, 0.11, 0.36, 9, m_pile)
		_add_cyl(vis, Vector3(-0.08, 0.83, side * 1.02), 0.115, 0.115, 0.09, 9, m_rope)

	for deck in vis.get_children():
		if deck != _lantern_pivot and deck.get_child_count() > 0:
			preload("res://scripts/world/static_details.gd").merge(deck)
	preload("res://scripts/world/static_details.gd").merge(vis)
	_build_tackle(vis)
func _build_tackle(vis: Node3D) -> void:
	var gear := Node3D.new()
	gear.name = "Tackle"
	gear.position = Vector3(2.55, 0.56, -5.15)
	vis.add_child(gear)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.26, 0.13)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.78, 0.57, 0.20)
	var float_red := StandardMaterial3D.new()
	float_red.albedo_color = Color(0.85, 0.22, 0.14)
	_add_box(gear, Vector3(0, 0.18, 0), Vector3(0.72, 0.36, 0.48), wood)
	_add_box(gear, Vector3(0, 0.37, 0), Vector3(0.62, 0.03, 0.38), brass)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.39, -0.24)
	gear.add_child(lid)
	_add_box(lid, Vector3(0, 0, 0.24), Vector3(0.76, 0.08, 0.52), wood)
	_add_box(lid, Vector3(0, 0.045, 0.42), Vector3(0.12, 0.02, 0.09), brass)
	_add_cyl(gear, Vector3(-0.16, 0.38, 0.03), 0.07, 0.07, 0.07, 8, float_red)
	_add_cyl(gear, Vector3(0.34, 0.83, -0.1), 0.025, 0.035, 1.35, 8, wood, Vector3(0, 0, -18))
	_add_cyl(gear, Vector3(0.51, 0.43, -0.1), 0.08, 0.08, 0.06, 8, brass, Vector3(90, 0, 0))
func get_tackle_world_pos() -> Vector3:
	return to_global(Vector3(2.55, 0.56, -5.15))
func toggle_tackle() -> bool:
	var lid := get_node_or_null("PierVisuals/Tackle/Lid") as Node3D
	if lid == null:
		return false
	lid.rotation.x = -1.2 if is_zero_approx(lid.rotation.x) else 0.0
	return not is_zero_approx(lid.rotation.x)
