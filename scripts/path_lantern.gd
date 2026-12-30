@tool
extends Node3D
class_name PathLantern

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
var _lantern_light: OmniLight3D

func _ready() -> void:
	if _toon_shader == null:
		_toon_shader = load("res://shaders/wa_toon.gdshader") as Shader
	if _tex_wood == null:
		_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	if _wc_paper_tex == null or _wc_wash_tex == null:
		_wc_paper_tex = WatercolorTexRes.create_paper_texture(256)
		_wc_wash_tex = WatercolorTexRes.create_wash_texture(256)
	_lantern_light = get_node_or_null("LanternLight") as OmniLight3D
	_build_lantern()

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

func _make_wood_mat() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _toon_shader
	mat.set_shader_parameter("shadow_tint", Color(0.34, 0.30, 0.54, 1.0))
	mat.set_shader_parameter("hatch_strength", hatch_strength)
	mat.set_shader_parameter("watercolor_wash_strength", watercolor_wash_strength)
	mat.set_shader_parameter("watercolor_paper_strength", watercolor_paper_strength)
	mat.set_shader_parameter("pigment_edge_strength", pigment_edge_strength)
	if _wc_paper_tex != null and _wc_wash_tex != null:
		mat.set_shader_parameter("paper_tex", _wc_paper_tex)
		mat.set_shader_parameter("wash_tex", _wc_wash_tex)
		mat.set_shader_parameter("use_wc_maps", true)
	if _tex_wood != null:
		mat.set_shader_parameter("albedo_tex", _tex_wood)
		mat.set_shader_parameter("use_texture", true)
		mat.set_shader_parameter("use_triplanar", true)
		mat.set_shader_parameter("triplanar_scale", 0.56)
		mat.set_shader_parameter("base_color", Color(0.42, 0.26, 0.16).lerp(Color.WHITE, 0.55) * 1.08)
	else:
		mat.set_shader_parameter("base_color", Color(0.42, 0.26, 0.16))
	_mats.append(mat)
	return mat

func _build_lantern() -> void:
	var old_vis := get_node_or_null("PathLanternVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	_mats.clear()

	var vis := Node3D.new()
	vis.name = "PathLanternVisuals"
	add_child(vis)

	var m_wood := _make_wood_mat()
	var post_b := BoxMesh.new()
	post_b.size = Vector3(0.11, 1.80, 0.11)
	var post_mi := MeshInstance3D.new()
	post_mi.mesh = post_b
	post_mi.position = Vector3(0.0, 0.90, 0.0)
	post_mi.material_override = m_wood
	vis.add_child(post_mi)

	var arm_b := BoxMesh.new()
	arm_b.size = Vector3(0.42, 0.08, 0.08)
	var arm_mi := MeshInstance3D.new()
	arm_mi.mesh = arm_b
	arm_mi.position = Vector3(0.16, 1.74, 0.0)
	arm_mi.material_override = m_wood
	vis.add_child(arm_mi)

	var lan_mat := StandardMaterial3D.new()
	lan_mat.albedo_color = Color(1.0, 0.84, 0.42)
	lan_mat.emission_enabled = true
	lan_mat.emission = Color(1.0, 0.72, 0.28)
	lan_mat.emission_energy_multiplier = 2.0

	var l_m := CylinderMesh.new()
	l_m.top_radius = 0.08
	l_m.bottom_radius = 0.10
	l_m.height = 0.20
	l_m.radial_segments = 8
	var l_mi := MeshInstance3D.new()
	l_mi.mesh = l_m
	l_mi.position = Vector3(0.32, 1.56, 0.0)
	l_mi.material_override = lan_mat
	vis.add_child(l_mi)
