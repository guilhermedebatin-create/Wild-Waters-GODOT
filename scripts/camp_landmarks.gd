extends Node3D
class_name CampLandmarks

const ARK_POS: Vector3 = Vector3(14.5, 1.32, -1.8)
const VESPER_POS: Vector3 = Vector3(6.6, 1.32, -0.4)
const BESTIARY_POS: Vector3 = Vector3(6.8, 1.32, 7.2)
const WINDMILL_POS: Vector3 = Vector3(14.8, 1.32, 9.8)
const SHIPYARD_POS: Vector3 = Vector3(5.6, 1.32, -5.6)

var _toon_shader: Shader
var _wc_paper_tex: Texture2D
var _wc_wash_tex: Texture2D
var _tex_wood: Texture2D
var _tex_stone: Texture2D
var _tex_shingles: Texture2D
var _tex_awning: Texture2D
var _tex_ruin: Texture2D

var _ark_head: Node3D
var _ark_arm_l: Node3D
var _ark_arm_r: Node3D
var _ark_gear: Node3D
var _vesper_head: Node3D
var _vesper_needle: Node3D
var _windmill_rotor: Node3D
var _bestiary_plaques: Array[MeshInstance3D] = []
var _bestiary_plaque_mats: Array[ShaderMaterial] = []
var _glow_mats: Array[StandardMaterial3D] = []
var _lantern_lights: Array[OmniLight3D] = []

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
	_toon_shader = toon_shader
	_tex_wood = tex_wood
	_tex_stone = tex_stone
	_tex_shingles = tex_shingles
	_tex_awning = tex_awning
	_tex_ruin = tex_ruin
	_wc_paper_tex = paper_tex
	_wc_wash_tex = wash_tex

	_build_ark_sanctuary(float(terrain_fn.call(ARK_POS.x, ARK_POS.z)))
	_build_vesper_post(float(terrain_fn.call(VESPER_POS.x, VESPER_POS.z)))
	_build_bestiary_gallery(float(terrain_fn.call(BESTIARY_POS.x, BESTIARY_POS.z)))
	_build_windmill(float(terrain_fn.call(WINDMILL_POS.x, WINDMILL_POS.z)))
	_build_shipyard(float(terrain_fn.call(SHIPYARD_POS.x, SHIPYARD_POS.z)))

func get_colliders() -> Array:
	return [
		{"type": "circle", "x": ARK_POS.x, "z": ARK_POS.z, "r": 1.65},
		{"type": "circle", "x": VESPER_POS.x + 0.35, "z": VESPER_POS.z, "r": 1.45},
		{"type": "circle", "x": BESTIARY_POS.x, "z": BESTIARY_POS.z, "r": 1.25},
		{"type": "circle", "x": WINDMILL_POS.x, "z": WINDMILL_POS.z, "r": 1.85},
		{"type": "circle", "x": SHIPYARD_POS.x, "z": SHIPYARD_POS.z, "r": 1.85},
	]

func set_phase_lighting(phase_idx: int) -> void:
	var k: float = 1.55 if phase_idx == 2 else (0.80 if phase_idx == 1 else 0.30)
	for lgt in _lantern_lights:
		lgt.light_energy = k

func update_animations(delta: float, elapsed: float, caught_species_count: int) -> void:
	if _windmill_rotor != null:
		_windmill_rotor.rotation.z -= delta * (0.85 + sin(elapsed * 0.4) * 0.15)
	if _vesper_needle != null:
		_vesper_needle.rotation.y = sin(elapsed * 1.4) * 0.25 + cos(elapsed * 0.5) * 0.15
	if _vesper_head != null:
		_vesper_head.rotation.y = sin(elapsed * 0.85) * 0.22
	if _ark_head != null:
		_ark_head.rotation.y = sin(elapsed * 0.7) * 0.28
		_ark_head.rotation.x = sin(elapsed * 1.6) * 0.05
	if _ark_arm_l != null and _ark_arm_r != null:
		_ark_arm_l.rotation.x = sin(elapsed * 1.3) * 0.08
		_ark_arm_r.rotation.x = -sin(elapsed * 1.3) * 0.08
	if _ark_gear != null:
		_ark_gear.rotation.z += delta * 1.1
	for gm in _glow_mats:
		gm.emission_energy_multiplier = 1.35 + sin(elapsed * 2.8) * 0.25

	# Light up bronze plaques on Bestiary rack based on discovered species count
	for i in range(_bestiary_plaque_mats.size()):
		var unlocked: bool = i < caught_species_count
		var pm: ShaderMaterial = _bestiary_plaque_mats[i]
		pm.set_shader_parameter("base_color", Color(0.92, 0.76, 0.36) if unlocked else Color(0.32, 0.30, 0.34))
		pm.set_shader_parameter("emissive_color", Color(0.96, 0.78, 0.28) if unlocked else Color.BLACK)
		pm.set_shader_parameter("emissive_strength", 0.35 if unlocked else 0.0)

func _make_mat(col: Color, tex: Texture2D = null, tri_scale: float = 0.52, lift: float = 0.60) -> ShaderMaterial:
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
		m.set_shader_parameter("base_color", col.lerp(Color.WHITE, lift) * 1.08)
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

func _add_glow_orb(parent: Node3D, p: Vector3, col: Color, add_light: bool = false) -> void:
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = col
	gm.emission_enabled = true
	gm.emission = col
	gm.emission_energy_multiplier = 1.6
	_glow_mats.append(gm)

	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = sm
	mi.position = p
	mi.material_override = gm
	parent.add_child(mi)

	if add_light:
		var lgt: OmniLight3D = OmniLight3D.new()
		lgt.position = p
		lgt.light_color = col
		lgt.omni_range = 5.5
		lgt.light_energy = 0.35
		parent.add_child(lgt)
		_lantern_lights.append(lgt)

func _build_ark_sanctuary(ground_y: float) -> void:
	var root: Node3D = Node3D.new()
	root.name = "ArkSanctuary"
	root.position = Vector3(ARK_POS.x, ground_y, ARK_POS.z)
	root.rotation_degrees.y = -75.0
	add_child(root)

	var m_stone: ShaderMaterial = _make_mat(Color(0.84, 0.72, 0.60), _tex_stone, 0.48, 0.65)
	var m_ruin: ShaderMaterial = _make_mat(Color.WHITE, _tex_ruin, 0.52, 0.90)
	var m_copper: ShaderMaterial = _make_mat(Color(0.56, 0.42, 0.30))
	var m_steel: ShaderMaterial = _make_mat(Color(0.46, 0.50, 0.56))
	var m_brass: ShaderMaterial = _make_mat(Color(0.86, 0.68, 0.30))
	var m_scarf: ShaderMaterial = _make_mat(Color(0.78, 0.24, 0.22))

	# Two-tier octagonal dais
	_add_cyl(root, Vector3(0.0, 0.04, 0.0), 1.35, 1.45, 0.08, 8, m_stone)
	_add_cyl(root, Vector3(0.0, 0.11, 0.0), 1.12, 1.22, 0.07, 8, m_ruin)

	# 4 corner rune pylons
	var corners: Array = [
		Vector2(-1.05, -1.05),
		Vector2( 1.05, -1.05),
		Vector2(-1.05,  1.05),
		Vector2( 1.05,  1.05),
	]
	for idx in range(corners.size()):
		var c: Vector2 = corners[idx]
		_add_box(root, Vector3(c.x, 0.25, c.y), Vector3(0.26, 0.50, 0.26), m_ruin)
		_add_box(root, Vector3(c.x, 0.52, c.y), Vector3(0.30, 0.06, 0.30), m_brass)
		if idx % 2 == 0:
			_add_glow_orb(root, Vector3(c.x, 0.62, c.y), Color(0.24, 0.95, 0.88), idx == 0)

	# Mission Ledger lectern beside ARK
	_add_box(root, Vector3(-1.15, 0.38, 0.42), Vector3(0.62, 0.72, 0.46), _make_mat(Color(0.66, 0.44, 0.26), _tex_wood, 0.55))
	_add_box(root, Vector3(-1.15, 0.76, 0.42), Vector3(0.70, 0.06, 0.54), _make_mat(Color(0.78, 0.58, 0.34), _tex_wood, 0.55))

	# ARK the Golem (Wild Arms mechanical companion)
	var golem: Node3D = Node3D.new()
	golem.name = "ArkGolemNPC"
	golem.position = Vector3(0.0, 0.15, 0.0)
	root.add_child(golem)

	_add_box(golem, Vector3(-0.22, 0.30, 0.0), Vector3(0.22, 0.58, 0.26), m_steel)
	_add_box(golem, Vector3( 0.22, 0.30, 0.0), Vector3(0.22, 0.58, 0.26), m_steel)
	_add_box(golem, Vector3(0.0, 0.92, 0.0), Vector3(0.76, 0.72, 0.48), m_copper)
	_add_box(golem, Vector3(0.0, 1.05, 0.25), Vector3(0.46, 0.32, 0.08), m_brass)
	_add_glow_orb(golem, Vector3(0.0, 1.04, 0.30), Color(0.22, 0.96, 0.90), false)
	# Scarf around collar
	_add_box(golem, Vector3(0.0, 1.30, 0.0), Vector3(0.58, 0.12, 0.44), m_scarf)

	# Back spinning gear
	_ark_gear = Node3D.new()
	_ark_gear.position = Vector3(0.0, 1.02, -0.30)
	golem.add_child(_ark_gear)
	_add_cyl(_ark_gear, Vector3.ZERO, 0.26, 0.26, 0.08, 8, m_brass, Vector3(90.0, 0.0, 0.0))
	_add_box(_ark_gear, Vector3.ZERO, Vector3(0.64, 0.10, 0.06), m_steel)
	_add_box(_ark_gear, Vector3.ZERO, Vector3(0.10, 0.64, 0.06), m_steel)

	# Head + glowing visor eyes
	_ark_head = Node3D.new()
	_ark_head.position = Vector3(0.0, 1.54, 0.0)
	golem.add_child(_ark_head)
	_add_box(_ark_head, Vector3.ZERO, Vector3(0.42, 0.36, 0.38), m_steel)
	_add_box(_ark_head, Vector3(0.0, 0.22, 0.0), Vector3(0.10, 0.16, 0.10), m_brass)
	_add_glow_orb(_ark_head, Vector3(-0.10, 0.03, 0.20), Color(0.32, 0.98, 0.92), false)
	_add_glow_orb(_ark_head, Vector3( 0.10, 0.03, 0.20), Color(0.32, 0.98, 0.92), false)

	# Arms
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

func _build_vesper_post(ground_y: float) -> void:
	var root: Node3D = Node3D.new()
	root.name = "VesperCartographyPost"
	root.position = Vector3(VESPER_POS.x, ground_y, VESPER_POS.z)
	root.rotation_degrees.y = -18.0
	add_child(root)

	var m_stone: ShaderMaterial = _make_mat(Color(0.84, 0.72, 0.60), _tex_stone, 0.50, 0.68)
	var m_wood: ShaderMaterial = _make_mat(Color(0.66, 0.44, 0.26), _tex_wood, 0.55)
	var m_awning: ShaderMaterial = _make_mat(Color.WHITE, _tex_awning, 0.48, 0.92)
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))
	var m_parchment: ShaderMaterial = _make_mat(Color(0.95, 0.89, 0.74))

	# Sandstone pad
	_add_box(root, Vector3(0.20, 0.02, 0.0), Vector3(2.35, 0.05, 2.15), m_stone)

	# 4 canopy posts + striped fabric roof
	for px in [-0.75, 0.95]:
		for pz in [-0.85, 0.85]:
			_add_box(root, Vector3(px, 0.96, pz), Vector3(0.11, 1.88, 0.11), m_wood)
	_add_box(root, Vector3(0.10, 1.92, 0.0), Vector3(2.05, 0.08, 2.05), m_awning, Vector3(0.0, 0.0, -6.0))

	# Slanted map drafting table + parchment
	_add_box(root, Vector3(0.25, 0.42, 0.0), Vector3(0.68, 0.82, 0.88), m_wood)
	_add_box(root, Vector3(0.25, 0.86, 0.0), Vector3(0.84, 0.07, 1.02), m_wood, Vector3(0.0, 0.0, 10.0))
	_add_box(root, Vector3(0.23, 0.91, 0.0), Vector3(0.62, 0.03, 0.78), m_parchment, Vector3(0.0, 0.0, 10.0))

	# Compass pedestal & rotating needle
	_add_box(root, Vector3(-0.35, 0.46, -0.58), Vector3(0.24, 0.88, 0.24), m_wood)
	_add_cyl(root, Vector3(-0.35, 0.93, -0.58), 0.18, 0.18, 0.06, 8, m_brass)
	_vesper_needle = Node3D.new()
	_vesper_needle.position = Vector3(-0.35, 0.97, -0.58)
	root.add_child(_vesper_needle)
	_add_box(_vesper_needle, Vector3.ZERO, Vector3(0.04, 0.03, 0.26), _make_mat(Color(0.88, 0.26, 0.20)))

	# Scroll rack
	_add_box(root, Vector3(0.82, 0.62, 0.48), Vector3(0.30, 1.20, 0.56), m_wood)
	for sy in [0.42, 0.75, 1.05]:
		_add_cyl(root, Vector3(0.82, sy, 0.48), 0.055, 0.055, 0.48, 8, m_parchment, Vector3(90.0, 0.0, 0.0))

	_add_glow_orb(root, Vector3(-0.68, 1.65, 0.78), Color(1.0, 0.78, 0.34), true)

	# Vesper Cartographer NPC
	var npc: Node3D = Node3D.new()
	npc.position = Vector3(-0.32, 0.05, 0.35)
	npc.rotation_degrees.y = -55.0
	root.add_child(npc)
	var m_coat: ShaderMaterial = _make_mat(Color(0.24, 0.46, 0.52))
	var m_skin: ShaderMaterial = _make_mat(Color(0.92, 0.76, 0.62))
	var m_hat: ShaderMaterial = _make_mat(Color(0.36, 0.24, 0.16))
	_add_box(npc, Vector3(0.0, 0.34, 0.0), Vector3(0.34, 0.62, 0.22), _make_mat(Color(0.28, 0.22, 0.18)))
	_add_box(npc, Vector3(0.0, 0.90, 0.0), Vector3(0.44, 0.54, 0.26), m_coat)
	_vesper_head = Node3D.new()
	_vesper_head.position = Vector3(0.0, 1.32, 0.0)
	npc.add_child(_vesper_head)
	_add_cyl(_vesper_head, Vector3.ZERO, 0.16, 0.16, 0.28, 10, m_skin)
	_add_cyl(_vesper_head, Vector3(0.0, 0.14, 0.0), 0.32, 0.32, 0.04, 12, m_hat)
	_add_cyl(_vesper_head, Vector3(0.0, 0.22, 0.0), 0.15, 0.19, 0.16, 10, m_hat)

func _build_bestiary_gallery(ground_y: float) -> void:
	var root: Node3D = Node3D.new()
	root.name = "BestiaryPavilion"
	root.position = Vector3(BESTIARY_POS.x, ground_y, BESTIARY_POS.z)
	root.rotation_degrees.y = 32.0
	add_child(root)

	var m_wood: ShaderMaterial = _make_mat(Color(0.64, 0.42, 0.24), _tex_wood, 0.58)
	var m_roof: ShaderMaterial = _make_mat(Color(0.76, 0.34, 0.26), _tex_shingles, 0.60)
	var m_brass: ShaderMaterial = _make_mat(Color(0.86, 0.68, 0.30))

	# Stone & timber display board
	_add_box(root, Vector3(0.0, 0.04, 0.0), Vector3(2.15, 0.08, 0.90), _make_mat(Color(0.80, 0.68, 0.56), _tex_stone, 0.50))
	_add_box(root, Vector3(-0.88, 1.05, 0.0), Vector3(0.16, 2.02, 0.16), m_wood)
	_add_box(root, Vector3( 0.88, 1.05, 0.0), Vector3(0.16, 2.02, 0.16), m_wood)
	_add_box(root, Vector3(0.0, 1.18, 0.0), Vector3(1.66, 1.15, 0.12), m_wood)
	_add_box(root, Vector3(0.0, 2.12, 0.0), Vector3(2.25, 0.16, 0.72), m_roof, Vector3(12.0, 0.0, 0.0))
	_add_box(root, Vector3(0.0, 1.82, 0.08), Vector3(1.30, 0.22, 0.06), m_brass)

	# 4 trophy silhouette plaques (light up gold as species are discovered)
	_bestiary_plaques.clear()
	_bestiary_plaque_mats.clear()
	for i in range(4):
		var px: float = -0.54 + float(i) * 0.36
		var pm: ShaderMaterial = _make_mat(Color(0.32, 0.30, 0.34))
		var pl: MeshInstance3D = _add_box(root, Vector3(px, 1.16, 0.08), Vector3(0.26, 0.42, 0.05), pm)
		_bestiary_plaques.append(pl)
		_bestiary_plaque_mats.append(pm)

	_add_glow_orb(root, Vector3(0.0, 1.98, 0.32), Color(1.0, 0.80, 0.38), true)

func _build_windmill(ground_y: float) -> void:
	var root: Node3D = Node3D.new()
	root.name = "WesternWindmill"
	root.position = Vector3(WINDMILL_POS.x, ground_y, WINDMILL_POS.z)
	root.rotation_degrees.y = -48.0
	add_child(root)

	var m_stone: ShaderMaterial = _make_mat(Color(0.84, 0.72, 0.60), _tex_stone, 0.48, 0.72)
	var m_wood: ShaderMaterial = _make_mat(Color(0.68, 0.46, 0.26), _tex_wood, 0.56, 0.55)
	var m_beam: ShaderMaterial = _make_mat(Color(0.46, 0.28, 0.18), _tex_wood, 0.58, 0.40)
	var m_roof: ShaderMaterial = _make_mat(Color(0.74, 0.32, 0.28), _tex_shingles, 0.60, 0.68)
	var m_metal: ShaderMaterial = _make_mat(Color(0.46, 0.48, 0.54))
	var m_brass: ShaderMaterial = _make_mat(Color(0.84, 0.66, 0.28))
	var m_sail: ShaderMaterial = _make_mat(Color(0.95, 0.91, 0.80))

	# Base de alvenaria escalonada encaixada no terreno
	_add_cyl(root, Vector3(0.0, 0.22, 0.0), 1.48, 1.76, 0.76, 8, m_stone)
	_add_box(root, Vector3(0.0, 0.66, 0.0), Vector3(1.96, 0.38, 1.96), m_stone)
	# Torre estrutural afunilada com diagonais visíveis
	for sx in [-0.72, 0.72]:
		for sz in [-0.72, 0.72]:
			var tilt_x: float = -7.0 if sz < 0.0 else 7.0
			var tilt_z: float = 7.0 if sx < 0.0 else -7.0
			_add_box(root, Vector3(sx * 0.86, 2.35, sz * 0.86), Vector3(0.18, 3.05, 0.18), m_beam, Vector3(tilt_x, 0.0, tilt_z))
	# Vigas horizontais e contraventamentos em X
	_add_box(root, Vector3(0.0, 1.78, 0.0), Vector3(1.52, 0.12, 1.52), m_wood)
	_add_box(root, Vector3(0.0, 2.78, 0.0), Vector3(1.26, 0.12, 1.26), m_wood)
	for fz in [-0.66, 0.66]:
		_add_box(root, Vector3(0.0, 2.28, fz), Vector3(1.38, 0.08, 0.07), m_beam, Vector3(0.0, 0.0, 36.0))
		_add_box(root, Vector3(0.0, 2.28, fz), Vector3(1.38, 0.08, 0.07), m_beam, Vector3(0.0, 0.0, -36.0))
	# Cabine superior e telhado em duas águas + grimpa de latão
	_add_box(root, Vector3(0.0, 3.72, 0.0), Vector3(1.22, 1.02, 1.22), m_wood)
	_add_box(root, Vector3(-0.42, 4.38, 0.0), Vector3(0.92, 0.14, 1.48), m_roof, Vector3(0.0, 0.0, 28.0))
	_add_box(root, Vector3( 0.42, 4.38, 0.0), Vector3(0.92, 0.14, 1.48), m_roof, Vector3(0.0, 0.0, -28.0))
	_add_box(root, Vector3(0.0, 4.62, 0.0), Vector3(0.16, 0.12, 1.52), m_beam)
	_add_cyl(root, Vector3(0.0, 4.82, -0.35), 0.04, 0.05, 0.36, 8, m_brass)

	# Eixo principal e lanterna discreta
	_add_box(root, Vector3(0.0, 3.82, 0.68), Vector3(0.24, 0.24, 0.52), m_metal)
	_add_cyl(root, Vector3(0.0, 3.82, 0.66), 0.26, 0.26, 0.16, 10, m_brass, Vector3(90.0, 0.0, 0.0))
	_add_glow_orb(root, Vector3(0.0, 3.50, -0.64), Color(1.0, 0.84, 0.46), false)

	# Rotor de 4 pás amplas e proporcionais (leitura marcante à distância)
	_windmill_rotor = Node3D.new()
	_windmill_rotor.position = Vector3(0.0, 3.82, 0.94)
	root.add_child(_windmill_rotor)
	_add_cyl(_windmill_rotor, Vector3.ZERO, 0.26, 0.26, 0.26, 10, m_metal, Vector3(90.0, 0.0, 0.0))
	_add_cyl(_windmill_rotor, Vector3(0.0, 0.0, 0.14), 0.16, 0.20, 0.10, 10, m_brass, Vector3(90.0, 0.0, 0.0))

	for i in range(4):
		var arm: Node3D = Node3D.new()
		arm.rotation_degrees.z = float(i) * 90.0
		_windmill_rotor.add_child(arm)
		_add_box(arm, Vector3(0.0, 1.38, 0.0), Vector3(0.12, 2.72, 0.09), m_beam)
		_add_box(arm, Vector3(0.30, 1.62, 0.02), Vector3(0.52, 1.92, 0.03), m_sail)
		_add_box(arm, Vector3(0.56, 1.62, 0.0), Vector3(0.06, 1.96, 0.06), m_wood)
		for ry in [0.95, 1.40, 1.85, 2.30]:
			_add_box(arm, Vector3(0.30, ry, 0.01), Vector3(0.54, 0.05, 0.05), m_beam)

func _build_shipyard(ground_y: float) -> void:
	var root: Node3D = Node3D.new()
	root.name = "CanyonShipyard"
	root.position = Vector3(SHIPYARD_POS.x, ground_y, SHIPYARD_POS.z)
	root.rotation_degrees.y = 58.0
	add_child(root)

	var m_wood: ShaderMaterial = _make_mat(Color(0.64, 0.42, 0.24), _tex_wood, 0.56)
	var m_metal: ShaderMaterial = _make_mat(Color(0.48, 0.52, 0.58))
	var m_bp: ShaderMaterial = _make_mat(Color(0.18, 0.44, 0.72))

	# Drydock cradle timbers + drafting bench + blueprint
	_add_box(root, Vector3(0.0, 0.06, 0.0), Vector3(2.45, 0.12, 1.65), m_wood)
	_add_box(root, Vector3(-0.65, 0.26, 0.0), Vector3(0.22, 0.34, 1.25), m_wood)
	_add_box(root, Vector3( 0.65, 0.26, 0.0), Vector3(0.22, 0.34, 1.25), m_wood)
	# Keel beam under construction
	_add_box(root, Vector3(0.0, 0.42, 0.0), Vector3(1.85, 0.18, 0.22), _make_mat(Color(0.74, 0.50, 0.28), _tex_wood, 0.58))
	# Blueprint drafting table
	_add_box(root, Vector3(0.0, 0.52, 1.02), Vector3(1.05, 0.76, 0.54), m_wood)
	_add_box(root, Vector3(0.0, 0.92, 1.02), Vector3(0.84, 0.04, 0.42), m_bp)
	# Shipyard crane lamp post
	_add_box(root, Vector3(-1.05, 1.02, 0.72), Vector3(0.12, 1.92, 0.12), m_metal)
	_add_box(root, Vector3(-0.82, 1.94, 0.72), Vector3(0.54, 0.08, 0.10), m_metal)
	_add_glow_orb(root, Vector3(-0.60, 1.82, 0.72), Color(1.0, 0.80, 0.38), true)
