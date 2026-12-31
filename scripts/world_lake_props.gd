extends Node3D
class_name WorldLakeProps

const Rocks := preload("res://scripts/world/canyon_geometry.gd")
const OasisLandscape := preload("res://scripts/oasis_landscape.gd")
const Layout := preload("res://scripts/world_layout.gd")

signal golem_awakened()
signal cinematic_focus_requested(target_pos: Vector3, active: bool)
signal collectible_picked(kind: String, label: String, count_now: int, max_count: int)

const WATERFALL_POS: Vector3 = Vector3(-14.33, 0.08, -37.76)
const SOUTH_PORTAL_POS: Vector3 = Vector3(-18.66, 0.08, 30.31)
const LEVER_POS: Vector3 = Vector3(-37.0, 0.35, -18.0)
const GOLEM_POS: Vector3 = Vector3(-45.0, -1.75, -25.0)
const MOON_ISLET_POS: Vector3 = Vector3(-48.0, 0.08, -16.0)
const RUIN_CLUE_POS: Vector3 = Vector3(-34.0, 0.08, -23.0)

var waterfall_pos: Vector3 = WATERFALL_POS
var south_portal_pos: Vector3 = SOUTH_PORTAL_POS
var lever_pos: Vector3 = LEVER_POS
var golem_pos: Vector3 = GOLEM_POS
var moon_islet_pos: Vector3 = MOON_ISLET_POS
var ruin_clue_pos: Vector3 = RUIN_CLUE_POS

func configure_layout(markers: Node3D) -> void:
	if markers == null:
		return
	var m0 := markers.get_node_or_null("Cachoeira") as Node3D
	if m0 != null:
		waterfall_pos = m0.global_position
	var m1 := markers.get_node_or_null("PortalSul") as Node3D
	if m1 != null:
		south_portal_pos = m1.global_position
	var m2 := markers.get_node_or_null("Alavanca") as Node3D
	if m2 != null:
		lever_pos = m2.global_position
	var m3 := markers.get_node_or_null("Golem") as Node3D
	if m3 != null:
		golem_pos = m3.global_position
	var m4 := markers.get_node_or_null("Ilhota") as Node3D
	if m4 != null:
		moon_islet_pos = m4.global_position
	var m5 := markers.get_node_or_null("Estela") as Node3D
	if m5 != null:
		ruin_clue_pos = m5.global_position

enum GolemState {
	SLEEPING,
	WAKING,
	AWAKE,
}

var golem_state: int = GolemState.SLEEPING
var _golem_timer: float = 0.0
var _golem_bolt_step: int = 0
var ruin_stele_read: bool = false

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
var _conduit_mats: Array = []
var _golem_root: Node3D
var _golem_head: Node3D
var _golem_arm_l: Node3D
var _golem_arm_r: Node3D
var _golem_eye_mat: StandardMaterial3D
var _golem_splash: CPUParticles3D
var _golem_debris: CPUParticles3D
var _golem_wave_ring: MeshInstance3D
var _golem_wave_mat: StandardMaterial3D
var _golem_wave_ring2: MeshInstance3D
var _golem_wave_mat2: StandardMaterial3D
var _golem_lightning: Node3D
var _golem_bolt_mat: StandardMaterial3D
var _stele_rune_mat: StandardMaterial3D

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
var _leaping_fish: Array = []
var _dragonflies: Array = []
var _fireflies: Array = []
var _birds: Array = []
var _flying_golem: Node3D
var _flying_golem_ang: float = 0.4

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
	_build_shelf_rocks()
	_build_waterfall(waterfall_stream)
	_build_lever_and_golem(gear_stream, splash_stream)
	_build_floating_planks()
	_build_past_fragments()
	_build_old_wood_spots()
	_build_ambient_life()
	for packed in [preload("res://scenes/BrokenArch.tscn"), preload("res://scenes/OasisBank.tscn"), preload("res://scenes/PierGear.tscn")]:
		var detail = packed.instantiate()
		add_child(detail)
		detail.build(self)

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

func _sandstone_relic() -> ShaderMaterial:
	var stone := _make_mat(Color("cbb18a"))
	stone.set_shader_parameter("strata_strength", .34)
	stone.set_shader_parameter("sandstone_wash", .65)
	return stone

func _build_submerged_ruins() -> void:
	# Um único conjunto arqueológico na enseada noroeste.
	var stone := _sandstone_relic()
	var moss := _make_mat(Color(0.32, 0.49, 0.34))
	var brass := _make_mat(Color(0.69, 0.56, 0.32))
	var site := Node3D.new()
	site.name = "EnseadaArqueologica"
	var floor_y := clampf(_sample_bed_y(-41.0, -23.0) + 0.12, -4.7, -2.8)
	site.position = Vector3(-41.0, floor_y, -23.0)
	add_child(site)
	# Lajes do pátio, com falhas nas bordas.
	for ix in range(7):
		for iz in range(5):
			if (ix == 0 and iz > 2) or (ix == 6 and iz == 0) or (ix * 7 + iz * 3) % 17 == 0:
				continue
			var p := Vector3((ix - 3) * 1.12, 0.0, (iz - 2) * 1.12)
			_add_box(site, p, Vector3(1.08, 0.28, 1.08), stone)
	# Colunata partida nas duas laterais do pátio.
	for side in [-1.0, 1.0]:
		for i in range(3):
			var x := -3.1 if side < 0 else 2.15 # Canal livre junto à estela.
			var z := -2.0 + float(i) * 2.0
			var h := 2.5 + float((i + (1 if side > 0 else 0)) % 3) * 0.65
			_add_cyl(site, Vector3(x, 0.25, z), 0.65, 0.72, 0.44, 8, stone)
			_add_cyl(site, Vector3(x, h * 0.5 + 0.4, z), 0.38, 0.49, h, 8, stone,
				Vector3(0, 0, float(i - 1) * 5.0))
			if h + floor_y > -0.7:
				_nav_obstacles.append({"x": -41.0 + x, "z": -23.0 + z, "r": 0.85})
	_add_box(site, Vector3(-3.1, 3.2, -1.0), Vector3(0.85, 0.5, 3.0), stone, Vector3(8, 0, 0))
	_add_box(site, Vector3(2.15, 2.8, 0.5), Vector3(0.85, 0.48, 2.2), stone, Vector3(-12, 0, 0))
	# Altar baixo e degraus submersos, com incrustações de bronze.
	_add_cyl(site, Vector3(0, 0.35, 0), 1.45, 1.65, 0.55, 8, stone)
	_add_cyl(site, Vector3(0, 0.68, 0), 1.18, 1.22, 0.14, 8, brass)
	_add_cyl(site, Vector3(0, 0.86, 0), 1.05, 1.10, 0.25, 8, moss)
	for i in range(3):
		_add_box(site, Vector3(0, 0.17 - float(i) * 0.06, 2.0 + float(i) * 0.65),
			Vector3(2.1, 0.20, 0.70), stone)

	preload("res://scripts/world/static_details.gd").merge(site)

	# Estela interativa permanece acessível pela água.
	var stele := Node3D.new()
	stele.name = "AncientRuinStele"
	stele.position = ruin_clue_pos
	stele.rotation_degrees.y = -26.0
	add_child(stele)
	_add_cyl(stele, Vector3(0, -0.45, 0), 0.92, 1.15, 1.35, 8, stone)
	_add_box(stele, Vector3(0, 0.62, 0), Vector3(0.95, 1.55, 0.34), stone)
	_add_box(stele, Vector3(0, 1.44, 0), Vector3(0.66, 0.24, 0.28), brass)
	_stele_rune_mat = StandardMaterial3D.new()
	_stele_rune_mat.albedo_color = Color(0.24, 0.94, 0.88)
	_stele_rune_mat.emission_enabled = true
	_stele_rune_mat.emission = Color(0.22, 0.92, 0.88)
	_stele_rune_mat.emission_energy_multiplier = 1.65
	_add_box(stele, Vector3(0, 0.78, 0.18), Vector3(.19,.19,.05), _stele_rune_mat,Vector3(0,0,45))
	for side in [-1,1]:
		for edge in [-1,1]:
			_add_box(stele, Vector3(.14*side,.78+.18*edge,.18),Vector3(.055,.46,.05),brass,Vector3(0,0,side*edge*38))
		_add_cyl(stele,Vector3(0,.78+.53*side,0),.59,.61,.11,8,stone)
	_nav_obstacles.append({"x": ruin_clue_pos.x, "z": ruin_clue_pos.z, "r": 1.35})
func _sample_bed_y(x: float, z: float) -> float:
	if _terrain_fn.is_valid():
		return float(_terrain_fn.call(x, z))
	return -2.1

func _build_moon_islet() -> void:
	var root: Node3D = Node3D.new()
	root.name = "MoonSanctuaryIslet"
	root.position = moon_islet_pos
	add_child(root)

	var m_sand: ShaderMaterial = _make_mat(Color("ce9561"))
	var m_ruin := _sandstone_relic()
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

	# Escadaria escalonada de 4 degraus descendo para Leste em direção à lagoa
	for st_i in range(4):
		var sx: float = 1.48 + float(st_i) * 0.46
		var sy: float = 0.26 - float(st_i) * 0.20
		_add_box(root, Vector3(sx, sy, 0.0), Vector3(0.54, 0.22, 1.45 - float(st_i) * 0.10), m_ruin)
	_add_cyl(root, Vector3(1.55, 0.52, -0.78), 0.14, 0.18, 0.65, 6, m_ruin)
	_add_cyl(root, Vector3(1.55, 0.82, -0.78), 0.16, 0.16, 0.08, 6, rune_mat)

	# Obelisco Lunar central com anel rúnico turquesa
	_add_cyl(root, Vector3(0.0, 1.25, 0.0), 0.30, 0.46, 1.75, 6, m_ruin)
	_add_cyl(root, Vector3(0.0, 1.55, 0.0), 0.38, 0.38, 0.16, 6, rune_mat)
	_add_box(root, Vector3(0.0, 2.22, 0.0), Vector3(0.36, 0.36, 0.14), m_brass, Vector3(0.0, 0.0, 45.0))

	# Pedras costeiras, pequeno poste de amarração e arbustos secos
	_add_cyl(root, Vector3(1.65, 0.48, 0.85), 0.09, 0.11, 0.92, 8, m_wood)
	for i in range(4):
		var a: float = float(i) * (TAU / 4.0) + 0.5
		_add_box(root, Vector3(cos(a) * 1.45, 0.42, sin(a) * 1.45), Vector3(0.45, 0.36, 0.42), m_shrub, Vector3(8.0, a * 57.0, 0.0))

	_nav_obstacles.append({"x": moon_islet_pos.x, "z": moon_islet_pos.z, "r": 3.10})

func _build_wrecked_boat() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WreckedBoatWest"
	var wx: float = -51.0
	var wz: float = -22.0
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
	var stone := _make_mat(Color(0.68, 0.55, 0.39), _tex_cliff, 0.28)
	var green := _make_mat(Color(0.27, 0.53, 0.37))
	var deep_green := _make_mat(Color(0.17, 0.41, 0.38))
	var rng := RandomNumberGenerator.new()
	rng.seed = 80423
	for patch_idx in range(52):
		var p := Vector2.ZERO
		var bed := 0.0
		for attempt in range(20):
			p = Layout.lake_to_world(Vector2(rng.randf_range(-30.0, -1.5), rng.randf_range(-20.0, 20.0)))
			bed = _sample_bed_y(p.x, p.y)
			if bed < -0.75 and p.distance_to(Vector2(-41, -23)) > 11.0:
				break
		if bed >= -0.75 or p.distance_to(Vector2(-41, -23)) <= 11.0:
			continue
		if patch_idx % 3 == 0:
			for k in range(3):
				var q := p + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
				var y := _sample_bed_y(q.x, q.y)
				var size := rng.randf_range(0.3, 0.9)
				_add_cyl(self, Vector3(q.x, y + size * 0.12, q.y), size * 0.55, size,
					size * 0.52, 7, stone, Vector3(0, rng.randf_range(0, 360), 0))
			continue
		var root := Node3D.new()
		root.position = Vector3(p.x, bed + 0.02, p.y)
		add_child(root)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for blade in range(9):
			var a := TAU * float(blade) / 9.0 + rng.randf_range(-0.2, 0.2)
			var dir := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a))
			var h := minf(-bed - 0.22, rng.randf_range(0.55, 1.35))
			for segment in range(3):
				var t0 := float(segment) / 3.0
				var t1 := float(segment + 1) / 3.0
				var c0 := dir * (0.08 + t0 * t0 * 0.42) + Vector3.UP * h * t0
				var c1 := dir * (0.08 + t1 * t1 * 0.42) + Vector3.UP * h * t1
				var w0 := 0.085 * (1.0 - t0)
				var w1 := 0.085 * (1.0 - t1)
				var a0 := c0 - side * w0
				var b0 := c0 + side * w0
				var a1 := c1 - side * w1
				var b1 := c1 + side * w1
				for v in [a0, b0, a1, b0, b1, a1, a1, b0, a0, a1, b1, b0]:
					st.add_vertex(v)
		st.generate_normals()
		var mesh := MeshInstance3D.new()
		mesh.mesh = st.commit()
		mesh.material_override = green if bed > -2.5 else deep_green
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh)
		_seaweeds.append({"node": root, "phase": float(patch_idx) * 0.85})
func _build_south_portal() -> void:
	var root: Node3D = Node3D.new()
	root.name = "SouthPassagePortal"
	root.position = south_portal_pos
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
		_nav_obstacles.append({"x": south_portal_pos.x + px, "z": south_portal_pos.z, "r": 1.55})

	# Broken lintel overhang on each pillar
	_add_box(root, Vector3(-2.1, 3.85, 0.0), Vector3(2.3, 0.55, 1.35), m_ruin, Vector3(0.0, 0.0, -7.0))
	_add_box(root, Vector3( 2.2, 3.80, 0.0), Vector3(2.1, 0.55, 1.35), m_ruin, Vector3(0.0, 0.0,  9.0))

static func _water_plane(parent: Node3D, material: ShaderMaterial, center: Vector3, size: Vector2, angle: float) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	mesh.subdivide_width = 16
	mesh.subdivide_depth = 28
	var sheet := MeshInstance3D.new()
	sheet.mesh = mesh
	sheet.material_override = material
	sheet.position = center
	sheet.rotation_degrees.x = angle
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sheet)

func _build_shelf_rocks() -> void:
	var stone := _make_mat(Color("c68c62"))
	stone.set_shader_parameter("strata_strength", 0.58)
	stone.set_shader_parameter("submerged_rock", true)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spot: Vector4 in OasisLandscape.SHELVES:
		var center := Layout.lake_to_world(Vector2(spot.x, spot.y))
		for i in range(3):
			var p := center + Vector2.from_angle(spot.x + i * 2.1) * spot.z * 0.66
			var bed := _sample_bed_y(p.x, p.y)
			if bed < -0.60:
				Rocks.sandstone(st, Vector3(p.x,bed-0.6,p.y), Vector3(1.65, -bed+0.10, 1.15), spot.x+i, Rocks.BENCH, spot.y+i)
	# Small outcrops only along the non-navigable shoreline.
	for z in [-18, -13, 5, 14, 21]:
		var x := -70.0
		while x < -30 and _sample_bed_y(x,z) > -0.10:
			x += 0.25
		if x >= -30:
			continue
		for i in range(3):
			Rocks.sandstone(st, Vector3(x-i*0.28,-0.77,z+i*.52), Vector3(.56,1.18+i*.14,.67), z+i, Rocks.BENCH, x+i)
		_nav_obstacles.append({"x":x,"z":z+0.5,"r":1.12})
	OasisLandscape._add_mesh(self, st, stone, "SunkenSandstone")

func _build_waterfall(waterfall_stream: AudioStream) -> void:
	var root: Node3D = Node3D.new()
	root.name = "NorthernWaterfall"
	root.position = waterfall_pos
	add_child(root)

	var m_cliff: ShaderMaterial = _make_mat(Color.WHITE, _tex_cliff, 0.16)
	m_cliff.set_shader_parameter("strata_strength", 0.72)
	var m_ruin: ShaderMaterial = _make_mat(Color.WHITE, _tex_ruin, 0.42)

	# Arenito erodido em terraços ao redor do canal antigo.
	OasisLandscape.rock_mass(root, Vector3(-4.5, -5.5, -2.2), Vector2(3.5, 3.6), 15.5, m_cliff, 0.7)
	OasisLandscape.rock_mass(root, Vector3(4.5, -5.5, -2.5), Vector2(3.6, 3.8), 16.2, m_cliff, 2.1)
	OasisLandscape.rock_mass(root, Vector3(0.0, -5.5, -5.0), Vector2(4.5, 3.0), 13.6, m_cliff, 1.4)
	OasisLandscape.rock_mass(root, Vector3(-6.3, -4.5, 0.3), Vector2(2.0, 2.0), 7.5, m_cliff, 3.3)
	OasisLandscape.rock_mass(root, Vector3(6.6, -4.5, 0.1), Vector2(2.1, 2.0), 8.0, m_cliff, 4.2)
	# O canal nasce num reservatório entre escarpas atrás da queda.
	OasisLandscape.rock_mass(root, Vector3(-6.0, -5.5, -10.0), Vector2(6.5, 9.0), 16.0, m_cliff, 1.1)
	OasisLandscape.rock_mass(root, Vector3(6.0, -5.5, -10.0), Vector2(6.5, 9.0), 15.8, m_cliff, 2.8)
	OasisLandscape.rock_mass(root, Vector3(0.0, -5.5, -19.0), Vector2(10.0, 6.0), 18.5, m_cliff, 4.8)
	# Basin floor below the waterline, framed by the existing sandstone.
	var stone := _make_mat(Color("bc7251"))
	stone.set_shader_parameter("strata_strength", 0.64)
	var rock_mesh := SurfaceTool.new()
	rock_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	Rocks.sandstone(rock_mesh, Vector3(0,-2,-5.2), Vector3(5.2,10.60,5.65), 0, Rocks.BENCH, 0.7)
	Rocks.sandstone(rock_mesh, Vector3(0,-2,-12.55), Vector3(6.2,20.15,6.35), 0, Rocks.WALL, 1.4)
	for side in [-1,1]:
		Rocks.sandstone(rock_mesh, Vector3(side*4.3,0,-8.7), Vector3(3.4,18.7+side,3.8), 0, Rocks.SPIRE, float(side))
	OasisLandscape._add_mesh(root, rock_mesh, stone, "ReservoirWalls")
	for side in [-1,1]:
		OasisLandscape.rock_mass(root, Vector3(side*3.30,-2,-4.55), Vector2(2.35,3.9), 12.0, m_cliff, side)
		OasisLandscape.rock_mass(root, Vector3(side*2.55,6,-10.6), Vector2(2.4,3.3), 13.5, m_cliff, side)
	var flow := ShaderMaterial.new()
	flow.shader = _waterfall_shader
	var pool := flow.duplicate() as ShaderMaterial
	pool.set_shader_parameter("pool", true)
	_water_plane(root, pool, Vector3(0,9.12,-4.75), Vector2(4.03,7.9), 0)
	_water_plane(root, pool, Vector3(0,18.62,-11.0), Vector2(2.95,5.8), 0)
	_water_plane(root, flow, Vector3(0,13.78,-7.64), Vector2(2.95,9.85), 83)
	_water_plane(root, flow, Vector3(0,4.35,-0.39), Vector2(4.05,9.6), 84)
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
	mm.albedo_color = Color(0.92, 0.98, 0.96, 0.23)
	mm.vertex_color_use_as_albedo = true
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0)])
	mist.color_ramp = fade
	sm.radial_segments = 8
	sm.rings = 4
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
	var spray := mist.duplicate() as CPUParticles3D
	spray.position = Vector3(0,9.15,-6.9)
	spray.amount = 24
	root.add_child(spray)

	if waterfall_stream != null:
		if "loop" in waterfall_stream:
			waterfall_stream.set("loop", true)
		var asp: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		asp.stream = waterfall_stream
		asp.volume_db = -9.0
		asp.max_distance = 28.0
		asp.autoplay = true
		root.add_child(asp)
		var upper := asp.duplicate() as AudioStreamPlayer3D
		upper.position = spray.position
		upper.volume_db = -17
		upper.pitch_scale = 1.12
		root.add_child(upper)

	_nav_obstacles.append({"x": waterfall_pos.x - 3.8, "z": waterfall_pos.z - 1.2, "r": 2.1})
	_nav_obstacles.append({"x": waterfall_pos.x + 3.8, "z": waterfall_pos.z - 1.2, "r": 2.1})

func _build_lever_and_golem(gear_stream: AudioStream, splash_stream: AudioStream) -> void:
	var m_ruin: ShaderMaterial = _make_mat(Color.WHITE, _tex_ruin, 0.44)
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))
	var m_steel: ShaderMaterial = _make_mat(Color(0.46, 0.50, 0.56))

	# Lever Stone Platform
	var lp: Node3D = Node3D.new()
	lp.name = "AncientLeverPedestal"
	lp.position = lever_pos
	lp.rotation_degrees.y = 35.0
	add_child(lp)
	var base_stone := _sandstone_relic()
	_add_cyl(lp, Vector3(0.0, -0.55, 0.0), 1.45, 1.85, 1.4, 8, base_stone)
	_add_box(lp, Vector3(0.0, 0.35, 0.0), Vector3(0.76, 0.62, 0.58), base_stone)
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

	_nav_obstacles.append({"x": lever_pos.x, "z": lever_pos.z, "r": 1.65})

	# Colossal Ancient Golem in the northwestern channel
	_golem_root = Node3D.new()
	_golem_root.name = "ColossalLagoonGolem"
	_golem_root.position = golem_pos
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
	_golem_splash.position = Vector3(golem_pos.x, 0.15, golem_pos.z)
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
	_golem_wave_ring.position = Vector3(golem_pos.x, 0.14, golem_pos.z)
	_golem_wave_ring.visible = false
	add_child(_golem_wave_ring)

	_golem_wave_mat2 = _golem_wave_mat.duplicate() as StandardMaterial3D
	_golem_wave_ring2 = MeshInstance3D.new()
	_golem_wave_ring2.mesh = wave_tm
	_golem_wave_ring2.material_override = _golem_wave_mat2
	_golem_wave_ring2.position = Vector3(golem_pos.x, 0.16, golem_pos.z)
	_golem_wave_ring2.visible = false
	add_child(_golem_wave_ring2)

	# 4 Pedras Condutoras de Energia ligando Alavanca ao Golem (Fase 2)
	_conduit_mats.clear()
	for ci in range(4):
		var ct: float = float(ci + 1) / 5.0
		var cp: Vector3 = lever_pos.lerp(Vector3(golem_pos.x, 0.08, golem_pos.z), ct)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.24, 0.56, 0.60)
		cmat.emission_enabled = true
		cmat.emission = Color(0.28, 0.96, 0.92)
		cmat.emission_energy_multiplier = 0.0
		_conduit_mats.append(cmat)
		_add_cyl(self, Vector3(cp.x, -0.05, cp.z), 0.34, 0.44, 0.45, 6, m_ruin)
		_add_box(self, Vector3(cp.x, 0.22, cp.z), Vector3(0.28, 0.12, 0.28), cmat, Vector3(0.0, float(ci) * 28.0, 0.0))

	# Fragmentos de rocha Voronoi arremessados na emersão (Fase 3)
	_golem_debris = CPUParticles3D.new()
	_golem_debris.position = Vector3(golem_pos.x, 0.35, golem_pos.z)
	_golem_debris.amount = 24
	_golem_debris.lifetime = 1.6
	_golem_debris.one_shot = true
	_golem_debris.explosiveness = 0.85
	_golem_debris.emitting = false
	var deb_m := BoxMesh.new(); deb_m.size = Vector3(0.28, 0.24, 0.22)
	var deb_mat := StandardMaterial3D.new(); deb_mat.albedo_color = Color(0.56, 0.60, 0.66)
	deb_m.material = deb_mat
	_golem_debris.mesh = deb_m
	_golem_debris.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_golem_debris.emission_box_extents = Vector3(1.5, 0.3, 1.4)
	_golem_debris.direction = Vector3(0.0, 1.0, 0.0)
	_golem_debris.spread = 48.0
	_golem_debris.initial_velocity_min = 3.2
	_golem_debris.initial_velocity_max = 6.2
	_golem_debris.gravity = Vector3(0.0, -9.8, 0.0)
	_golem_debris.angular_velocity_min = -4.0
	_golem_debris.angular_velocity_max = 4.0
	add_child(_golem_debris)

	# Relâmpago fractal breve acima do Golem (Fase 3)
	_golem_lightning = Node3D.new()
	_golem_lightning.position = Vector3(golem_pos.x, 3.2, golem_pos.z)
	_golem_lightning.visible = false
	add_child(_golem_lightning)
	_golem_bolt_mat = StandardMaterial3D.new()
	_golem_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_golem_bolt_mat.albedo_color = Color(0.62, 0.98, 1.0)
	_golem_bolt_mat.emission_enabled = true
	_golem_bolt_mat.emission = Color(0.45, 0.96, 1.0)
	_golem_bolt_mat.emission_energy_multiplier = 3.2
	_add_box(_golem_lightning, Vector3(-0.35, 3.2, 0.0), Vector3(0.12, 2.2, 0.12), _golem_bolt_mat, Vector3(0.0, 0.0, -18.0))
	_add_box(_golem_lightning, Vector3(0.22, 1.5, 0.15), Vector3(0.11, 2.0, 0.11), _golem_bolt_mat, Vector3(8.0, 0.0, 22.0))
	_add_box(_golem_lightning, Vector3(-0.15, -0.1, -0.05), Vector3(0.10, 1.8, 0.10), _golem_bolt_mat, Vector3(-6.0, 0.0, -14.0))

	_sfx_splash = AudioStreamPlayer3D.new()
	if splash_stream != null:
		_sfx_splash.stream = splash_stream
	_sfx_splash.volume_db = -3.0
	_sfx_splash.max_distance = 40.0
	_golem_root.add_child(_sfx_splash)

	_nav_obstacles.append({"x": golem_pos.x, "z": golem_pos.z, "r": 2.45})

func trigger_golem_awakening() -> bool:
	if golem_state != GolemState.SLEEPING:
		return false
	golem_state = GolemState.WAKING
	_golem_timer = 0.0
	_golem_bolt_step = 0
	if _sfx_gear != null:
		_sfx_gear.play()
	if _sfx_splash != null:
		_sfx_splash.play()
	if _golem_splash != null:
		_golem_splash.emitting = true
	if _golem_debris != null:
		_golem_debris.restart()
		_golem_debris.emitting = true
	if _golem_wave_ring != null:
		_golem_wave_ring.visible = false
		_golem_wave_ring.scale = Vector3.ONE
	if _golem_wave_ring2 != null:
		_golem_wave_ring2.visible = false
		_golem_wave_ring2.scale = Vector3.ONE
	emit_signal("cinematic_focus_requested", Vector3(golem_pos.x, 1.4, golem_pos.z), true)
	return true

func reset_golem() -> void:
	golem_state = GolemState.SLEEPING
	_golem_timer = 0.0
	_golem_bolt_step = 0
	if _lever_arm != null:
		_lever_arm.rotation_degrees.x = 34.0
	if _lever_rune_mat != null:
		_lever_rune_mat.emission_energy_multiplier = 0.0
	for cm_raw in _conduit_mats:
		var cm := cm_raw as StandardMaterial3D
		if cm != null:
			cm.emission_energy_multiplier = 0.0
	if _golem_eye_mat != null:
		_golem_eye_mat.emission_energy_multiplier = 0.0
	if _golem_root != null:
		_golem_root.position = golem_pos
	if _golem_head != null:
		_golem_head.rotation = Vector3.ZERO
	if _golem_arm_l != null and _golem_arm_r != null:
		_golem_arm_l.rotation = Vector3.ZERO
		_golem_arm_r.rotation = Vector3.ZERO
	if _golem_splash != null:
		_golem_splash.emitting = false
	if _golem_debris != null:
		_golem_debris.emitting = false
	if _golem_lightning != null:
		_golem_lightning.visible = false
	if _golem_wave_ring != null:
		_golem_wave_ring.visible = false
		_golem_wave_ring.scale = Vector3.ONE
	if _golem_wave_ring2 != null:
		_golem_wave_ring2.visible = false
		_golem_wave_ring2.scale = Vector3.ONE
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
		var pt: Vector2 = Layout.lake_to_world(coords[i])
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
		var q := Layout.lake_to_world(Vector2(float(d["x"]), float(d["z"])))
		var p: Vector3 = Vector3(q.x, 0.10, q.y)
		root.position = p
		add_child(root)

		var ring := Node3D.new()
		root.add_child(ring)
		var timber := _make_mat(Color(0.62, 0.38, 0.20), _tex_wood)
		_add_cyl(root, Vector3.ZERO, 0.29, 0.25, 0.16, 10, timber)
		_add_cyl(root, Vector3.UP * 0.075, 0.30, 0.30, 0.035, 10, m_ring)
		_add_cyl(ring, Vector3.UP * 0.13, 0.14, 0.19, 0.09, 8, m_ring)
		var crystal := StandardMaterial3D.new()
		crystal.albedo_color = Color(0.13, 0.57, 0.53)
		crystal.emission_enabled = true
		crystal.emission = Color(0.12, 0.78, 0.71)
		crystal.emission_energy_multiplier = 0.42
		_add_cyl(ring, Vector3.UP * 0.24, 0.10, 0.135, 0.15, 6, crystal)
		_add_cyl(ring, Vector3.UP * 0.37, 0.0, 0.10, 0.11, 6, crystal)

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
		var pt: Vector2 = Layout.lake_to_world(pad_coords[i])
		var pad: MeshInstance3D = _add_cyl(self, Vector3(pt.x, 0.09, pt.y), 0.36, 0.36, 0.04, 10, m_pad)
		if i % 3 == 0:
			_add_box(pad, Vector3(0.08, 0.05, 0.0), Vector3(0.14, 0.08, 0.14), m_flower, Vector3(0.0, 30.0, 0.0))
		_lilypads.append({"node": pad, "pos": Vector3(pt.x, 0.09, pt.y), "phase": float(i)})

	# Os cardumes ambientais são gerados por fishing_ecology.gd.
	var m_minnow: ShaderMaterial = _make_mat(Color(0.76, 0.88, 0.90))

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

	# Libélulas perto dos juncos / vitórias-régias
	var m_dfly := _make_mat(Color(0.28, 0.88, 0.82))
	var dfly_bases := [Vector3(1.2, 0.55, -3.8), Vector3(1.5, 0.58, 7.8), Vector3(-3.5, 0.54, 13.8), Vector3(-12.0, 0.55, 11.8)]
	for di in range(dfly_bases.size()):
		var df_root := Node3D.new()
		df_root.position = Layout.lake_point(dfly_bases[di])
		add_child(df_root)
		_add_box(df_root, Vector3.ZERO, Vector3(0.04, 0.04, 0.24), m_dfly)
		_add_box(df_root, Vector3(0.0, 0.03, 0.02), Vector3(0.26, 0.015, 0.07), _make_mat(Color(0.86, 0.96, 1.0)))
		_dragonflies.append({"node": df_root, "base": df_root.position, "phase": float(di) * 1.7})

	# Peixes saltadores ocasionais na superfície da lagoa
	var leap_centers := [Vector3(-7.2, 0.0, -2.5), Vector3(-13.8, 0.0, 5.2), Vector3(-5.0, 0.0, 8.6)]
	for li in range(leap_centers.size()):
		var center := Layout.lake_point(leap_centers[li])
		var body := SphereMesh.new()
		body.radius = 0.075
		body.height = 0.15
		var l_fish := MeshInstance3D.new()
		l_fish.mesh = body
		l_fish.scale = Vector3(0.8, 1.0, 2.8)
		l_fish.material_override = m_minnow
		l_fish.position = center
		add_child(l_fish)
		var tail := PrismMesh.new()
		tail.size = Vector3(0.05, 0.16, 0.10)
		var tail_node := MeshInstance3D.new()
		tail_node.mesh = tail
		tail_node.material_override = m_minnow
		tail_node.position.z = -0.075
		l_fish.add_child(tail_node)
		l_fish.visible = false
		_leaping_fish.append({"node": l_fish, "center": center, "timer": float(li) * 2.8, "period": 7.5 + float(li) * 1.8})

	# Vagalumes noturnos discretos perto da margem e do acampamento
	var ff_mat := StandardMaterial3D.new()
	ff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ff_mat.albedo_color = Color(0.82, 0.98, 0.42)
	ff_mat.emission_enabled = true
	ff_mat.emission = Color(0.76, 0.98, 0.38)
	ff_mat.emission_energy_multiplier = 2.0
	for fi in range(18):
		var fx: float = 3.2 + sin(float(fi) * 2.3) * 4.5
		var fz: float = -7.5 + float(fi) * 1.15
		var fy: float = 1.65 + cos(float(fi) * 1.9) * 0.45
		var f_mi := _add_box(self, Vector3(fx, fy, fz), Vector3(0.06, 0.06, 0.06), ff_mat)
		f_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f_mi.visible = false
		_fireflies.append({"node": f_mi, "base": Vector3(fx, fy, fz), "phase": float(fi) * 0.85})

	# Golem Voador Distante cruzando o horizonte do cânion
	_flying_golem = Node3D.new()
	_flying_golem.name = "DistantFlyingGolem"
	_flying_golem.position = Vector3(1, 29, -4)
	add_child(_flying_golem)
	var m_fg := _make_mat(Color(0.58, 0.62, 0.70), _tex_ruin, 0.35)
	var m_fg_core := StandardMaterial3D.new()
	m_fg_core.albedo_color = Color(0.28, 0.96, 0.92)
	m_fg_core.emission_enabled = true
	m_fg_core.emission = Color(0.28, 0.96, 0.92)
	m_fg_core.emission_energy_multiplier = 1.8
	_add_cyl(_flying_golem,Vector3.ZERO,.25,.66,2.4,7,m_fg,Vector3(-90,0,0))
	for side in [-1,1]:
		for j in 4:
			var p := Vector3(side*(.8+j*.76),.04*j*j,.23*j)
			_add_box(_flying_golem,p,Vector3(.91,.24-.035*j,1.42-.31*j),m_fg,Vector3(0,-side*15,side*j*6))
		_add_cyl(_flying_golem,Vector3(.63*side,.14,.93),.08,.28,1.5,6,m_fg,Vector3(59,0,-side*18))
	_add_box(_flying_golem, Vector3(0.0, -0.35, -0.4), Vector3(0.45, 0.45, 0.45), m_fg_core, Vector3(0.0, 0.0, 45.0))

	preload("res://scripts/world/static_details.gd").merge(_flying_golem)

func set_ambient_time(phase_idx: int) -> void:
	var night_or_dusk: bool = (phase_idx == 2 or phase_idx == 3)
	for ff_raw in _fireflies:
		var ff: Dictionary = ff_raw
		var fn := ff.get("node", null) as Node3D
		if fn != null:
			fn.visible = night_or_dusk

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
		node.position.y = 0.08 + wh - 0.012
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
		var base_p: Vector3 = f["pos"]
		node.position.y = 0.08 + float(_wave_fn.call(base_p.x, base_p.z, elapsed)) + 0.012
		node.rotation.y += delta * 0.22
		node.rotation.x = sin(elapsed * 1.7 + float(f["phase"])) * 0.08

	# Sequência de Despertar do Golem em 5 Fases
	if golem_state == GolemState.WAKING:
		_golem_timer += delta
		# Fase 1 (0.0-0.7s): Acionamento da Alavanca
		var lever_t: float = clampf(_golem_timer / 0.7, 0.0, 1.0)
		_lever_arm.rotation_degrees.x = lerpf(34.0, -34.0, lever_t)
		_lever_rune_mat.emission_energy_multiplier = lever_t * 2.2

		# Fase 2 (0.35-1.35s): Energia percorre pedras condutoras em sequência
		for ci in range(_conduit_mats.size()):
			var cmat := _conduit_mats[ci] as StandardMaterial3D
			if cmat != null:
				var c_start: float = 0.35 + float(ci) * 0.22
				cmat.emission_energy_multiplier = clampf((_golem_timer - c_start) / 0.25, 0.0, 1.0) * 2.4

		# Fase 3 (0.85-2.95s): Emersão do Golem, estilhaços, relâmpago fractal e 2 ondas expansivas
		var rise_t: float = smoothstep(0.85, 2.85, _golem_timer)
		_golem_root.position.y = lerpf(golem_pos.y, 0.52, rise_t)
		_golem_root.position.x = golem_pos.x + sin(_golem_timer * 28.0) * 0.06 * (1.0 - rise_t)

		if _golem_lightning != null:
			var bolt_on: bool = ((_golem_timer >= 1.15 and _golem_timer <= 1.28) or (_golem_timer >= 1.68 and _golem_timer <= 1.80) or (_golem_timer >= 2.18 and _golem_timer <= 2.30))
			_golem_lightning.visible = bolt_on
			if bolt_on:
				_golem_lightning.rotation.y = _golem_timer * 19.0

		if _golem_wave_ring != null and _golem_wave_mat != null:
			if _golem_timer >= 0.85 and _golem_timer <= 3.15:
				var wt: float = clampf((_golem_timer - 0.85) / 2.3, 0.0, 1.0)
				_golem_wave_ring.visible = true
				var ws: float = lerpf(1.0, 4.0, wt)
				_golem_wave_ring.scale = Vector3(ws, 1.0, ws)
				var alpha: float = (1.0 - wt) * 0.80
				_golem_wave_mat.albedo_color = Color(0.32, 0.96, 0.94, alpha)
				_golem_wave_mat.emission_energy_multiplier = 2.2 * (1.0 - wt * 0.7)
			else:
				_golem_wave_ring.visible = false

		if _golem_wave_ring2 != null and _golem_wave_mat2 != null:
			if _golem_timer >= 1.45 and _golem_timer <= 3.75:
				var wt2: float = clampf((_golem_timer - 1.45) / 2.3, 0.0, 1.0)
				_golem_wave_ring2.visible = true
				var ws2: float = lerpf(1.0, 4.6, wt2)
				_golem_wave_ring2.scale = Vector3(ws2, 1.0, ws2)
				_golem_wave_mat2.albedo_color = Color(0.45, 0.98, 0.98, (1.0 - wt2) * 0.65)
				_golem_wave_mat2.emission_energy_multiplier = 1.9 * (1.0 - wt2 * 0.7)
			else:
				_golem_wave_ring2.visible = false

		# Fase 4 (2.5-4.1s): Revelação (cabeça ergue, olhos acendem, braços assumem postura)
		var wake_t: float = smoothstep(2.5, 4.1, _golem_timer)
		_golem_eye_mat.emission_energy_multiplier = wake_t * 2.6
		_golem_head.rotation.x = lerpf(0.28, 0.0, wake_t)
		_golem_arm_l.rotation.z = lerpf(0.0, -0.22, wake_t)
		_golem_arm_r.rotation.z = lerpf(0.0, 0.22, wake_t)

		# Fase 5 (>= 4.3s): Estado ativo
		if _golem_timer >= 4.3:
			golem_state = GolemState.AWAKE
			_golem_splash.emitting = false
			if _golem_lightning != null:
				_golem_lightning.visible = false
			if _golem_wave_ring != null:
				_golem_wave_ring.visible = false
			if _golem_wave_ring2 != null:
				_golem_wave_ring2.visible = false
			emit_signal("cinematic_focus_requested", Vector3.ZERO, false)
			emit_signal("golem_awakened")
	elif golem_state == GolemState.AWAKE:
		_golem_root.position.y = 0.52 + sin(elapsed * 1.4) * 0.06
		_golem_eye_mat.emission_energy_multiplier = 2.2 + sin(elapsed * 3.0) * 0.35
		_golem_head.rotation.y = sin(elapsed * 0.55) * 0.16

	# Lilypads, minnows, dragonflies, leaping fish, fireflies, birds, and flying golem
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

	for df_raw in _dragonflies:
		var df: Dictionary = df_raw
		var dn := df["node"] as Node3D
		var bp: Vector3 = df["base"]
		var ph: float = float(df["phase"])
		dn.position = bp + Vector3(sin(elapsed * 2.1 + ph) * 0.85, sin(elapsed * 5.2 + ph) * 0.12, cos(elapsed * 1.7 + ph) * 0.85)
		dn.rotation.y = atan2(cos(elapsed * 2.1 + ph), -sin(elapsed * 1.7 + ph))

	for lf_raw in _leaping_fish:
		var lf: Dictionary = lf_raw
		var lfn := lf["node"] as Node3D
		var t_l: float = fmod(float(lf["timer"]) + delta, float(lf["period"]))
		lf["timer"] = t_l
		if t_l < 0.95:
			var u: float = t_l / 0.95
			var arc_y: float = sin(u * PI) * 1.15 - 0.12
			var lc: Vector3 = lf["center"]
			lfn.visible = true
			lfn.position = Vector3(lc.x + (u - 0.5) * 1.4, arc_y, lc.z)
			lfn.rotation.x = (0.5 - u) * 1.8
			lfn.rotation.y = PI * 0.5
		else:
			lfn.visible = false

	for ff_raw in _fireflies:
		var ff: Dictionary = ff_raw
		var ffn := ff["node"] as Node3D
		if ffn != null and ffn.visible:
			var fb: Vector3 = ff["base"]
			var ph: float = float(ff["phase"])
			ffn.position = fb + Vector3(sin(elapsed * 1.3 + ph) * 0.45, sin(elapsed * 2.2 + ph * 1.3) * 0.25, cos(elapsed * 1.1 + ph) * 0.45)

	for b_raw in _birds:
		var b: Dictionary = b_raw
		var ang: float = float(b["ang"]) + delta * 0.28
		b["ang"] = ang
		var rad: float = float(b["rad"])
		var bn: Node3D = b["node"] as Node3D
		bn.position = Vector3(-23.0 + cos(ang) * rad * 1.8, float(b["y"]) + sin(elapsed * 1.8) * 0.35, sin(ang) * rad * 1.8)
		bn.rotation.y = -ang
		for wing in [1, 2]:
			bn.get_child(wing).rotation.z = (1 if wing == 2 else -1) * (0.14 + 0.24*sin(elapsed*6.0 + rad)*maxf(0,sin(ang*3)))

	if _flying_golem != null:
		_flying_golem_ang += delta * 0.12
		var fg_r: float = 24.0
		_flying_golem.position = Vector3(-23.0 + cos(_flying_golem_ang) * fg_r, 29.0 + sin(elapsed * 0.8) * 1.4, -4.0 + sin(_flying_golem_ang) * fg_r)
		_flying_golem.rotation.y = PI - _flying_golem_ang
