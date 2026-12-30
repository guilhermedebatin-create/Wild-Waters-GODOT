extends Node3D
class_name PlayerController

signal step_sfx_requested(on_wood: bool)

var pos: Vector3 = Vector3(4.3, 1.32, 3.5)
var yaw: float = -PI * 0.5
@export var walk_speed: float = 5.4
@export var sprint_speed: float = 8.0
@export var acceleration: float = 28.0
@export var braking: float = 38.0
@export var turn_response: float = 12.0

var is_on_boat: bool = false
var is_fishing_equipped: bool = false
var rod_cast_anim: float = 0.0
var is_reeling_anim: bool = false
var rod_tilt: float = 0.0

var body_root: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var rod_pivot: Node3D
var rod_tip: Marker3D

var _back_rod_pivot: Node3D
var _scarf_tail_1: Node3D
var _scarf_tail_2: Node3D
var _coat_flap_l: Node3D
var _coat_flap_r: Node3D
var _coat_flap_back: Node3D
var _hat_pivot: Node3D
var _left_knee: Node3D
var _right_knee: Node3D
var _left_ankle: Node3D
var _right_ankle: Node3D
var _left_elbow: Node3D
var _right_elbow: Node3D
var _head_pivot: Node3D
var _eye_l: MeshInstance3D
var _eye_r: MeshInstance3D
var _blink_timer: float = 2.6

var _stride_phase: float = 0.0
var _velocity: Vector3 = Vector3.ZERO
var _gait_weight: float = 0.0
var _step_distance: float = 0.0
var _breath_phase: float = 0.0
var _terrain_fn: Callable
var _pier_node: Node3D
var _colliders: Array = [] # Array of Dictionaries {type: "circle"/"box"/"obb", ...}

func setup(terrain_fn: Callable, toon_shader: Shader) -> void:
	_terrain_fn = terrain_fn
	_build_rig(toon_shader)
	pos.y = float(_terrain_fn.call(pos.x, pos.z))
	position = pos
	rotation.y = yaw

func set_pier_node(pier_node: Node3D) -> void:
	_pier_node = pier_node

func set_colliders(cols: Array) -> void:
	_colliders = cols

func set_rod_equipped(equipped: bool) -> void:
	is_fishing_equipped = equipped
	if rod_pivot != null:
		rod_pivot.visible = equipped
	if _back_rod_pivot != null:
		_back_rod_pivot.visible = not equipped

func _make_mat(toon_shader: Shader, col: Color, hatch: float = 0.16) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = toon_shader
	m.set_shader_parameter("base_color", col)
	m.set_shader_parameter("use_texture", false)
	m.set_shader_parameter("use_triplanar", false)
	m.set_shader_parameter("shadow_tint", Color(0.26, 0.22, 0.44, 1.0))
	m.set_shader_parameter("hatch_strength", hatch)
	m.set_shader_parameter("rim_strength", 0.24)
	m.set_shader_parameter("watercolor_wash_strength", 0.16)
	m.set_shader_parameter("pigment_edge_strength", 0.16)
	return m

func _add_part(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = p
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _joint(parent: Node3D, p: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = p
	parent.add_child(joint)
	return joint

func _oval(parent: Node3D, mat: Material, p: Vector3, radii: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	var part := _add_part(parent, mesh, mat, p, rot)
	part.scale = radii
	return part

func _taper(parent: Node3D, mat: Material, p: Vector3, top: float, bottom: float, height: float, depth: float = 1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	var part := _add_part(parent, mesh, mat, p)
	part.scale.z = depth
	return part

func _build_rig(toon_shader: Shader) -> void:
	body_root = Node3D.new()
	add_child(body_root)

	# Paleta exata do herói Wild Waters (textures.js): sobretudo azul-royal + barra dourada + cachecol carmesim + cabelo ruivo
	var mat_coat_dark: ShaderMaterial = _make_mat(toon_shader, Color(0.13, 0.25, 0.43), 0.18)
	var mat_coat_mid: ShaderMaterial = _make_mat(toon_shader, Color(0.18, 0.34, 0.56), 0.16)
	var mat_shirt: ShaderMaterial = _make_mat(toon_shader, Color(0.95, 0.91, 0.84), 0.08)
	var mat_pants: ShaderMaterial = _make_mat(toon_shader, Color(0.15, 0.21, 0.31), 0.18)
	var mat_boot: ShaderMaterial = _make_mat(toon_shader, Color(0.39, 0.19, 0.10), 0.18)
	var mat_boot_cuff: ShaderMaterial = _make_mat(toon_shader, Color(0.50, 0.26, 0.14), 0.14)
	var mat_sole: ShaderMaterial = _make_mat(toon_shader, Color(0.17, 0.08, 0.04), 0.20)
	var mat_strap: ShaderMaterial = _make_mat(toon_shader, Color(0.45, 0.21, 0.08), 0.14)
	var mat_glove: ShaderMaterial = _make_mat(toon_shader, Color(0.28, 0.11, 0.03), 0.14)
	var mat_skin: ShaderMaterial = _make_mat(toon_shader, Color(0.95, 0.77, 0.62), 0.04)
	var mat_hair: ShaderMaterial = _make_mat(toon_shader, Color(0.84, 0.45, 0.14), 0.10)
	var mat_hair_dark: ShaderMaterial = _make_mat(toon_shader, Color(0.70, 0.32, 0.10), 0.14)
	var mat_eye: ShaderMaterial = _make_mat(toon_shader, Color(0.12, 0.11, 0.30), 0.0)
	var mat_white: ShaderMaterial = _make_mat(toon_shader, Color(1.0, 1.0, 1.0), 0.0)
	var mat_scarf: ShaderMaterial = _make_mat(toon_shader, Color(0.86, 0.16, 0.16), 0.12)
	var mat_scarf_hi: ShaderMaterial = _make_mat(toon_shader, Color(0.94, 0.28, 0.24), 0.08)
	var mat_hat_brim: ShaderMaterial = _make_mat(toon_shader, Color(0.40, 0.20, 0.10), 0.16)
	var mat_hat_crown: ShaderMaterial = _make_mat(toon_shader, Color(0.30, 0.14, 0.07), 0.18)
	var mat_gold: ShaderMaterial = _make_mat(toon_shader, Color(0.95, 0.77, 0.12), 0.06)
	var mat_rod_wood: ShaderMaterial = _make_mat(toon_shader, Color(0.62, 0.38, 0.18), 0.12)

	# Quadris, joelhos e tornozelos independentes.
	left_leg = _joint(body_root, Vector3(-0.105, 0.64, 0.0))
	right_leg = _joint(body_root, Vector3(0.105, 0.64, 0.0))
	_left_knee = _joint(left_leg, Vector3(0.0, -0.31, 0.0))
	_right_knee = _joint(right_leg, Vector3(0.0, -0.31, 0.0))
	_left_ankle = _joint(_left_knee, Vector3(0.0, -0.25, 0.0))
	_right_ankle = _joint(_right_knee, Vector3(0.0, -0.25, 0.0))
	for hip in [left_leg, right_leg]:
		_taper(hip, mat_pants, Vector3(0.0, -0.15, 0.0), 0.083, 0.062, 0.30, 1.08)
	for knee in [_left_knee, _right_knee]:
		_oval(knee, mat_pants, Vector3.ZERO, Vector3(0.062, 0.064, 0.064))
		_taper(knee, mat_boot, Vector3(0.0, -0.13, 0.0), 0.073, 0.056, 0.24, 1.10)
		_taper(knee, mat_boot_cuff, Vector3(0.0, -0.035, 0.0), 0.081, 0.080, 0.065, 1.10)
	for ankle in [_left_ankle, _right_ankle]:
		_oval(ankle, mat_boot, Vector3(0.0, 0.0, 0.055), Vector3(0.073, 0.060, 0.145))
		_oval(ankle, mat_sole, Vector3(0.0, -0.046, 0.055), Vector3(0.075, 0.020, 0.145))
		_oval(ankle, mat_gold, Vector3(0.0, 0.005, -0.065), Vector3(0.074, 0.022, 0.035))

	# Tronco: camisa creme interna + colete/sobretudo azul-royal aberto + alça diagonal + cinto com fivela dourada
	_taper(body_root, mat_coat_mid, Vector3(0.0, 0.94, 0.0), 0.235, 0.168, 0.50, 0.62)
	_oval(body_root, mat_shirt, Vector3(0.0, 0.98, 0.095), Vector3(0.078, 0.235, 0.058))

	# Alça diagonal de couro no peito/costas com fivela dourada
	var strap_front_m: BoxMesh = BoxMesh.new()
	strap_front_m.size = Vector3(0.46, 0.065, 0.275)
	_add_part(body_root, strap_front_m, mat_strap, Vector3(0.0, 0.95, 0.0), Vector3(0.0, 0.0, -0.56))
	var chest_buckle_m: BoxMesh = BoxMesh.new()
	chest_buckle_m.size = Vector3(0.08, 0.08, 0.04)
	_add_part(body_root, chest_buckle_m, mat_gold, Vector3(0.0, 0.95, 0.135))

	# Cinto e fivela grande dourada na cintura
	var belt_mesh: BoxMesh = BoxMesh.new()
	belt_mesh.size = Vector3(0.465, 0.08, 0.275)
	_add_part(body_root, belt_mesh, mat_strap, Vector3(0.0, 0.70, 0.0))
	var buckle_mesh: BoxMesh = BoxMesh.new()
	buckle_mesh.size = Vector3(0.115, 0.09, 0.045)
	_add_part(body_root, buckle_mesh, mat_gold, Vector3(0.0, 0.70, 0.142))

	# Abas inferiores abertas do sobretudo com barra dourada (#eab308)
	var side_flap_m: BoxMesh = BoxMesh.new()
	side_flap_m.size = Vector3(0.06, 0.30, 0.22)
	var side_trim_m: BoxMesh = BoxMesh.new()
	side_trim_m.size = Vector3(0.066, 0.055, 0.228)

	_coat_flap_l = Node3D.new()
	_coat_flap_l.position = Vector3(-0.22, 0.68, 0.0)
	body_root.add_child(_coat_flap_l)
	_add_part(_coat_flap_l, side_flap_m, mat_coat_dark, Vector3(0.0, -0.14, 0.0), Vector3(0.0, 0.0, -0.10))
	_add_part(_coat_flap_l, side_trim_m, mat_gold, Vector3(-0.012, -0.27, 0.0), Vector3(0.0, 0.0, -0.10))

	_coat_flap_r = Node3D.new()
	_coat_flap_r.position = Vector3(0.22, 0.68, 0.0)
	body_root.add_child(_coat_flap_r)
	_add_part(_coat_flap_r, side_flap_m, mat_coat_dark, Vector3(0.0, -0.14, 0.0), Vector3(0.0, 0.0, 0.10))
	_add_part(_coat_flap_r, side_trim_m, mat_gold, Vector3(0.012, -0.27, 0.0), Vector3(0.0, 0.0, 0.10))

	_coat_flap_back = Node3D.new()
	_coat_flap_back.position = Vector3(0.0, 0.68, -0.13)
	body_root.add_child(_coat_flap_back)
	var back_wing_m: BoxMesh = BoxMesh.new()
	back_wing_m.size = Vector3(0.19, 0.31, 0.06)
	var back_trim_m: BoxMesh = BoxMesh.new()
	back_trim_m.size = Vector3(0.196, 0.055, 0.068)
	_add_part(_coat_flap_back, back_wing_m, mat_coat_dark, Vector3(-0.11, -0.15, -0.02), Vector3(0.12, 0.0, 0.0))
	_add_part(_coat_flap_back, back_trim_m, mat_gold, Vector3(-0.11, -0.28, -0.035), Vector3(0.12, 0.0, 0.0))
	_add_part(_coat_flap_back, back_wing_m, mat_coat_dark, Vector3( 0.11, -0.15, -0.02), Vector3(0.12, 0.0, 0.0))
	_add_part(_coat_flap_back, back_trim_m, mat_gold, Vector3( 0.11, -0.28, -0.035), Vector3(0.12, 0.0, 0.0))

	# Gola do Cachecol Carmesim + Cauda Dinâmica de 2 segmentos esvoaçante atrás
	var scarf_mesh: CylinderMesh = CylinderMesh.new()
	scarf_mesh.top_radius = 0.18
	scarf_mesh.bottom_radius = 0.23
	scarf_mesh.height = 0.12
	scarf_mesh.radial_segments = 14
	_add_part(body_root, scarf_mesh, mat_scarf, Vector3(0.0, 1.21, 0.0))
	var knot_m: BoxMesh = BoxMesh.new()
	knot_m.size = Vector3(0.16, 0.11, 0.09)
	_add_part(body_root, knot_m, mat_scarf_hi, Vector3(0.05, 1.19, -0.16))

	_scarf_tail_1 = Node3D.new()
	_scarf_tail_1.position = Vector3(0.06, 1.20, -0.18)
	body_root.add_child(_scarf_tail_1)
	var tail1_m: BoxMesh = BoxMesh.new()
	tail1_m.size = Vector3(0.14, 0.055, 0.36)
	_add_part(_scarf_tail_1, tail1_m, mat_scarf, Vector3(0.0, -0.03, -0.17), Vector3(0.18, 0.0, 0.0))

	_scarf_tail_2 = Node3D.new()
	_scarf_tail_2.position = Vector3(0.0, -0.06, -0.34)
	_scarf_tail_1.add_child(_scarf_tail_2)
	var tail2_m: BoxMesh = BoxMesh.new()
	tail2_m.size = Vector3(0.12, 0.045, 0.34)
	_add_part(_scarf_tail_2, tail2_m, mat_scarf_hi, Vector3(0.0, -0.02, -0.16), Vector3(0.12, 0.0, 0.0))

	# Cabeça, Olhos Expressivos Anime & Cabelo Ruivo-Cobre Wild Arms
	_head_pivot = _joint(body_root, Vector3(0.0, 1.23, 0.0))
	var head_space := _joint(_head_pivot, Vector3(0.0, -1.23, 0.0))
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.17
	head_mesh.height = 0.34
	head_mesh.radial_segments = 14
	head_mesh.rings = 8
	_add_part(head_space, head_mesh, mat_skin, Vector3(0.0, 1.39, 0.0))

	# Olhos (+Z é frente do rosto)
	var eye_scl_m: BoxMesh = BoxMesh.new()
	eye_scl_m.size = Vector3(0.052, 0.048, 0.02)
	var eye_iris_m: BoxMesh = BoxMesh.new()
	eye_iris_m.size = Vector3(0.038, 0.044, 0.024)
	var eye_hi_m: BoxMesh = BoxMesh.new()
	eye_hi_m.size = Vector3(0.015, 0.016, 0.028)
	for side_e in [-1.0, 1.0]:
		var ex: float = side_e * 0.062
		_add_part(head_space, eye_scl_m, mat_white, Vector3(ex, 1.385, 0.156))
		var iris_mi: MeshInstance3D = _add_part(head_space, eye_iris_m, mat_eye, Vector3(ex, 1.385, 0.158))
		_add_part(head_space, eye_hi_m, mat_white, Vector3(ex - 0.006, 1.396, 0.160))
		if side_e < 0.0:
			_eye_l = iris_mi
		else:
			_eye_r = iris_mi

	# Cabelo Ruivo-Cobre: franja frontal, costeletas e nuca volumosa
	_oval(head_space, mat_hair, Vector3(0.0, 1.49, -0.015), Vector3(0.175, 0.075, 0.17))
	_oval(head_space, mat_hair, Vector3(-0.08, 1.44, 0.15), Vector3(0.058, 0.072, 0.035), Vector3(0.0, 0.0, 0.30))
	_oval(head_space, mat_hair, Vector3(0.08, 1.44, 0.15), Vector3(0.058, 0.072, 0.035), Vector3(0.0, 0.0, -0.30))
	for side in [-1.0, 1.0]:
		_oval(head_space, mat_hair_dark, Vector3(side * 0.155, 1.37, 0.02), Vector3(0.04, 0.09, 0.065))
	_oval(head_space, mat_hair_dark, Vector3(0.0, 1.36, -0.135), Vector3(0.16, 0.12, 0.07))

	# Chapéu Cowboy Wild Arms (aba larga castanha, copa escura, faixa vermelha carmesim + fivela dourada)
	_hat_pivot = Node3D.new()
	_hat_pivot.position = Vector3(0.0, 1.52, -0.01)
	_hat_pivot.rotation = Vector3(-0.08, 0.0, 0.0)
	head_space.add_child(_hat_pivot)

	var brim_mesh: CylinderMesh = CylinderMesh.new()
	brim_mesh.top_radius = 0.37
	brim_mesh.bottom_radius = 0.39
	brim_mesh.height = 0.042
	brim_mesh.radial_segments = 16
	_add_part(_hat_pivot, brim_mesh, mat_hat_brim, Vector3.ZERO)
	var brim_rim_m: CylinderMesh = CylinderMesh.new()
	brim_rim_m.top_radius = 0.34
	brim_rim_m.bottom_radius = 0.36
	brim_rim_m.height = 0.016
	brim_rim_m.radial_segments = 16
	_add_part(_hat_pivot, brim_rim_m, mat_boot_cuff, Vector3(0.0, 0.022, 0.0))

	var crown_mesh: CylinderMesh = CylinderMesh.new()
	crown_mesh.top_radius = 0.165
	crown_mesh.bottom_radius = 0.205
	crown_mesh.height = 0.19
	crown_mesh.radial_segments = 14
	_add_part(_hat_pivot, crown_mesh, mat_hat_crown, Vector3(0.0, 0.105, 0.0))

	var band_mesh: CylinderMesh = CylinderMesh.new()
	band_mesh.top_radius = 0.208
	band_mesh.bottom_radius = 0.212
	band_mesh.height = 0.052
	band_mesh.radial_segments = 14
	_add_part(_hat_pivot, band_mesh, mat_scarf, Vector3(0.0, 0.048, 0.0))
	var hat_buckle_m: BoxMesh = BoxMesh.new()
	hat_buckle_m.size = Vector3(0.08, 0.058, 0.04)
	_add_part(_hat_pivot, hat_buckle_m, mat_gold, Vector3(-0.04, 0.048, 0.202))

	# Vara nas costas (visível quando vara NÃO está equipada na mão!)
	_back_rod_pivot = Node3D.new()
	_back_rod_pivot.position = Vector3(0.0, 0.96, -0.17)
	_back_rod_pivot.rotation_degrees = Vector3(0.0, 0.0, -34.0)
	body_root.add_child(_back_rod_pivot)
	var brod_grip: CylinderMesh = CylinderMesh.new()
	brod_grip.top_radius = 0.024; brod_grip.bottom_radius = 0.030; brod_grip.height = 0.34
	_add_part(_back_rod_pivot, brod_grip, mat_strap, Vector3(0.0, -0.35, 0.0))
	var brod_reel: CylinderMesh = CylinderMesh.new()
	brod_reel.top_radius = 0.048; brod_reel.bottom_radius = 0.048; brod_reel.height = 0.05
	_add_part(_back_rod_pivot, brod_reel, mat_gold, Vector3(0.0, -0.22, -0.04), Vector3(0.0, 0.0, PI * 0.5))
	var brod_shaft: CylinderMesh = CylinderMesh.new()
	brod_shaft.top_radius = 0.009; brod_shaft.bottom_radius = 0.022; brod_shaft.height = 1.25
	_add_part(_back_rod_pivot, brod_shaft, mat_rod_wood, Vector3(0.0, 0.42, 0.0))

	# Ombros e cotovelos articulados.
	left_arm = _joint(body_root, Vector3(-0.245, 1.14, 0.0))
	right_arm = _joint(body_root, Vector3(0.245, 1.14, 0.0))
	_left_elbow = _joint(left_arm, Vector3(0.0, -0.25, 0.0))
	_right_elbow = _joint(right_arm, Vector3(0.0, -0.25, 0.0))
	for arm in [left_arm, right_arm]:
		_oval(arm, mat_coat_mid, Vector3.ZERO, Vector3(0.078, 0.082, 0.082))
		_taper(arm, mat_coat_mid, Vector3(0.0, -0.125, 0.0), 0.073, 0.055, 0.24)
	for elbow in [_left_elbow, _right_elbow]:
		_oval(elbow, mat_coat_mid, Vector3.ZERO, Vector3(0.057, 0.057, 0.057))
		_taper(elbow, mat_coat_mid, Vector3(0.0, -0.09, 0.0), 0.057, 0.049, 0.18)
		_taper(elbow, mat_gold, Vector3(0.0, -0.17, 0.0), 0.056, 0.056, 0.035)
		_oval(elbow, mat_glove, Vector3(0.0, -0.225, 0.01), Vector3(0.052, 0.070, 0.054))

	# Vara equipada na mão direita
	rod_pivot = Node3D.new()
	rod_pivot.position = Vector3(0.0, -0.16, 0.07)
	_right_elbow.add_child(rod_pivot)
	rod_pivot.visible = false

	var rod_handle: CylinderMesh = CylinderMesh.new()
	rod_handle.top_radius = 0.025
	rod_handle.bottom_radius = 0.032
	rod_handle.height = 0.36
	_add_part(rod_pivot, rod_handle, mat_strap, Vector3(0.0, 0.0, 0.14), Vector3(PI * 0.42, 0.0, 0.0))
	var reel_mesh: CylinderMesh = CylinderMesh.new()
	reel_mesh.top_radius = 0.055
	reel_mesh.bottom_radius = 0.055
	reel_mesh.height = 0.06
	_add_part(rod_pivot, reel_mesh, mat_gold, Vector3(0.0, -0.02, 0.28), Vector3(0.0, 0.0, PI * 0.5))

	var rod_shaft: CylinderMesh = CylinderMesh.new()
	rod_shaft.top_radius = 0.008
	rod_shaft.bottom_radius = 0.020
	rod_shaft.height = 1.65
	_add_part(rod_pivot, rod_shaft, mat_rod_wood, Vector3(0.0, 0.34, 1.02), Vector3(PI * 0.39, 0.0, 0.0))

	rod_tip = Marker3D.new()
	rod_tip.position = Vector3(0.0, 0.62, 1.82)
	rod_pivot.add_child(rod_tip)

func _animate_secondary(delta: float, move_energy: float, sitting: bool) -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	_breath_phase = fmod(_breath_phase + delta * (5.2 + move_energy * 6.5), TAU)
	var wave: float = sin(_breath_phase)
	if _head_pivot != null:
		_head_pivot.rotation.y = sin(t * 1.7) * 0.035 * (1.0 - move_energy)
		_head_pivot.rotation.x = wave * 0.025 * move_energy
	if _scarf_tail_1 != null:
		_scarf_tail_1.rotation.x = 0.18 + move_energy * 0.36 + wave * (0.08 + move_energy * 0.12)
		_scarf_tail_1.rotation.y = cos(t * 3.4) * (0.10 + move_energy * 0.14)
	if _scarf_tail_2 != null:
		_scarf_tail_2.rotation.x = sin(_breath_phase - 0.8) * (0.14 + move_energy * 0.18)
	if _coat_flap_back != null:
		_coat_flap_back.rotation.x = 0.28 if sitting else (move_energy * 0.22 + sin(_stride_phase) * 0.07 * move_energy)
	if _coat_flap_l != null and _coat_flap_r != null:
		var leg_fl: float = sin(_stride_phase) * 0.09 * move_energy
		_coat_flap_l.rotation.z = -0.20 if sitting else (-0.05 - leg_fl)
		_coat_flap_r.rotation.z = 0.20 if sitting else (0.05 + leg_fl)
	if _hat_pivot != null:
		_hat_pivot.rotation.x = -0.08 + sin(t * 3.1) * 0.02 + move_energy * 0.04
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.4, 4.6)
	var eye_sy: float = 0.18 if _blink_timer < 0.11 else 1.0
	if _eye_l != null and _eye_r != null:
		_eye_l.scale.y = eye_sy
		_eye_r.scale.y = eye_sy

func _pier_local_xz(x: float, z: float) -> Vector2:
	if _pier_node != null and is_instance_valid(_pier_node):
		var lp: Vector3 = _pier_node.to_local(Vector3(x, _pier_node.global_position.y, z))
		return Vector2(lp.x, lp.z)
	return Vector2(x, z - 3.5)

func _is_on_pier(x: float, z: float) -> bool:
	var lp: Vector2 = _pier_local_xz(x, z)
	var lx: float = lp.x
	var lz: float = lp.y
	if lx >= -0.05 and lx <= 5.45 and lz >= -1.08 and lz <= 1.08:
		return true
	# Passarelas & Mirantes Norte (lz -6.00..4.95) e Sul
	if lx >= 1.22 and lx <= 2.38 and lz >= -5.45 and lz <= 5.05:
		return true
	if lx >= 0.98 and lx <= 2.66 and ((lz >= -6.02 and lz <= -4.45) or (lz >= 4.10 and lz <= 5.58)):
		return true
	return false

func _surface_height_at(x: float, z: float) -> float:
	if _is_on_pier(x, z):
		var lp: Vector2 = _pier_local_xz(x, z)
		var base_y: float = _pier_node.global_position.y if (_pier_node != null and is_instance_valid(_pier_node)) else 0.0
		var deck_y: float = base_y + 0.60
		if lp.x <= 4.15:
			return deck_y
		var ramp_t: float = clampf((lp.x - 4.15) / 1.35, 0.0, 1.0)
		var shore_pt: Vector3 = Vector3(5.5, base_y, lp.y)
		if _pier_node != null and is_instance_valid(_pier_node):
			shore_pt = _pier_node.to_global(shore_pt)
		else:
			shore_pt.z += 3.5
		var end_h: float = float(_terrain_fn.call(shore_pt.x, shore_pt.z))
		return maxf(lerpf(deck_y, end_h, ramp_t), float(_terrain_fn.call(x, z)))
	return float(_terrain_fn.call(x, z))

func update_on_foot(delta: float, move_dir: Vector3, sprinting: bool, lock_movement: bool) -> void:
	if is_on_boat:
		return
	var direction := Vector3(move_dir.x, 0.0, move_dir.z).limit_length(1.0)
	var desired := direction * (sprint_speed if sprinting else walk_speed)
	if lock_movement:
		_velocity = Vector3.ZERO
	else:
		var rate := braking if desired.length_squared() < 0.001 else acceleration
		_velocity = _velocity.move_toward(desired, rate * delta)

	# Pequenos passos evitam atravessar obstáculos em frames lentos.
	var old_pos := pos
	var motion := _velocity * delta
	var steps := maxi(1, ceili(motion.length() / 0.15))
	var step := motion / float(steps)
	for i in range(steps):
		var candidate := pos + step
		if _can_stand_at(candidate.x, candidate.z):
			pos.x = candidate.x
			pos.z = candidate.z
		else:
			# Desliza pela parede, preservando a componente livre.
			if _can_stand_at(pos.x + step.x, pos.z):
				pos.x += step.x
			else:
				_velocity.x = 0.0
			if _can_stand_at(pos.x, pos.z + step.z):
				pos.z += step.z
			else:
				_velocity.z = 0.0

	var displacement := Vector3(pos.x - old_pos.x, 0.0, pos.z - old_pos.z)
	var distance := displacement.length()
	var actual_speed := distance / maxf(delta, 0.00001)
	if distance > 0.0001:
		var target_yaw := atan2(displacement.x, displacement.z)
		yaw = rotate_toward(yaw, target_yaw, turn_response * delta)

	var blend := 1.0 - exp(-12.0 * delta)
	var target_y := _surface_height_at(pos.x, pos.z)
	pos.y = lerpf(pos.y, target_y, 1.0 - exp(-18.0 * delta))
	position = pos
	rotation.y = yaw
	var target_weight := clampf(actual_speed / walk_speed, 0.0, 1.0)
	_gait_weight = lerpf(_gait_weight, target_weight, blend)
	_stride_phase = fmod(_stride_phase + distance * TAU / (2.0 if sprinting else 1.8), TAU)
	var swing := sin(_stride_phase)
	var cycle := cos(_stride_phase)
	var weight := _gait_weight
	var stride := (0.72 if sprinting else 0.58) * weight
	left_leg.rotation.x = lerpf(left_leg.rotation.x, swing * stride, blend)
	right_leg.rotation.x = lerpf(right_leg.rotation.x, -swing * stride, blend)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, maxf(-cycle, 0.0) * 0.78 * weight, blend)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, maxf(cycle, 0.0) * 0.78 * weight, blend)
	_left_ankle.rotation.x = lerpf(_left_ankle.rotation.x, -(left_leg.rotation.x + _left_knee.rotation.x) * 0.65, blend)
	_right_ankle.rotation.x = lerpf(_right_ankle.rotation.x, -(right_leg.rotation.x + _right_knee.rotation.x) * 0.65, blend)
	left_arm.rotation.x = lerpf(left_arm.rotation.x, -swing * stride * 0.78, blend)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, -0.15 - weight * 0.16, blend)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, -0.12 if not is_fishing_equipped else 0.0, blend)
	var right_pose := swing * stride * 0.72
	if is_fishing_equipped:
		right_pose = -0.82 - sin(Time.get_ticks_msec() * 0.008) * (0.28 if is_reeling_anim else 0.03)
		if rod_cast_anim > 0.0:
			right_pose += sin(rod_cast_anim * PI) * 0.95
	right_arm.rotation.x = lerpf(right_arm.rotation.x, right_pose, blend)
	right_arm.rotation.z = lerpf(right_arm.rotation.z, (-rod_tilt * 0.42) if is_fishing_equipped else 0.0, blend)
	rod_pivot.rotation.z = lerpf(rod_pivot.rotation.z, (-rod_tilt * 0.35) if is_fishing_equipped else 0.0, blend)
	var breath := sin(_breath_phase) * 0.006 * (1.0 - weight)
	body_root.position.y = lerpf(body_root.position.y, absf(cycle) * 0.026 * weight + breath, blend)
	body_root.rotation.x = lerpf(body_root.rotation.x, weight * (0.13 if sprinting else 0.055), blend)
	body_root.rotation.y = lerpf(body_root.rotation.y, swing * 0.07 * weight, blend)
	body_root.rotation.z = lerpf(body_root.rotation.z, -swing * 0.045 * weight, blend)
	_step_distance += distance
	var step_length := 1.0 if sprinting else 0.9
	if _step_distance >= step_length:
		_step_distance = fmod(_step_distance, step_length)
		emit_signal("step_sfx_requested", _is_on_pier(pos.x, pos.z))
	if rod_cast_anim > 0.0:
		rod_cast_anim = maxf(0.0, rod_cast_anim - delta * 3.0)
	_animate_secondary(delta, 0.12 + weight * 0.88, false)

func update_on_boat(delta: float, seat_world_pos: Vector3, boat_yaw: float) -> void:
	_velocity = Vector3.ZERO
	_gait_weight = 0.0
	_step_distance = 0.0
	pos = seat_world_pos
	yaw = boat_yaw
	global_position = seat_world_pos
	rotation.y = boat_yaw
	# Sitting posture
	var blend := 1.0 - exp(-12.0 * delta)
	left_leg.rotation.x = lerpf(left_leg.rotation.x, -0.95, blend)
	right_leg.rotation.x = lerpf(right_leg.rotation.x, -0.95, blend)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, 1.20, blend)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, 1.20, blend)
	_left_ankle.rotation.x = lerpf(_left_ankle.rotation.x, -0.22, blend)
	_right_ankle.rotation.x = lerpf(_right_ankle.rotation.x, -0.22, blend)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, -0.20, blend)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 0.0 if is_fishing_equipped else -0.12, blend)
	left_arm.rotation.x = lerpf(left_arm.rotation.x, -0.25, minf(1.0, delta * 10.0))
	var target_r_arm: float = -0.85 if is_fishing_equipped else -0.25
	if is_fishing_equipped and is_reeling_anim:
		target_r_arm -= sin(Time.get_ticks_msec() * 0.012) * 0.28
	if rod_cast_anim > 0.0:
		target_r_arm += sin(rod_cast_anim * PI) * 0.95
	right_arm.rotation.x = lerpf(right_arm.rotation.x, target_r_arm, minf(1.0, delta * 14.0))
	right_arm.rotation.z = lerpf(right_arm.rotation.z, (-rod_tilt * 0.42) if is_fishing_equipped else 0.0, minf(1.0, delta * 14.0))
	if rod_pivot != null:
		rod_pivot.rotation.z = lerpf(rod_pivot.rotation.z, (-rod_tilt * 0.35) if is_fishing_equipped else 0.0, minf(1.0, delta * 14.0))
	body_root.position.y = -0.22
	body_root.rotation.x = lerpf(body_root.rotation.x, 0.04, blend)
	body_root.rotation.y = lerpf(body_root.rotation.y, 0.0, blend)
	body_root.rotation.z = lerpf(body_root.rotation.z, 0.0, blend)
	if rod_cast_anim > 0.0:
		rod_cast_anim = maxf(0.0, rod_cast_anim - delta * 3.0)
	_animate_secondary(delta, 0.55 if is_reeling_anim else 0.40, true)

func _can_stand_at(x: float, z: float) -> bool:
	# Walkable either on the pier OR on dry land inside camp bounds (y >= 0.22)
	if not _is_on_pier(x, z):
		if x < -1.0 or x > 22.0 or z < -16.0 or z > 16.0:
			return false
		var h: float = float(_terrain_fn.call(x, z))
		if h < 0.22 or h > 3.6:
			return false
	# Collision checks (circles, AABBs, or OBBs extracted from scene CollisionShape3Ds)
	var player_r: float = 0.34
	for col in _colliders:
		var c: Dictionary = col
		var t: String = str(c.get("type", "circle"))
		if t == "circle":
			var dx: float = x - float(c["x"])
			var dz: float = z - float(c["z"])
			var min_d: float = float(c["r"]) + player_r
			if dx * dx + dz * dz < min_d * min_d:
				return false
		elif t == "box":
			var cx: float = float(c["x"])
			var cz: float = float(c["z"])
			var hx: float = float(c["hx"]) + player_r
			var hz: float = float(c["hz"]) + player_r
			if absf(x - cx) < hx and absf(z - cz) < hz:
				return false
		elif t == "obb":
			var dx: float = x - float(c["x"])
			var dz: float = z - float(c["z"])
			var local_x: float = dx * float(c["rx"]) + dz * float(c["rz"])
			var local_z: float = dx * float(c["fx"]) + dz * float(c["fz"])
			if absf(local_x) < float(c["hx"]) + player_r and absf(local_z) < float(c["hz"]) + player_r:
				return false
	return true
