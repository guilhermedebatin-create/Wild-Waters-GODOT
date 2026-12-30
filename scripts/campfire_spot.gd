@tool
extends Node3D
class_name CampfireSpot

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
var _tex_stone: Texture2D
var _mats: Array[ShaderMaterial] = []
var _lantern_light: OmniLight3D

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
	_lantern_light = get_node_or_null("FlameLight") as OmniLight3D
	_build_campfire()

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

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.48, lift: float = 0.68) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _toon_shader
	mat.set_shader_parameter("shadow_tint", Color(0.32, 0.28, 0.48, 1.0))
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
		mat.set_shader_parameter("base_color", col.lerp(Color.WHITE, lift) * 1.08)
	else:
		mat.set_shader_parameter("use_texture", false)
		mat.set_shader_parameter("base_color", col)
	_mats.append(mat)
	return mat

func _add_tapered_prism(st: SurfaceTool, center: Vector3, bot_r: float, top_r: float, height: float, sides: int, bot_col: Color, top_col: Color, yaw := 0.0) -> void:
	var half_h := height * 0.5
	var bot_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	for i in range(sides):
		var ang := yaw + (TAU * float(i)) / float(sides)
		bot_pts.append(center + Vector3(cos(ang) * bot_r, -half_h, sin(ang) * bot_r))
		top_pts.append(center + Vector3(cos(ang) * top_r, half_h, sin(ang) * top_r))
	for i in range(sides):
		var ni := (i + 1) % sides
		st.set_color(bot_col); st.add_vertex(bot_pts[i])
		st.set_color(bot_col); st.add_vertex(bot_pts[ni])
		st.set_color(top_col); st.add_vertex(top_pts[i])
		st.set_color(bot_col); st.add_vertex(bot_pts[ni])
		st.set_color(top_col); st.add_vertex(top_pts[ni])
		st.set_color(top_col); st.add_vertex(top_pts[i])
		st.set_color(top_col); st.add_vertex(center + Vector3(0.0, half_h, 0.0))
		st.set_color(top_col); st.add_vertex(top_pts[i])
		st.set_color(top_col); st.add_vertex(top_pts[ni])

func _build_campfire() -> void:
	var old_vis := get_node_or_null("CampfireVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()

	var vis := Node3D.new()
	vis.name = "CampfireVisuals"
	add_child(vis)

	var ring_st := SurfaceTool.new()
	ring_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(9):
		var a := (TAU * float(i)) / 9.0
		_add_tapered_prism(ring_st, Vector3(cos(a) * 0.62, 0.12, sin(a) * 0.62), 0.22, 0.16, 0.24, 6, Color(0.45, 0.42, 0.44), Color(0.62, 0.58, 0.58), a)
	ring_st.generate_normals()
	var stones := MeshInstance3D.new()
	stones.mesh = ring_st.commit()
	stones.material_override = _make_mat(Color(0.56, 0.50, 0.48), _tex_stone, 0.48, 0.74)
	vis.add_child(stones)

	var log_mat := _make_mat(Color(0.34, 0.21, 0.14), _tex_wood, 0.56, 0.45)
	for i in range(3):
		var bm := BoxMesh.new()
		bm.size = Vector3(0.76, 0.10, 0.12)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.position = Vector3(0.0, 0.11, 0.0)
		mi.rotation_degrees = Vector3(12.0, float(i) * 58.0 + 15.0, 0.0)
		mi.material_override = log_mat
		vis.add_child(mi)

	var fire_mat := StandardMaterial3D.new()
	fire_mat.albedo_color = Color(1.0, 0.52, 0.14)
	fire_mat.emission_enabled = true
	fire_mat.emission = Color(1.0, 0.44, 0.08)
	fire_mat.emission_energy_multiplier = 2.6
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.28
	cone.height = 0.56
	var flame := MeshInstance3D.new()
	flame.mesh = cone
	flame.position = Vector3(0.0, 0.34, 0.0)
	flame.material_override = fire_mat
	vis.add_child(flame)

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.88, 0.40)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.84, 0.34)
	core_mat.emission_energy_multiplier = 3.1
	var core_cone := CylinderMesh.new()
	core_cone.top_radius = 0.01
	core_cone.bottom_radius = 0.14
	core_cone.height = 0.34
	var core := MeshInstance3D.new()
	core.mesh = core_cone
	core.position = Vector3(0.0, 0.26, 0.0)
	core.material_override = core_mat
	vis.add_child(core)
