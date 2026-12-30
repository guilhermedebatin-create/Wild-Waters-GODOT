extends Node3D
class_name CampLandmarks

const ARK_POS: Vector3 = Vector3(14.5, 1.32, -1.8)
const VESPER_POS: Vector3 = Vector3(6.0, 1.32, 0.45)
const BESTIARY_POS: Vector3 = Vector3(6.8, 1.32, 7.2)
const WINDMILL_POS: Vector3 = Vector3(14.8, 1.32, 9.8)
const SHIPYARD_POS: Vector3 = Vector3(5.6, 1.32, -5.6)

const ArkScene := preload("res://scenes/props/Ark.tscn")
const VesperScene := preload("res://scenes/props/Vesper.tscn")
const BestiaryScene := preload("res://scenes/props/Bestiary.tscn")
const WindmillScene := preload("res://scenes/props/Windmill.tscn")
const ShipyardScene := preload("res://scenes/props/Shipyard.tscn")

const ArkScript := preload("res://scripts/ark_sanctuary.gd")
const VesperScript := preload("res://scripts/vesper_post.gd")
const BestiaryScript := preload("res://scripts/bestiary_stand.gd")
const WindmillScript := preload("res://scripts/windmill.gd")
const ShipyardScript := preload("res://scripts/shipyard.gd")

var _ark: ArkScript
var _vesper: VesperScript
var _bestiary: BestiaryScript
var _windmill: WindmillScript
var _shipyard: ShipyardScript

func bind_existing(ark: ArkScript, vesper: VesperScript, bestiary: BestiaryScript, windmill: WindmillScript, shipyard: ShipyardScript) -> void:
	_ark = ark
	_vesper = vesper
	_bestiary = bestiary
	_windmill = windmill
	_shipyard = shipyard

const GUILD_POLE_POS: Vector3 = Vector3(5.6, 1.32, 8.6)

var _guild_flag_pivot: Node3D
var _guild_pole_world: Vector3 = GUILD_POLE_POS

func setup(
	toon_shader: Shader,
	terrain_fn: Callable,
	tex_wood: Texture2D,
	tex_stone: Texture2D,
	tex_shingles: Texture2D,
	tex_awning: Texture2D,
	tex_ruin: Texture2D,
	paper_tex: Texture2D = null,
	wash_tex: Texture2D = null
) -> void:
	if _ark == null:
		_ark = ArkScene.instantiate() as ArkScript
		if _ark != null:
			_ark.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone, tex_ruin)
			_ark.position = Vector3(ARK_POS.x, float(terrain_fn.call(ARK_POS.x, ARK_POS.z)), ARK_POS.z)
			_ark.rotation_degrees.y = -75.0
			add_child(_ark)

	if _vesper == null:
		_vesper = VesperScene.instantiate() as VesperScript
		if _vesper != null:
			_vesper.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone, tex_awning)
			_vesper.position = Vector3(VESPER_POS.x, float(terrain_fn.call(VESPER_POS.x, VESPER_POS.z)), VESPER_POS.z)
			_vesper.rotation_degrees.y = -18.0
			add_child(_vesper)

	if _bestiary == null:
		_bestiary = BestiaryScene.instantiate() as BestiaryScript
		if _bestiary != null:
			_bestiary.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone, tex_shingles)
			_bestiary.position = Vector3(BESTIARY_POS.x, float(terrain_fn.call(BESTIARY_POS.x, BESTIARY_POS.z)), BESTIARY_POS.z)
			_bestiary.rotation_degrees.y = 32.0
			add_child(_bestiary)

	if _windmill == null:
		_windmill = WindmillScene.instantiate() as WindmillScript
		if _windmill != null:
			_windmill.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone, tex_shingles)
			_windmill.position = Vector3(WINDMILL_POS.x, float(terrain_fn.call(WINDMILL_POS.x, WINDMILL_POS.z)), WINDMILL_POS.z)
			_windmill.rotation_degrees.y = -48.0
			add_child(_windmill)

	if _shipyard == null:
		_shipyard = ShipyardScene.instantiate() as ShipyardScript
		if _shipyard != null:
			_shipyard.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone)
			_shipyard.position = Vector3(SHIPYARD_POS.x, float(terrain_fn.call(SHIPYARD_POS.x, SHIPYARD_POS.z)), SHIPYARD_POS.z)
			_shipyard.rotation_degrees.y = 58.0
			add_child(_shipyard)

	_build_guild_pole(toon_shader, terrain_fn, tex_wood, tex_stone, paper_tex, wash_tex)

func _build_guild_pole(
	toon_shader: Shader,
	terrain_fn: Callable,
	tex_wood: Texture2D,
	tex_stone: Texture2D,
	paper_tex: Texture2D,
	wash_tex: Texture2D
) -> void:
	var old_pole: Node = get_node_or_null("FilgaiaGuildPole")
	if old_pole != null:
		remove_child(old_pole)
		old_pole.free()
	var gp_root := Node3D.new()
	gp_root.name = "FilgaiaGuildPole"
	var gy: float = float(terrain_fn.call(GUILD_POLE_POS.x, GUILD_POLE_POS.z))
	_guild_pole_world = Vector3(GUILD_POLE_POS.x, gy, GUILD_POLE_POS.z)
	gp_root.position = _guild_pole_world
	add_child(gp_root)

	var _mk := func(col: Color, tex: Texture2D = null) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = toon_shader
		m.set_shader_parameter("base_color", col)
		m.set_shader_parameter("shadow_tint", Color(0.32, 0.28, 0.52, 1.0))
		if paper_tex != null and wash_tex != null:
			m.set_shader_parameter("paper_tex", paper_tex)
			m.set_shader_parameter("wash_tex", wash_tex)
			m.set_shader_parameter("use_wc_maps", true)
		if tex != null:
			m.set_shader_parameter("albedo_tex", tex)
			m.set_shader_parameter("use_texture", true)
			m.set_shader_parameter("use_triplanar", true)
			m.set_shader_parameter("triplanar_scale", 0.52)
		return m

	var m_stone: ShaderMaterial = _mk.call(Color(0.84, 0.72, 0.58), tex_stone)
	var m_wood: ShaderMaterial = _mk.call(Color(0.58, 0.38, 0.24), tex_wood)
	var m_brass: ShaderMaterial = _mk.call(Color(0.88, 0.68, 0.28), null)
	var m_flag: ShaderMaterial = _mk.call(Color(0.80, 0.24, 0.22), null)
	var m_trim: ShaderMaterial = _mk.call(Color(0.95, 0.84, 0.46), null)

	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new(); pm.top_radius = 0.46; pm.bottom_radius = 0.58; pm.height = 0.34; pm.radial_segments = 8
	plinth.mesh = pm; plinth.position = Vector3(0.0, 0.17, 0.0); plinth.material_override = m_stone
	gp_root.add_child(plinth)

	var mast := MeshInstance3D.new()
	var mm := CylinderMesh.new(); mm.top_radius = 0.065; mm.bottom_radius = 0.095; mm.height = 4.20; mm.radial_segments = 8
	mast.mesh = mm; mast.position = Vector3(0.0, 2.25, 0.0); mast.material_override = m_wood
	gp_root.add_child(mast)

	var cross := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.04; cm.bottom_radius = 0.04; cm.height = 0.96; cm.radial_segments = 8
	cross.mesh = cm; cross.position = Vector3(0.32, 3.85, 0.0); cross.rotation.z = PI * 0.5; cross.material_override = m_brass
	gp_root.add_child(cross)

	var finial := MeshInstance3D.new()
	var fm := SphereMesh.new(); fm.radius = 0.12; fm.height = 0.24
	finial.mesh = fm; finial.position = Vector3(0.0, 4.42, 0.0); finial.material_override = m_brass
	gp_root.add_child(finial)

	_guild_flag_pivot = Node3D.new()
	_guild_flag_pivot.position = Vector3(0.08, 3.82, 0.0)
	gp_root.add_child(_guild_flag_pivot)

	var banner := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.92, 1.38, 0.04)
	banner.mesh = bm; banner.position = Vector3(0.46, -0.72, 0.0); banner.material_override = m_flag
	_guild_flag_pivot.add_child(banner)

	var emblem := MeshInstance3D.new()
	var em := BoxMesh.new(); em.size = Vector3(0.42, 0.42, 0.06)
	emblem.mesh = em; emblem.position = Vector3(0.46, -0.64, 0.0); emblem.rotation.z = PI * 0.25; emblem.material_override = m_trim
	_guild_flag_pivot.add_child(emblem)

func get_colliders() -> Array:
	var ap: Vector3 = _ark.global_position if _ark != null else ARK_POS
	var vp: Vector3 = _vesper.global_position if _vesper != null else VESPER_POS
	var bp: Vector3 = _bestiary.global_position if _bestiary != null else BESTIARY_POS
	var wp: Vector3 = _windmill.global_position if _windmill != null else WINDMILL_POS
	var sp: Vector3 = _shipyard.global_position if _shipyard != null else SHIPYARD_POS
	return [
		{"type": "circle", "x": ap.x, "z": ap.z, "r": 1.65},
		{"type": "circle", "x": vp.x + 0.35, "z": vp.z, "r": 1.45},
		{"type": "circle", "x": bp.x, "z": bp.z, "r": 1.25},
		{"type": "circle", "x": wp.x, "z": wp.z, "r": 1.85},
		{"type": "circle", "x": sp.x, "z": sp.z, "r": 1.85},
		{"type": "circle", "x": _guild_pole_world.x, "z": _guild_pole_world.z, "r": 0.65},
	]

func set_watercolor_params(wash_s: float, paper_s: float, edge_s: float, hatch_s: float = 0.08) -> void:
	if _ark != null: _ark.set_watercolor_params(wash_s, paper_s, edge_s, hatch_s)
	if _vesper != null: _vesper.set_watercolor_params(wash_s, paper_s, edge_s, hatch_s)
	if _bestiary != null: _bestiary.set_watercolor_params(wash_s, paper_s, edge_s, hatch_s)
	if _windmill != null: _windmill.set_watercolor_params(wash_s, paper_s, edge_s, hatch_s)
	if _shipyard != null: _shipyard.set_watercolor_params(wash_s, paper_s, edge_s, hatch_s)

func set_phase_lighting(phase_idx: int) -> void:
	if _ark != null: _ark.set_phase_lighting(phase_idx)
	if _vesper != null: _vesper.set_phase_lighting(phase_idx)
	if _bestiary != null: _bestiary.set_phase_lighting(phase_idx)
	if _windmill != null: _windmill.set_phase_lighting(phase_idx)
	if _shipyard != null: _shipyard.set_phase_lighting(phase_idx)

func update_animations(_delta: float, elapsed: float, caught_species_count: int) -> void:
	if _bestiary != null:
		_bestiary.update_discovered_count(caught_species_count)
	if _guild_flag_pivot != null:
		_guild_flag_pivot.rotation.y = sin(elapsed * 2.1) * 0.16 + cos(elapsed * 3.7) * 0.06
		_guild_flag_pivot.rotation.x = sin(elapsed * 2.8) * 0.07
