extends Node3D
class_name WorldLakeProps

signal golem_awakened()
signal cinematic_focus_requested(target_pos: Vector3, active: bool)
signal collectible_picked(kind: String, label: String, count_now: int, max_count: int)

const WATERFALL_POS: Vector3 = Vector3(-6.5, 0.08, -21.8)
const SOUTH_PORTAL_POS: Vector3 = Vector3(-9.0, 0.08, 17.5)
const LEVER_POS: Vector3 = Vector3(-16.2, 0.35, -12.6)
const GOLEM_POS: Vector3 = Vector3(-18.8, -1.75, -15.8)
const MOON_ISLET_POS: Vector3 = Vector3(-19.5, 0.08, 2.6)

enum GolemState {
	SLEEPING,
	WAKING,
	AWAKE,
}

var golem_state: int = GolemState.SLEEPING
var _golem_timer: float = 0.0

var planks_collected: int = 0
var total_planks: int = 6
var fragments_collected: int = 0
var fragments_installed: int = 0
var total_fragments: int = 10
var old_wood: int = 0
var old_wood_collected: int = 0
var total_wood_spots: int = 8

var _toon_shader: Shader
var _waterfall_shader: Shader
var _tex_ruin: Texture2D
var _tex_cliff: Texture2D
var _tex_wood: Texture2D
var _wave_fn: Callable
var _terrain_fn: Callable

var _lever_arm: Node3D
var _lever_rune_mat: StandardMaterial3D
var _golem_root: Node3D
var _golem_head: Node3D
var _golem_arm_l: Node3D
var _golem_arm_r: Node3D
var _golem_eye_mat: StandardMaterial3D
var _golem_splash: CPUParticles3D
var _golem_wave_ring: MeshInstance3D
var _golem_wave_mat: StandardMaterial3D

var _sfx_gear: AudioStreamPlayer3D
var _sfx_splash: AudioStreamPlayer3D
var _sfx_crystal: AudioStreamPlayer
var _sfx_pickup: AudioStreamPlayer

var _plank_nodes: Array = [] # {node, pos, collected}
var _frag_nodes: Array = []  # {node, ring, name, pos, collected}
var _wood_nodes: Array = []  # {node, pos, phase, collected}
var _lilypads: Array = []
var _seaweeds: Array = []
var _ambient_fish: Array = []
var _birds: Array = []

var _nav_obstacles: Array = [] # Array of {x, z, r} for boat collisions
var _wc_paper_tex: Texture2D
var _wc_wash_tex: Texture2D

func setup(
	toon_shader: Shader,
	waterfall_shader: Shader,
	tex_ruin: Texture2D,
	tex_cliff: Texture2D,
	tex_wood: Texture2D,
	wave_fn: Callable,
	gear_stream: AudioStream,
	splash_stream: AudioStream,
	crystal_stream: AudioStream,
	pickup_stream: AudioStream,
	waterfall_stream: AudioStream,
	paper_tex: Texture2D = null,
	wash_tex: Texture2D = null,
	terrain_fn: Callable = Callable()
) -> void:
	_toon_shader = toon_shader
	_waterfall_shader = waterfall_shader
	_tex_ruin = tex_ruin
	_tex_cliff = tex_cliff
	_tex_wood = tex_wood
	_wave_fn = wave_fn
	_terrain_fn = terrain_fn
	_wc_paper_tex = paper_tex
	_wc_wash_tex = wash_tex

	_sfx_crystal = _make_2d_sfx(crystal_stream, -7.0)
	_sfx_pickup = _make_2d_sfx(pickup_stream, -8.0)

	_build_submerged_ruins()
	_build_moon_islet()
	_build_wrecked_boat()
	_build_lakebed_life()
	_build_south_portal()
	_build_waterfall(waterfall_stream)
	_build_lever_and_golem(gear_stream, splash_stream)
	_build_floating_planks()
	_build_past_fragments()
	_build_old_wood_spots()
	_build_ambient_life()

func get_boat_obstacles() -> Array:
	return _nav_obstacles

func _make_2d_sfx(stream: AudioStream, vol: float) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	if stream != null:
		p.stream = stream
	p.volume_db = vol
	add_child(p)
	return p

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.45) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _toon_shader
	m.set_shader_parameter("shadow_tint", Color(0.32, 0.30, 0.56, 1.0))
	m.set_shader_parameter("hatch_strength", 0.08)
	m.set_shader_parameter("watercolor_wash_strength", 0.22)
	m.set_shader_parameter("watercolor_paper_strength", 0.045)
	m.set_shader_parameter("pigment_edge_strength", 0.18)
	if _wc_paper_tex != null and _wc_wash_tex != null:
		m.set_shader_parameter("paper_tex", _wc_paper_tex)
		m.set_shader_parameter("wash_tex", _wc_wash_tex)
		m.set_shader_parameter("use_wc_maps", true)
	if tex != null:
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("use_texture", true)
		m.set_shader_parameter("use_triplanar", true)
		m.set_shader_parameter("triplanar_scale", tri_scale)
		m.set_shader_parameter("base_color", col)
	else:
		m.set_shader_parameter("use_texture", false)
		m.set_shader_parameter("base_color", col)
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

func _build_submerged_ruins() -> void:
	var m_ruin: ShaderMaterial = _make_mat(Color.WHITE, _tex_ruin, 0.42)
	var m_moss: ShaderMaterial = _make_mat(Color(0.32, 0.50, 0.36))

	# Sunken ancient staircase descending into the central abyss (-10.2, -3.0)
	var stair_root: Node3D = Node3D.new()
	stair_root.position = Vector3(-10.2, -0.35, -3.2)
	stair_root.rotation_degrees.y = 22.0
	add_child(stair_root)
	for i in range(6):
		_add_box(stair_root, Vector3(0.0, -float(i) * 0.34, float(i) * 0.72), Vector3(3.4, 0.38, 0.85), m_ruin)
	# Flanking fallen columns
	_add_cyl(stair_root, Vector3(-2.1, -0.2, 0.8), 0.48, 0.55, 2.2, 8, m_ruin, Vector3(12.0, 0.0, -18.0))
	_add_cyl(stair_root, Vector3( 2.2, -0.8, 1.4), 0.44, 0.52, 2.6, 8, m_ruin, Vector3(72.0, 15.0, 10.0))

	# Broken hydraulic aqueduct arch at (-15.5, 4.5)
	var arch: Node3D = Node3D.new()
	arch.position = Vector3(-15.5, 0.08, 4.8)
	arch.rotation_degrees.y = -34.0
	add_child(arch)
	_add_cyl(arch, Vector3(-2.4, 0.35, 0.0), 0.55, 0.72, 3.8, 6, m_ruin)
	_add_cyl(arch, Vector3( 2.4, 0.05, 0.0), 0.55, 0.72, 3.2, 6, m_ruin, Vector3(0.0, 0.0, 8.0))
	_add_box(arch, Vector3(-0.7, 2.25, 0.0), Vector3(4.1, 0.65, 1.15), m_ruin, Vector3(0.0, 0.0, -4.0))
	_add_box(arch, Vector3(-1.4, 2.62, 0.0), Vector3(2.2, 0.16, 1.05), m_moss)
	_nav_obstacles.append({"x": -15.5 - 2.0, "z": 4.8 - 1.3, "r": 1.3})
	_nav_obstacles.append({"x": -15.5 + 2.0, "z": 4.8 + 1.3, "r": 1.3})

	# Tilted ruin column cluster in deep west (-21.0, -3.5)
	var west_ruin: Node3D = Node3D.new()
	west_ruin.position = Vector3(-21.0, 0.08, -3.5)
	add_child(west_ruin)
	_add_cyl(west_ruin, Vector3(0.0, 0.35, 0.0), 0.62, 0.80, 4.2, 6, m_ruin, Vector3(8.0, 0.0, 14.0))
	_nav_obstacles.append({"x": -21.0, "z": -3.5, "r": 1.45})

func _sample_bed_y(x: float, z: float) -> float:
	if _terrain_fn.is_valid():
		return float(_terrain_fn.call(x, z))
	return -2.1

func _build_moon_islet() -> void:
	var root: Node3D = Node3D.new()
	root.name = "MoonSanctuaryIslet"
	root.position = MOON_ISLET_POS
	add_child(root)

	var m_sand: ShaderMaterial = _make_mat(Color(0.84, 0.68, 0.48), _tex_cliff, 0.25)
	var m_ruin: ShaderMaterial = _make_mat(Color.WHITE, _tex_ruin, 0.42)
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))
	var m_shrub: ShaderMaterial = _make_mat(Color(0.36, 0.54, 0.32))
	var m_wood: ShaderMaterial = _make_mat(Color(0.56, 0.36, 0.22), _tex_wood, 0.52)

	var rune_mat: StandardMaterial3D = StandardMaterial3D.new()
	rune_mat.albedo_color = Color(0.24, 0.94, 0.88)
	rune_mat.emission_enabled = true
	rune_mat.emission = Color(0.22, 0.92, 0.88)
	rune_mat.emission_energy_multiplier = 1.6

	# Banco de areia e terraço rochoso emergindo da água
	_add_cyl(root, Vector3(0.0, -0.42, 0.0), 2.75, 3.35, 1.05, 12, m_sand)
	_add_cyl(root, Vector3(0.0, 0.16, 0.0), 2.25, 2.65, 0.36, 10, m_sand)
	_add_cyl(root, Vector3(0.0, 0.38, 0.0), 1.35, 1.55, 0.14, 8, m_ruin)

	# Obelisco Lunar central com anel rúnico turquesa
	_add_cyl(root, Vector3(0.0, 1.25, 0.0), 0.30, 0.46, 1.75, 6, m_ruin)
	_add_cyl(root, Vector3(0.0, 1.55, 0.0), 0.38, 0.38, 0.16, 6, rune_mat)
	_add_box(root, Vector3(0.0, 2.22, 0.0), Vector3(0.36, 0.36, 0.14), m_brass, Vector3(0.0, 0.0, 45.0))

	# Pedras costeiras, pequeno poste de amarração e arbustos secos
	_add_cyl(root, Vector3(1.65, 0.48, 0.85), 0.09, 0.11, 0.92, 8, m_wood)
	for i in range(4):
		var a: float = float(i) * (TAU / 4.0) + 0.5
		_add_box(root, Vector3(cos(a) * 1.45, 0.42, sin(a) * 1.45), Vector3(0.45, 0.36, 0.42), m_shrub, Vector3(8.0, a * 57.0, 0.0))

	_nav_obstacles.append({"x": MOON_ISLET_POS.x, "z": MOON_ISLET_POS.z, "r": 2.95})

func _build_wrecked_boat() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WreckedBoatWest"
	var wx: float = -27.8
	var wz: float = -9.8
	root.position = Vector3(wx, -0.08, wz)
	root.rotation_degrees = Vector3(14.0, 38.0, -18.0)
	add_child(root)

	var m_old_wood: ShaderMaterial = _make_mat(Color(0.42, 0.30, 0.22), _tex_wood, 0.56)
	var m_moss: ShaderMaterial = _make_mat(Color(0.30, 0.48, 0.34))
	_add_box(root, Vector3(0.0, 0.05, 0.0), Vector3(1.35, 0.42, 3.10), m_old_wood)
	_add_box(root, Vector3(-0.62, 0.32, 0.0), Vector3(0.14, 0.48, 2.85), m_old_wood, Vector3(0.0, 0.0, -12.0))
	_add_box(root, Vector3( 0.62, 0.32, 0.0), Vector3(0.14, 0.48, 2.85), m_old_wood, Vector3(0.0, 0.0,  12.0))
	# Mastro partido & placas com musgo
	_add_cyl(root, Vector3(0.0, 0.95, -0.25), 0.07, 0.10, 1.85, 8, m_old_wood, Vector3(16.0, 0.0, -22.0))
	_add_box(root, Vector3(-0.35, 0.52, 0.55), Vector3(0.55, 0.12, 0.95), m_moss)
	_nav_obstacles.append({"x": wx, "z": wz, "r": 1.95})

func _build_lakebed_life() -> void:
	var m_slate: ShaderMaterial = _make_mat(Color(0.48, 0.50, 0.54), _tex_ruin, 0.45)
	var m_sand_rock: ShaderMaterial = _make_mat(Color(0.62, 0.56, 0.50), _tex_cliff, 0.34)
	var m_kelp: ShaderMaterial = _make_mat(Color(0.22, 0.54, 0.40))
	var m_kelp_deep: ShaderMaterial = _make_mat(Color(0.16, 0.42, 0.46))
	var m_wood: ShaderMaterial = _make_mat(Color(0.44, 0.28, 0.18), _tex_wood, 0.55)

	var c_glow: StandardMaterial3D = StandardMaterial3D.new()
	c_glow.albedo_color = Color(0.24, 0.94, 0.88)
	c_glow.emission_enabled = true
	c_glow.emission = Color(0.20, 0.90, 0.86)
	c_glow.emission_energy_multiplier = 1.45

	# Rochas submersas variadas espalhadas por toda a bacia (+1m a +5m)
	var rock_pts: Array = [
		Vector3(-2.5, 0.8, 1.2), Vector3(-5.2, 1.1, 6.2), Vector3(-7.4, 0.95, -5.8),
		Vector3(-11.2, 1.25, 8.5), Vector3(-13.8, 1.15, -1.4), Vector3(-16.2, 1.0, -7.2),
		Vector3(-22.5, 1.4, -1.8), Vector3(-24.8, 1.5, 3.8), Vector3(-26.5, 1.35, -4.5),
		Vector3(-29.0, 1.55, 6.2), Vector3(-14.5, 1.05, 13.8), Vector3(-6.2, 0.9, 13.2),
		Vector3(-8.5, 1.1, -14.5), Vector3(-12.2, 1.2, -16.8), Vector3(-23.5, 1.3, 14.2),
	]
	for i in range(rock_pts.size()):
		var rp: Vector3 = rock_pts[i]
		var by: float = _sample_bed_y(rp.x, rp.z)
		var sc: float = rp.y
		_add_cyl(self, Vector3(rp.x, by + 0.18 * sc, rp.z), 0.45 * sc, 0.72 * sc, 0.52 * sc, 7, m_slate if i % 2 == 0 else m_sand_rock, Vector3(float(i % 5) * 4.0, float(i) * 28.0, 0.0))

	# Algas submersas ondulantes em águas rasas, médias e fundo rochoso
	var kelp_pts: Array = [
		Vector2(-1.4, 0.8), Vector2(-2.2, 6.8), Vector2(-3.8, -4.5), Vector2(-5.4, 2.2),
		Vector2(-6.8, -9.2), Vector2(-8.2, 8.8), Vector2(-10.5, -1.8), Vector2(-12.0, 5.2),
		Vector2(-14.2, -11.5), Vector2(-16.5, 9.6), Vector2(-17.8, -6.4), Vector2(-21.2, 7.8),
		Vector2(-24.0, -7.8), Vector2(-26.8, 1.2), Vector2(-28.4, -4.2), Vector2(-4.5, 12.2),
		Vector2(-9.8, 14.5), Vector2(-13.5, -15.2), Vector2(-22.2, -12.8), Vector2(-7.2, -16.0),
	]
	for i in range(kelp_pts.size()):
		var kp: Vector2 = kelp_pts[i]
		var by: float = _sample_bed_y(kp.x, kp.y)
		var h: float = clampf(absf(by) * 0.42, 0.45, 1.35)
		var kroot: Node3D = Node3D.new()
		kroot.position = Vector3(kp.x, by + 0.05, kp.y)
		add_child(kroot)
		for b in range(2):
			_add_box(kroot, Vector3(float(b) * 0.14 - 0.07, h * 0.5, 0.0), Vector3(0.11, h, 0.04), m_kelp if i % 3 != 0 else m_kelp_deep, Vector3(0.0, float(b) * 55.0, float(b) * 8.0 - 4.0))
		_seaweeds.append({"node": kroot, "phase": float(i) * 0.85})

	# Destroços e cristais rúnicos nas fossas profundas (-4m..-5m)
	var deep_spots: Array = [Vector2(-24.8, -2.2), Vector2(-26.2, 4.5), Vector2(-19.2, -14.2)]
	for d in deep_spots:
		var by: float = _sample_bed_y(d.x, d.y)
		_add_box(self, Vector3(d.x, by + 0.18, d.y), Vector3(1.15, 0.16, 0.24), m_wood, Vector3(8.0, 24.0, -6.0))
		_add_box(self, Vector3(d.x + 0.45, by + 0.24, d.y - 0.3), Vector3(0.16, 0.42, 0.16), c_glow, Vector3(12.0, 35.0, 14.0))

func _build_south_portal() -> void:
	var root: Node3D = Node3D.new()
	root.name = "SouthPassagePortal"
	root.position = SOUTH_PORTAL_POS
	add_child(root)

	var m_ruin: ShaderMaterial = _make_mat(Color.WHITE, _tex_ruin, 0.40)
	var m_cliff: ShaderMaterial = _make_mat(Color(0.95, 0.88, 0.82), _tex_cliff, 0.25)
	var rune_mat: StandardMaterial3D = StandardMaterial3D.new()
	rune_mat.albedo_color = Color(0.24, 0.94, 0.88)
	rune_mat.emission_enabled = true
	rune_mat.emission = Color(0.20, 0.92, 0.88)
	rune_mat.emission_energy_multiplier = 1.65

	for side in [-1.0, 1.0]:
		var px: float = side * 3.1
		_add_box(root, Vector3(px, -0.45, 0.0), Vector3(2.2, 1.6, 2.2), m_cliff)
		_add_cyl(root, Vector3(px, 1.45, 0.0), 0.72, 0.92, 3.8, 6, m_ruin)
		_add_box(root, Vector3(px, 3.45, 0.0), Vector3(1.85, 0.48, 1.85), m_ruin)
		_add_cyl(root, Vector3(px, 2.55, 0.0), 0.78, 0.78, 0.18, 6, rune_mat)
		_nav_obstacles.append({"x": SOUTH_PORTAL_POS.x + px, "z": SOUTH_PORTAL_POS.z, "r": 1.55})

	# Broken lintel overhang on each pillar
	_add_box(root, Vector3(-2.1, 3.85, 0.0), Vector3(2.3, 0.55, 1.35), m_ruin, Vector3(0.0, 0.0, -7.0))
	_add_box(root, Vector3( 2.2, 3.80, 0.0), Vector3(2.1, 0.55, 1.35), m_ruin, Vector3(0.0, 0.0,  9.0))

func _build_waterfall(waterfall_stream: AudioStream) -> void:
	var root: Node3D = Node3D.new()
	root.name = "NorthernWaterfall"
	root.position = WATERFALL_POS
	add_child(root)

	var m_cliff: ShaderMaterial = _make_mat(Color.WHITE, _tex_cliff, 0.16)
	var m_ruin: ShaderMaterial = _make_mat(Color.WHITE, _tex_ruin, 0.42)

	# Flank cliff buttresses & ancient stone spillway channel
	_add_box(root, Vector3(-4.2, 3.8, -1.5), Vector3(4.2, 9.5, 4.4), m_cliff, Vector3(0.0, 12.0, -4.0))
	_add_box(root, Vector3( 4.2, 3.8, -1.5), Vector3(4.2, 9.5, 4.4), m_cliff, Vector3(0.0, -14.0, 4.0))
	_add_box(root, Vector3( 0.0, 4.5, -2.6), Vector3(5.6, 10.2, 2.4), m_cliff)
	_add_box(root, Vector3(-2.35, 4.2, -0.9), Vector3(0.85, 8.8, 1.6), m_ruin)
	_add_box(root, Vector3( 2.35, 4.2, -0.9), Vector3(0.85, 8.8, 1.6), m_ruin)

	# Flow-mapped waterfall curtain
	var wf_mat: ShaderMaterial = ShaderMaterial.new()
	wf_mat.shader = _waterfall_shader

	var qm: PlaneMesh = PlaneMesh.new()
	qm.size = Vector2(3.8, 9.6)
	qm.subdivide_width = 16
	qm.subdivide_depth = 28
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.mesh = qm
	sheet.material_override = wf_mat
	sheet.position = Vector3(0.0, 4.2, -0.75)
	sheet.rotation_degrees.x = 84.0
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sheet)

	# Base foam & mist particle burst
	var mist: CPUParticles3D = CPUParticles3D.new()
	mist.position = Vector3(0.0, 0.25, 0.45)
	mist.amount = 42
	mist.lifetime = 1.25
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.22
	var mm: StandardMaterial3D = StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(0.92, 0.98, 0.96, 0.65)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mm
	mist.mesh = sm
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(1.8, 0.2, 0.7)
	mist.direction = Vector3(0.0, 1.0, 0.6)
	mist.spread = 48.0
	mist.initial_velocity_min = 1.2
	mist.initial_velocity_max = 2.6
	mist.gravity = Vector3(0.0, -3.2, 0.0)
	mist.scale_amount_min = 0.65
	mist.scale_amount_max = 1.65
	root.add_child(mist)

	if waterfall_stream != null:
		if "loop" in waterfall_stream:
			waterfall_stream.set("loop", true)
		var asp: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		asp.stream = waterfall_stream
		asp.volume_db = -9.0
		asp.max_distance = 28.0
		asp.autoplay = true
		root.add_child(asp)

	_nav_obstacles.append({"x": WATERFALL_POS.x - 3.8, "z": WATERFALL_POS.z - 1.2, "r": 2.1})
	_nav_obstacles.append({"x": WATERFALL_POS.x + 3.8, "z": WATERFALL_POS.z - 1.2, "r": 2.1})

func _build_lever_and_golem(gear_stream: AudioStream, splash_stream: AudioStream) -> void:
	var m_ruin: ShaderMaterial = _make_mat(Color.WHITE, _tex_ruin, 0.44)
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))
	var m_steel: ShaderMaterial = _make_mat(Color(0.46, 0.50, 0.56))

	# Lever Stone Platform
	var lp: Node3D = Node3D.new()
	lp.name = "AncientLeverPedestal"
	lp.position = LEVER_POS
	lp.rotation_degrees.y = 35.0
	add_child(lp)
	_add_cyl(lp, Vector3(0.0, -0.55, 0.0), 1.45, 1.85, 1.4, 8, m_ruin)
	_add_box(lp, Vector3(0.0, 0.35, 0.0), Vector3(0.76, 0.62, 0.58), m_ruin)
	_add_cyl(lp, Vector3(-0.42, 0.45, 0.0), 0.26, 0.26, 0.10, 8, m_brass, Vector3(0.0, 0.0, 90.0))

	_lever_rune_mat = StandardMaterial3D.new()
	_lever_rune_mat.albedo_color = Color(0.16, 0.48, 0.48)
	_lever_rune_mat.emission_enabled = true
	_lever_rune_mat.emission = Color(0.20, 0.96, 0.90)
	_lever_rune_mat.emission_energy_multiplier = 0.0
	_add_box(lp, Vector3(0.0, 0.42, 0.30), Vector3(0.54, 0.12, 0.06), _lever_rune_mat)

	_lever_arm = Node3D.new()
	_lever_arm.position = Vector3(0.0, 0.62, 0.0)
	_lever_arm.rotation_degrees.x = 34.0
	lp.add_child(_lever_arm)
	_add_cyl(_lever_arm, Vector3(0.0, 0.48, 0.0), 0.05, 0.06, 0.96, 8, m_steel)
	_add_cyl(_lever_arm, Vector3(0.0, 0.96, 0.0), 0.12, 0.12, 0.14, 8, m_brass)

	_sfx_gear = AudioStreamPlayer3D.new()
	if gear_stream != null:
		_sfx_gear.stream = gear_stream
	_sfx_gear.volume_db = -4.0
	_sfx_gear.max_distance = 34.0
	lp.add_child(_sfx_gear)

	_nav_obstacles.append({"x": LEVER_POS.x, "z": LEVER_POS.z, "r": 1.65})

	# Colossal Ancient Golem in the northwestern channel
	_golem_root = Node3D.new()
	_golem_root.name = "ColossalLagoonGolem"
	_golem_root.position = GOLEM_POS
	_golem_root.rotation_degrees.y = 38.0
	add_child(_golem_root)

	_add_box(_golem_root, Vector3(0.0, 0.95, 0.0), Vector3(2.25, 2.20, 1.45), m_ruin)
	_add_box(_golem_root, Vector3(0.0, 1.65, 0.72), Vector3(1.45, 0.95, 0.25), m_brass)

	_golem_eye_mat = StandardMaterial3D.new()
	_golem_eye_mat.albedo_color = Color(0.18, 0.44, 0.46)
	_golem_eye_mat.emission_enabled = true
	_golem_eye_mat.emission = Color(0.24, 0.98, 0.92)
	_golem_eye_mat.emission_energy_multiplier = 0.0
	_add_box(_golem_root, Vector3(0.0, 1.55, 0.88), Vector3(0.46, 0.46, 0.16), _golem_eye_mat, Vector3(0.0, 0.0, 45.0))

	_golem_head = Node3D.new()
	_golem_head.position = Vector3(0.0, 2.35, 0.0)
	_golem_root.add_child(_golem_head)
	_add_box(_golem_head, Vector3(0.0, 0.35, 0.0), Vector3(1.10, 0.95, 1.05), m_ruin)
	_add_box(_golem_head, Vector3(-0.26, 0.42, 0.54), Vector3(0.24, 0.18, 0.10), _golem_eye_mat)
	_add_box(_golem_head, Vector3( 0.26, 0.42, 0.54), Vector3(0.24, 0.18, 0.10), _golem_eye_mat)

	_golem_arm_l = Node3D.new()
	_golem_arm_l.position = Vector3(-1.55, 1.75, 0.0)
	_golem_root.add_child(_golem_arm_l)
	_add_box(_golem_arm_l, Vector3(0.0, -0.78, 0.0), Vector3(0.74, 1.95, 0.78), m_ruin)
	_add_box(_golem_arm_l, Vector3(0.0, 0.12, 0.0), Vector3(0.90, 0.46, 0.90), m_brass)

	_golem_arm_r = Node3D.new()
	_golem_arm_r.position = Vector3(1.55, 1.75, 0.0)
	_golem_root.add_child(_golem_arm_r)
	_add_box(_golem_arm_r, Vector3(0.0, -0.78, 0.0), Vector3(0.74, 1.95, 0.78), m_ruin)
	_add_box(_golem_arm_r, Vector3(0.0, 0.12, 0.0), Vector3(0.90, 0.46, 0.90), m_brass)

	_golem_splash = CPUParticles3D.new()
	_golem_splash.position = Vector3(GOLEM_POS.x, 0.15, GOLEM_POS.z)
	_golem_splash.amount = 52
	_golem_splash.lifetime = 1.4
	_golem_splash.emitting = false
	var gsm: SphereMesh = SphereMesh.new()
	gsm.radius = 0.34
	gsm.height = 0.26
	var gmm: StandardMaterial3D = StandardMaterial3D.new()
	gmm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmm.albedo_color = Color(0.92, 0.96, 0.92, 0.78)
	gmm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gsm.material = gmm
	_golem_splash.mesh = gsm
	_golem_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_golem_splash.emission_box_extents = Vector3(1.8, 0.2, 1.6)
	_golem_splash.direction = Vector3(0.0, 1.0, 0.0)
	_golem_splash.spread = 55.0
	_golem_splash.initial_velocity_min = 2.0
	_golem_splash.initial_velocity_max = 4.6
	_golem_splash.gravity = Vector3(0.0, -5.0, 0.0)
	add_child(_golem_splash)

	var wave_tm := TorusMesh.new()
	wave_tm.inner_radius = 1.65
	wave_tm.outer_radius = 2.05
	wave_tm.rings = 28
	wave_tm.ring_segments = 8
	_golem_wave_mat = StandardMaterial3D.new()
	_golem_wave_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_golem_wave_mat.albedo_color = Color(0.32, 0.96, 0.94, 0.0)
	_golem_wave_mat.emission_enabled = true
	_golem_wave_mat.emission = Color(0.28, 0.92, 0.96)
	_golem_wave_mat.emission_energy_multiplier = 2.0
	_golem_wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_golem_wave_ring = MeshInstance3D.new()
	_golem_wave_ring.mesh = wave_tm
	_golem_wave_ring.material_override = _golem_wave_mat
	_golem_wave_ring.position = Vector3(GOLEM_POS.x, 0.14, GOLEM_POS.z)
	_golem_wave_ring.visible = false
	add_child(_golem_wave_ring)

	_sfx_splash = AudioStreamPlayer3D.new()
	if splash_stream != null:
		_sfx_splash.stream = splash_stream
	_sfx_splash.volume_db = -3.0
	_sfx_splash.max_distance = 40.0
	_golem_root.add_child(_sfx_splash)

	_nav_obstacles.append({"x": GOLEM_POS.x, "z": GOLEM_POS.z, "r": 2.45})

func trigger_golem_awakening() -> bool:
	if golem_state != GolemState.SLEEPING:
		return false
	golem_state = GolemState.WAKING
	_golem_timer = 0.0
	if _sfx_gear != null:
		_sfx_gear.play()
	if _sfx_splash != null:
		_sfx_splash.play()
	if _golem_splash != null:
		_golem_splash.emitting = true
	if _golem_wave_ring != null:
		_golem_wave_ring.visible = false
		_golem_wave_ring.scale = Vector3.ONE
	emit_signal("cinematic_focus_requested", Vector3(GOLEM_POS.x, 1.4, GOLEM_POS.z), true)
	return true

func reset_golem() -> void:
	golem_state = GolemState.SLEEPING
	_golem_timer = 0.0
	if _lever_arm != null:
		_lever_arm.rotation_degrees.x = 34.0
	if _lever_rune_mat != null:
		_lever_rune_mat.emission_energy_multiplier = 0.0
	if _golem_eye_mat != null:
		_golem_eye_mat.emission_energy_multiplier = 0.0
	if _golem_root != null:
		_golem_root.position = GOLEM_POS
	if _golem_head != null:
		_golem_head.rotation = Vector3.ZERO
	if _golem_arm_l != null and _golem_arm_r != null:
		_golem_arm_l.rotation = Vector3.ZERO
		_golem_arm_r.rotation = Vector3.ZERO
	if _golem_splash != null:
		_golem_splash.emitting = false
	if _golem_wave_ring != null:
		_golem_wave_ring.visible = false
		_golem_wave_ring.scale = Vector3.ONE
	emit_signal("cinematic_focus_requested", Vector3.ZERO, false)

func _build_floating_planks() -> void:
	var coords: Array = [
		Vector2(-2.6, -1.6),
		Vector2(-3.8,  8.2),
		Vector2(-7.2, -3.6),
		Vector2(-10.5, 6.4),
		Vector2(-5.2, -8.2),
		Vector2(-13.8, 1.8),
	]
	total_planks = coords.size()
	var m_wood: ShaderMaterial = _make_mat(Color(0.86, 0.64, 0.36), _tex_wood, 0.65)
	for i in range(coords.size()):
		var pt: Vector2 = coords[i]
		var root: Node3D = Node3D.new()
		root.position = Vector3(pt.x, 0.08, pt.y)
		root.rotation_degrees.y = float(i) * 42.0
		add_child(root)
		_add_box(root, Vector3(0.0, 0.02, 0.0), Vector3(0.95, 0.08, 0.32), m_wood)
		_add_box(root, Vector3(0.0, 0.07, 0.0), Vector3(0.14, 0.04, 0.36), _make_mat(Color(0.95, 0.80, 0.32)))
		_plank_nodes.append({"node": root, "pos": Vector3(pt.x, 0.08, pt.y), "phase": float(i) * 1.1, "collected": false})

func _build_past_fragments() -> void:
	var defs: Array = [
		{"name": "Quilha de Cedro Fóssil", "x": -2.4, "z": -3.0},
		{"name": "Tábuas de Casco Reforçado", "x": -4.2, "z": 5.8},
		{"name": "Bico de Proa em Bronze", "x": -6.8, "z": -7.5},
		{"name": "Bancada & Leme Articulado", "x": -11.5, "z": 0.4},
		{"name": "Arcabouço Turbina Bombordo", "x": -3.2, "z": -12.0},
		{"name": "Arcabouço Turbina Boreste", "x": -12.8, "z": -6.2},
		{"name": "Rotores de Liga Antiga", "x": -16.5, "z": 1.2},
		{"name": "Caldeira & Dutos de Pressão", "x": -19.2, "z": 9.2},
		{"name": "Estabilizadores & Farol de Proa", "x": -9.0, "z": 13.8},
		{"name": "Núcleo de Éter da Cachoeira", "x": -6.5, "z": -16.5},
	]
	total_fragments = defs.size()
	var m_ring: ShaderMaterial = _make_mat(Color(0.88, 0.68, 0.30))
	for i in range(defs.size()):
		var d: Dictionary = defs[i]
		var root: Node3D = Node3D.new()
		var p: Vector3 = Vector3(float(d["x"]), 0.72, float(d["z"]))
		root.position = p
		add_child(root)

		var crys_mat: StandardMaterial3D = StandardMaterial3D.new()
		crys_mat.albedo_color = Color(0.28, 0.96, 0.92)
		crys_mat.emission_enabled = true
		crys_mat.emission = Color(0.24, 0.95, 0.88)
		crys_mat.emission_energy_multiplier = 1.9
		_add_box(root, Vector3.ZERO, Vector3(0.24, 0.50, 0.24), crys_mat, Vector3(14.0, 45.0, 12.0))

		var ring: Node3D = Node3D.new()
		root.add_child(ring)
		_add_box(ring, Vector3.ZERO, Vector3(0.54, 0.08, 0.10), m_ring, Vector3(22.0, 0.0, 16.0))
		_add_box(ring, Vector3.ZERO, Vector3(0.10, 0.08, 0.54), m_ring, Vector3(22.0, 0.0, 16.0))

		_frag_nodes.append({"node": root, "ring": ring, "name": str(d["name"]), "pos": p, "phase": float(i) * 0.9, "collected": false})

func _build_old_wood_spots() -> void:
	var spots: Array = [
		Vector2(4.2, -7.8),
		Vector2(13.2, -8.5),
		Vector2(18.0, -2.2),
		Vector2(17.8, 2.2),
		Vector2(17.4, 9.2),
		Vector2(14.5, 13.4),
		Vector2(4.6, 9.2),
		Vector2(10.6, 1.8),
	]
	total_wood_spots = spots.size()
	var m_wood: ShaderMaterial = _make_mat(Color(0.58, 0.38, 0.22), _tex_wood, 0.62)
	var m_glow_band := StandardMaterial3D.new()
	m_glow_band.albedo_color = Color(0.98, 0.80, 0.32)
	m_glow_band.emission_enabled = true
	m_glow_band.emission = Color(0.95, 0.74, 0.22)
	m_glow_band.emission_energy_multiplier = 1.25
	for i in range(spots.size()):
		var pt: Vector2 = spots[i]
		var ty: float = _sample_bed_y(pt.x, pt.y)
		var root: Node3D = Node3D.new()
		root.position = Vector3(pt.x, ty + 0.08, pt.y)
		root.rotation_degrees.y = float(i) * 37.0
		add_child(root)
		_add_box(root, Vector3(0.0, 0.06, -0.06), Vector3(0.72, 0.12, 0.14), m_wood)
		_add_box(root, Vector3(0.0, 0.06, 0.09), Vector3(0.68, 0.11, 0.13), m_wood, Vector3(0.0, 12.0, 0.0))
		_add_box(root, Vector3(0.0, 0.15, 0.01), Vector3(0.64, 0.11, 0.13), m_wood, Vector3(0.0, -8.0, 0.0))
		_add_box(root, Vector3(0.0, 0.11, 0.01), Vector3(0.10, 0.22, 0.30), m_glow_band)
		_wood_nodes.append({"node": root, "pos": Vector3(pt.x, ty + 0.08, pt.y), "phase": float(i) * 0.8, "collected": false})

func export_state() -> Dictionary:
	var c_planks: Array = []
	for i in range(_plank_nodes.size()):
		if bool((_plank_nodes[i] as Dictionary)["collected"]):
			c_planks.append(i)
	var c_frags: Array = []
	for i in range(_frag_nodes.size()):
		if bool((_frag_nodes[i] as Dictionary)["collected"]):
			c_frags.append(i)
	var c_wood: Array = []
	for i in range(_wood_nodes.size()):
		if bool((_wood_nodes[i] as Dictionary)["collected"]):
			c_wood.append(i)
	return {
		"golem_awake": (golem_state != GolemState.SLEEPING),
		"collected_planks": c_planks,
		"collected_fragments": c_frags,
		"collected_wood_spots": c_wood,
		"old_wood": old_wood,
		"fragments_installed": fragments_installed,
	}

func restore_state(d: Dictionary) -> void:
	var c_planks: Array = d.get("collected_planks", [])
	planks_collected = 0
	for i in range(_plank_nodes.size()):
		var p: Dictionary = _plank_nodes[i]
		var got: bool = (i in c_planks)
		p["collected"] = got
		(p["node"] as Node3D).visible = not got
		if got:
			planks_collected += 1

	var c_frags: Array = d.get("collected_fragments", [])
	fragments_collected = 0
	for i in range(_frag_nodes.size()):
		var f: Dictionary = _frag_nodes[i]
		var got: bool = (i in c_frags)
		f["collected"] = got
		(f["node"] as Node3D).visible = not got
		if got:
			fragments_collected += 1

	var c_wood: Array = d.get("collected_wood_spots", [])
	old_wood_collected = 0
	for i in range(_wood_nodes.size()):
		var w: Dictionary = _wood_nodes[i]
		var got: bool = (i in c_wood)
		w["collected"] = got
		(w["node"] as Node3D).visible = not got
		if got:
			old_wood_collected += 1

	old_wood = maxi(0, int(d.get("old_wood", 0)))
	fragments_installed = clampi(int(d.get("fragments_installed", 0)), 0, fragments_collected)

	if bool(d.get("golem_awake", false)):
		golem_state = GolemState.AWAKE
		if _lever_arm != null:
			_lever_arm.rotation_degrees.x = -34.0
		if _lever_rune_mat != null:
			_lever_rune_mat.emission_energy_multiplier = 2.2
		if _golem_eye_mat != null:
			_golem_eye_mat.emission_energy_multiplier = 2.2
		if _golem_root != null:
			_golem_root.position.y = 0.52
		if _golem_arm_l != null and _golem_arm_r != null:
			_golem_arm_l.rotation.z = -0.22
			_golem_arm_r.rotation.z = 0.22
		if _golem_splash != null:
			_golem_splash.emitting = false
	else:
		reset_golem()

func reset_collectibles() -> void:
	restore_state({
		"golem_awake": false,
		"collected_planks": [],
		"collected_fragments": [],
		"collected_wood_spots": [],
		"old_wood": 0,
		"fragments_installed": 0,
	})

func _build_ambient_life() -> void:
	var m_pad: ShaderMaterial = _make_mat(Color(0.24, 0.56, 0.34))
	var m_flower: ShaderMaterial = _make_mat(Color(0.95, 0.78, 0.86))
	var pad_coords: Array = [
		Vector2(0.8, -4.2), Vector2(1.4, -3.5), Vector2(1.1, 7.5), Vector2(1.9, 8.2),
		Vector2(-3.2, 13.5), Vector2(-4.0, 14.2), Vector2(-12.2, 12.0),
	]
	for i in range(pad_coords.size()):
		var pt: Vector2 = pad_coords[i]
		var pad: MeshInstance3D = _add_cyl(self, Vector3(pt.x, 0.09, pt.y), 0.36, 0.36, 0.04, 10, m_pad)
		if i % 3 == 0:
			_add_box(pad, Vector3(0.08, 0.05, 0.0), Vector3(0.14, 0.08, 0.14), m_flower, Vector3(0.0, 30.0, 0.0))
		_lilypads.append({"node": pad, "pos": Vector3(pt.x, 0.09, pt.y), "phase": float(i)})

	# Ambient minnow schools (non-fishable ecosystem life)
	var m_minnow: ShaderMaterial = _make_mat(Color(0.76, 0.88, 0.90))
	for s_idx in range(2):
		var center: Vector3 = Vector3(-3.5, -0.32, 9.5) if s_idx == 0 else Vector3(-13.5, -0.38, -2.5)
		for j in range(4):
			var fish: MeshInstance3D = _add_box(self, center, Vector3(0.10, 0.09, 0.32), m_minnow)
			_ambient_fish.append({"node": fish, "center": center, "ang": float(j) * 1.5 + float(s_idx), "rad": 1.6 + float(j) * 0.35, "spd": 1.1 + float(j) * 0.12})

	# Canyon birds gliding high overhead
	var m_bird: ShaderMaterial = _make_mat(Color(0.32, 0.24, 0.22))
	for b_idx in range(2):
		var broot: Node3D = Node3D.new()
		broot.position = Vector3(-6.0, 11.5 + float(b_idx) * 2.2, 0.0)
		add_child(broot)
		_add_box(broot, Vector3.ZERO, Vector3(0.18, 0.12, 0.52), m_bird)
		_add_box(broot, Vector3(-0.42, 0.04, 0.0), Vector3(0.76, 0.04, 0.22), m_bird, Vector3(0.0, 0.0, 10.0))
		_add_box(broot, Vector3( 0.42, 0.04, 0.0), Vector3(0.76, 0.04, 0.22), m_bird, Vector3(0.0, 0.0, -10.0))
		_birds.append({"node": broot, "ang": float(b_idx) * PI, "rad": 11.0 + float(b_idx) * 4.0, "y": 11.5 + float(b_idx) * 2.4})

func try_collect_nearby_fragment(boat_pos: Vector3) -> bool:
	for f_raw in _frag_nodes:
		var f: Dictionary = f_raw
		if bool(f["collected"]):
			continue
		var fp: Vector3 = f["pos"]
		if Vector2(boat_pos.x - fp.x, boat_pos.z - fp.z).length() < 3.6:
			f["collected"] = true
			(f["node"] as Node3D).visible = false
			fragments_collected += 1
			if _sfx_crystal != null:
				_sfx_crystal.play()
			emit_signal("collectible_picked", "fragment", str(f["name"]), fragments_collected, total_fragments)
			return true
	return false

func get_nearest_fragment_prompt(boat_pos: Vector3) -> String:
	for f_raw in _frag_nodes:
		var f: Dictionary = f_raw
		if bool(f["collected"]):
			continue
		var fp: Vector3 = f["pos"]
		if Vector2(boat_pos.x - fp.x, boat_pos.z - fp.z).length() < 3.6:
			return "[E] Coletar Fragmento: %s (%d/%d)" % [str(f["name"]), fragments_collected, total_fragments]
	return ""

func update_world(delta: float, elapsed: float, player_pos: Vector3, player_on_boat: bool) -> void:
	# Floating planks: auto-collect when sailing right over them (or near on foot/boat)
	for p_raw in _plank_nodes:
		var p: Dictionary = p_raw
		if bool(p["collected"]):
			continue
		var node: Node3D = p["node"] as Node3D
		var pos: Vector3 = p["pos"]
		var wh: float = float(_wave_fn.call(pos.x, pos.z, elapsed))
		node.position.y = 0.08 + wh
		node.rotation.z = sin(elapsed * 2.1 + float(p["phase"])) * 0.08
		if player_on_boat and Vector2(player_pos.x - pos.x, player_pos.z - pos.z).length() < 2.25:
			p["collected"] = true
			node.visible = false
			planks_collected += 1
			if _sfx_pickup != null:
				_sfx_pickup.play()
			emit_signal("collectible_picked", "plank", "Tábua de Madeira", planks_collected, total_planks)

	# Old Wood bundles on camp shore: auto-collect when walking over them on foot
	if not player_on_boat:
		for w_raw in _wood_nodes:
			var w: Dictionary = w_raw
			if bool(w["collected"]):
				continue
			var wnode: Node3D = w["node"] as Node3D
			var wpos: Vector3 = w["pos"]
			wnode.position.y = wpos.y + sin(elapsed * 2.0 + float(w["phase"])) * 0.03
			if Vector2(player_pos.x - wpos.x, player_pos.z - wpos.z).length() < 1.55:
				w["collected"] = true
				wnode.visible = false
				old_wood += 1
				old_wood_collected += 1
				if _sfx_pickup != null:
					_sfx_pickup.play()
				emit_signal("collectible_picked", "wood", "Madeira Antiga", old_wood_collected, total_wood_spots)

	# Past fragment crystals bob & rotate
	for f_raw in _frag_nodes:
		var f: Dictionary = f_raw
		if bool(f["collected"]):
			continue
		var node: Node3D = f["node"] as Node3D
		var ring: Node3D = f["ring"] as Node3D
		var base_p: Vector3 = f["pos"]
		node.position.y = base_p.y + sin(elapsed * 2.2 + float(f["phase"])) * 0.16
		node.rotation.y += delta * 1.1
		ring.rotation.x += delta * 1.8

	# Golem awakening sequence
	if golem_state == GolemState.WAKING:
		_golem_timer += delta
		var lever_t: float = clampf(_golem_timer / 0.7, 0.0, 1.0)
		_lever_arm.rotation_degrees.x = lerpf(34.0, -34.0, lever_t)
		_lever_rune_mat.emission_energy_multiplier = lever_t * 2.2

		var rise_t: float = smoothstep(0.5, 2.7, _golem_timer)
		_golem_root.position.y = lerpf(GOLEM_POS.y, 0.52, rise_t)
		_golem_root.position.x = GOLEM_POS.x + sin(_golem_timer * 28.0) * 0.05 * (1.0 - rise_t)

		if _golem_wave_ring != null and _golem_wave_mat != null:
			if _golem_timer >= 0.55 and _golem_timer <= 2.95:
				var wt: float = clampf((_golem_timer - 0.55) / 2.4, 0.0, 1.0)
				_golem_wave_ring.visible = true
				var ws: float = lerpf(1.0, 3.6, wt)
				_golem_wave_ring.scale = Vector3(ws, 1.0, ws)
				var alpha: float = (1.0 - wt) * 0.78
				_golem_wave_mat.albedo_color = Color(0.32, 0.96, 0.94, alpha)
				_golem_wave_mat.emission_energy_multiplier = 2.2 * (1.0 - wt * 0.7)
			else:
				_golem_wave_ring.visible = false

		var wake_t: float = smoothstep(2.4, 4.0, _golem_timer)
		_golem_eye_mat.emission_energy_multiplier = wake_t * 2.6
		_golem_head.rotation.x = lerpf(0.28, 0.0, wake_t)
		_golem_arm_l.rotation.z = lerpf(0.0, -0.22, wake_t)
		_golem_arm_r.rotation.z = lerpf(0.0, 0.22, wake_t)

		if _golem_timer >= 4.2:
			golem_state = GolemState.AWAKE
			_golem_splash.emitting = false
			if _golem_wave_ring != null:
				_golem_wave_ring.visible = false
			emit_signal("cinematic_focus_requested", Vector3.ZERO, false)
			emit_signal("golem_awakened")
	elif golem_state == GolemState.AWAKE:
		_golem_root.position.y = 0.52 + sin(elapsed * 1.4) * 0.06
		_golem_eye_mat.emission_energy_multiplier = 2.2 + sin(elapsed * 3.0) * 0.35
		_golem_head.rotation.y = sin(elapsed * 0.55) * 0.16

	# Lilypads, minnows, and canyon birds
	for lp_raw in _lilypads:
		var lp: Dictionary = lp_raw
		var ln: Node3D = lp["node"] as Node3D
		var lpos: Vector3 = lp["pos"]
		ln.position.y = 0.09 + float(_wave_fn.call(lpos.x, lpos.z, elapsed))

	for sw_raw in _seaweeds:
		var sw: Dictionary = sw_raw
		var sn: Node3D = sw["node"] as Node3D
		var ph: float = float(sw["phase"])
		sn.rotation.z = sin(elapsed * 1.65 + ph) * 0.12
		sn.rotation.x = cos(elapsed * 1.25 + ph) * 0.08

	for af_raw in _ambient_fish:
		var af: Dictionary = af_raw
		var a: float = float(af["ang"]) + delta * float(af["spd"])
		af["ang"] = a
		var c: Vector3 = af["center"]
		var rad: float = float(af["rad"])
		var fn: Node3D = af["node"] as Node3D
		fn.position = Vector3(c.x + cos(a) * rad, c.y, c.z + sin(a) * rad)
		fn.rotation.y = -a

	for b_raw in _birds:
		var b: Dictionary = b_raw
		var ang: float = float(b["ang"]) + delta * 0.28
		b["ang"] = ang
		var rad: float = float(b["rad"])
		var bn: Node3D = b["node"] as Node3D
		bn.position = Vector3(-6.0 + cos(ang) * rad, float(b["y"]) + sin(elapsed * 1.8) * 0.35, sin(ang) * rad)
		bn.rotation.y = -ang
