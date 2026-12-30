extends Node3D

# Cena Piloto PC (Godot 4.8 Forward+) — Wild Waters • Filgaia
# Direção artística: Entre Wild Arms 2 e Wild Arms 3 (toon colorido + outline + água com profundidade/espuma)

const TOON_SHADER_PATH := "res://shaders/wa_toon.gdshader"
const WATER_SHADER_PATH := "res://shaders/wa_water.gdshader"
const OUTLINE_SHADER_PATH := "res://shaders/wa_outline_post.gdshader"
const WATERFALL_SHADER_PATH := "res://shaders/wa_waterfall.gdshader"

const PlayerCtrlScript := preload("res://scripts/player_controller.gd")
const BoatCtrlScript := preload("res://scripts/boat_controller.gd")
const FishingSysScript := preload("res://scripts/fishing_system.gd")
const CampLandmarksScript := preload("res://scripts/camp_landmarks.gd")
const WorldLakePropsScript := preload("res://scripts/world_lake_props.gd")

var _toon_shader: Shader
var _water_shader: Shader
var _outline_shader: Shader
var _waterfall_shader: Shader

var _tex_terrain: Texture2D
var _tex_lakebed: Texture2D
var _tex_cliff: Texture2D
var _tex_wood: Texture2D
var _tex_shingles: Texture2D
var _tex_stone: Texture2D
var _tex_awning: Texture2D
var _tex_ruin: Texture2D

var _cam: Camera3D
var _outline_quad: MeshInstance3D
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _water_mat: ShaderMaterial
var _outline_mat: ShaderMaterial

var _boat_pivot: Node3D
var _boat_base_pos := Vector3(-1.35, 0.15, 5.15)
var _boat_base_yaw := deg_to_rad(72.0)

var _player: PlayerController
var _boat_ctrl: BoatController
var _fishing: FishingSystem
var _camp: CampLandmarks
var _lake_props: WorldLakeProps

var _campfire_light: OmniLight3D
var _pier_lantern_light: OmniLight3D
var _shop_lantern_light: OmniLight3D
var _house_lantern_light: OmniLight3D
var _rune_glow_mats: Array[StandardMaterial3D] = []

var _cam_target := Vector3(4.2, 1.85, 3.5)
var _cam_yaw := deg_to_rad(52.0)
var _cam_pitch := deg_to_rad(26.0)
var _cam_dist := 10.2
var _orbit_dragging := false
var _free_cam_mode := false
var _cinematic_active := false
var _cinematic_target := Vector3.ZERO

var _time_elapsed := 0.0
var _phase_idx := 0 # 0 = Dia Dourado, 1 = Entardecer WA3, 2 = Noite na Fronteira
var _outline_enabled := true

var _shop_modal_open := false
var _info_modal_open := false
var _toast_text := ""
var _toast_timer := 0.0

var _step_wood_streams: Array[AudioStream] = []
var _step_sand_streams: Array[AudioStream] = []
var _step_player: AudioStreamPlayer

var _hud_label: Label
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _battle_panel: PanelContainer
var _battle_label: Label
var _battle_bar: ProgressBar
var _shop_panel: PanelContainer
var _shop_info_label: Label
var _info_panel: PanelContainer
var _info_title_label: Label
var _info_body_label: Label
var _shipyard_action_btn: Button

const CAMERA_PRESETS := [
	{ "name": "1 • Vista Geral do Cânion", "target": Vector3(4.2, 1.35, 2.2), "yaw": 42.0, "pitch": 23.0, "dist": 15.8 },
	{ "name": "2 • Píer, Pescador & Barco", "target": Vector3(0.0, 0.65, 4.2), "yaw": 54.0, "pitch": 19.0, "dist": 7.6 },
	{ "name": "3 • Loja de Iscas & Praça", "target": Vector3(9.4, 1.75, -2.5), "yaw": 26.0, "pitch": 17.0, "dist": 7.6 },
	{ "name": "4 • Fundo Submerso & Ruína", "target": Vector3(-4.2, 0.1, 0.2), "yaw": 32.0, "pitch": 34.0, "dist": 9.8 },
	{ "name": "5 • Casa do Pescador", "target": Vector3(11.4, 2.25, 5.4), "yaw": -46.0, "pitch": 17.0, "dist": 8.4 },
]

func _ready() -> void:
	_toon_shader = load(TOON_SHADER_PATH) as Shader
	_water_shader = load(WATER_SHADER_PATH) as Shader
	_outline_shader = load(OUTLINE_SHADER_PATH) as Shader
	_waterfall_shader = load(WATERFALL_SHADER_PATH) as Shader

	_tex_terrain = load("res://assets/textures/wa_terrain_earth.png") as Texture2D
	_tex_lakebed = load("res://assets/textures/wa_lakebed_sand.png") as Texture2D
	_tex_cliff = load("res://assets/textures/wa_sandstone_cliff.png") as Texture2D
	_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	_tex_shingles = load("res://assets/textures/wa_roof_shingles.png") as Texture2D
	_tex_stone = load("res://assets/textures/wa_stone_masonry.png") as Texture2D
	_tex_awning = load("res://assets/textures/wa_canvas_awning.png") as Texture2D
	_tex_ruin = load("res://assets/textures/wa_ruin_stone.png") as Texture2D

	_setup_environment_and_sun()
	_setup_camera_and_outline()
	_build_terrain_and_lakebed()
	_build_water_surface()
	_build_canyon_cliffs_and_ruins()
	_build_pier()
	_build_frontier_shop()
	_build_player_house()
	_build_campfire_spot()
	_build_starter_boat()
	_spawn_glb_nature()
	_setup_gameplay_systems()
	_setup_ambient_audio()
	_setup_hud()
	_apply_time_phase(0)

func _setup_environment_and_sun() -> void:
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.48, 0.80)
	sky_mat.sky_horizon_color = Color(0.92, 0.74, 0.54)
	sky_mat.ground_bottom_color = Color(0.42, 0.28, 0.24)
	sky_mat.ground_horizon_color = Color(0.78, 0.58, 0.40)
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.40, 0.68)
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.ssao_enabled = false
	env.glow_enabled = true
	env.glow_intensity = 0.26
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.45
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.70, 0.54)
	env.fog_density = 0.0055
	env.fog_aerial_perspective = 0.30
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.4
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 2.4
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_blend_splits = true
	_sun.directional_shadow_max_distance = 58.0
	_sun.light_energy = 1.05
	_sun.light_color = Color(1.0, 0.92, 0.78)
	_sun.rotation_degrees = Vector3(-42.0, 132.0, 0.0)
	add_child(_sun)

func _setup_camera_and_outline() -> void:
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.near = 0.15
	_cam.far = 220.0
	_cam.current = true
	add_child(_cam)

	_outline_quad = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	_outline_quad.mesh = qm
	_outline_quad.extra_cull_margin = 16384.0
	_outline_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = _outline_shader
	_outline_mat.render_priority = 10
	_outline_quad.material_override = _outline_mat
	_cam.add_child(_outline_quad)

# Altura exata do terreno e fundo do lago (usada para encaixar objetos e gerar profundidade da água)
func _terrain_height(x: float, z: float) -> float:
	# Planalto leste do acampamento (x >= 4.2) -> encosta suave até o fundo do lago (x <= -1.0)
	var bank_t := clampf((x - 1.5) / 3.4, 0.0, 1.0)
	var shore := smoothstep(0.0, 1.0, bank_t)
	var h := lerpf(-2.15, 1.32, shore)

	# Fossa mais profunda no lado oeste e canal central para absorção turquesa -> azul escuro
	var abyss := exp(-pow((x + 9.5) / 6.2, 2.0) - pow((z + 1.5) / 9.5, 2.0))
	h -= abyss * 2.1

	# Banco de areia / recife submerso visível perto das ruínas (-4.5, 0.0)
	var shoal := exp(-pow((x + 4.4) / 2.8, 2.0) - pow((z - 0.2) / 3.2, 2.0))
	h += shoal * 1.35

	# Micro-relevo orgânico fora e dentro d'água
	h += sin(x * 0.38 + z * 0.25) * 0.08 + cos(x * 0.72 - z * 0.61) * 0.04
	if x > 5.0:
		h = 1.32 + sin(x * 0.25 + z * 0.3) * 0.04
	return h

func _make_toon_mat(color: Color, shadow_tint := Color(0.38, 0.32, 0.56), _watercolor := 0.22, _wind := 0.0, strata := false, paint_mode := 0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _toon_shader
	mat.set_shader_parameter("shadow_tint", shadow_tint)
	mat.set_shader_parameter("hatch_strength", 0.24)
	if paint_mode == 1 and _tex_wood != null:
		mat.set_shader_parameter("albedo_tex", _tex_wood)
		mat.set_shader_parameter("use_texture", true)
		mat.set_shader_parameter("use_triplanar", true)
		mat.set_shader_parameter("triplanar_scale", 0.56)
		mat.set_shader_parameter("base_color", color.lerp(Color.WHITE, 0.58) * 1.14)
	elif paint_mode == 2 and _tex_shingles != null:
		mat.set_shader_parameter("albedo_tex", _tex_shingles)
		mat.set_shader_parameter("use_texture", true)
		mat.set_shader_parameter("use_triplanar", true)
		mat.set_shader_parameter("triplanar_scale", 0.64)
		mat.set_shader_parameter("base_color", color.lerp(Color.WHITE, 0.74) * 1.08)
	elif paint_mode == 3 and _tex_stone != null:
		mat.set_shader_parameter("albedo_tex", _tex_stone)
		mat.set_shader_parameter("use_texture", true)
		mat.set_shader_parameter("use_triplanar", true)
		mat.set_shader_parameter("triplanar_scale", 0.48)
		mat.set_shader_parameter("base_color", color.lerp(Color.WHITE, 0.72) * 1.10)
	elif strata and _tex_cliff != null:
		mat.set_shader_parameter("albedo_tex", _tex_cliff)
		mat.set_shader_parameter("use_texture", true)
		mat.set_shader_parameter("use_triplanar", true)
		mat.set_shader_parameter("triplanar_scale", 0.14)
		mat.set_shader_parameter("base_color", color)
	else:
		mat.set_shader_parameter("base_color", color)
		mat.set_shader_parameter("use_texture", false)
	return mat

func _build_terrain_and_lakebed() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var nx := 128
	var nz := 128
	var min_x := -46.0
	var max_x := 30.0
	var min_z := -34.0
	var max_z := 34.0

	for iz in range(nz + 1):
		var vz := float(iz) / float(nz)
		var z := lerpf(min_z, max_z, vz)
		for ix in range(nx + 1):
			var ux := float(ix) / float(nx)
			var x := lerpf(min_x, max_x, ux)
			var y := _terrain_height(x, z)

			# Cores quentes e ricas (sem estourar claro!) estilo Wild Arms 2/3
			var col := Color(0.66, 0.45, 0.29) # Terra ocre quente da fronteira
			if y < 0.15:
				var deep_k := clampf((0.15 - y) / 3.4, 0.0, 1.0)
				col = Color(0.68, 0.59, 0.40).lerp(Color(0.20, 0.34, 0.38), deep_k)
			elif y < 0.75:
				var wet_k := clampf((0.75 - y) / 0.60, 0.0, 1.0)
				col = col.lerp(Color(0.50, 0.36, 0.24), wet_k)
			else:
				var path_z := lerpf(3.5, -2.1, clampf((x - 3.5) / 6.5, 0.0, 1.0))
				var d_path := absf(z - path_z)
				if x >= 3.2 and x <= 14.0 and d_path < 1.85:
					var p_k := 1.0 - smoothstep(0.45, 1.85, d_path)
					col = col.lerp(Color(0.55, 0.37, 0.23), p_k * 0.78)
				var house_z := lerpf(3.6, 5.4, clampf((x - 4.2) / 5.6, 0.0, 1.0))
				var d_house := absf(z - house_z)
				if x >= 4.0 and x <= 11.0 and d_house < 1.55:
					var h_k := 1.0 - smoothstep(0.40, 1.55, d_house)
					col = col.lerp(Color(0.54, 0.36, 0.22), h_k * 0.75)

			st.set_color(col)
			st.set_uv(Vector2(ux * 14.0, vz * 14.0))
			st.add_vertex(Vector3(x, y, z))

	var stride := nx + 1
	for iz in range(nz):
		for ix in range(nx):
			var a := iz * stride + ix
			var b := a + 1
			var c := a + stride
			var d := c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "FilgaiaTerrain"
	mi.mesh = st.commit()
	var terrain_mat := _make_toon_mat(Color(1.03, 1.01, 0.99), Color(0.36, 0.29, 0.52), 0.14)
	if _tex_terrain != null:
		terrain_mat.set_shader_parameter("albedo_tex", _tex_terrain)
		terrain_mat.set_shader_parameter("use_texture", true)
		terrain_mat.set_shader_parameter("use_triplanar", true)
		terrain_mat.set_shader_parameter("triplanar_scale", 0.24)
	if _tex_lakebed != null:
		terrain_mat.set_shader_parameter("secondary_tex", _tex_lakebed)
		terrain_mat.set_shader_parameter("use_terrain_blend", true)
	mi.material_override = terrain_mat
	add_child(mi)

func _build_water_surface() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(82.0, 70.0)
	pm.subdivide_width = 180
	pm.subdivide_depth = 180

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = _water_shader

	var water := MeshInstance3D.new()
	water.name = "LagoonWater"
	water.mesh = pm
	water.position = Vector3(-12.0, 0.08, 0.0)
	water.material_override = _water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

func _add_tapered_prism(st: SurfaceTool, center: Vector3, bot_r: float, top_r: float, height: float, sides: int, bot_col: Color, top_col: Color, yaw := 0.0) -> void:
	var half_h := height * 0.5
	var bot_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	for i in range(sides):
		var ang := yaw + (TAU * float(i)) / float(sides)
		var ca := cos(ang)
		var sa := sin(ang)
		bot_pts.append(center + Vector3(ca * bot_r, -half_h, sa * bot_r))
		top_pts.append(center + Vector3(ca * top_r, half_h, sa * top_r))

	for i in range(sides):
		var ni := (i + 1) % sides
		var b0 := bot_pts[i]
		var b1 := bot_pts[ni]
		var t0 := top_pts[i]
		var t1 := top_pts[ni]

		st.set_color(bot_col); st.add_vertex(b0)
		st.set_color(bot_col); st.add_vertex(b1)
		st.set_color(top_col); st.add_vertex(t0)

		st.set_color(bot_col); st.add_vertex(b1)
		st.set_color(top_col); st.add_vertex(t1)
		st.set_color(top_col); st.add_vertex(t0)

		st.set_color(top_col); st.add_vertex(center + Vector3(0.0, half_h, 0.0))
		st.set_color(top_col); st.add_vertex(t0)
		st.set_color(top_col); st.add_vertex(t1)

func _add_sculpted_butte(st: SurfaceTool, base_center: Vector3, bot_r: float, top_r: float, height: float, seed_v: float) -> void:
	var sides := 14
	var tiers := 4
	var rings: Array[Array] = []
	for t_i in range(tiers + 1):
		var v := float(t_i) / float(tiers)
		var y := base_center.y + v * height
		# Degraus de erosão típicos de cânion do velho oeste
		var shelf := v * 0.75 + sin(v * PI * 2.5) * 0.08
		var ring_r := lerpf(bot_r, top_r, clampf(shelf, 0.0, 1.0))
		var pts: Array[Vector3] = []
		for i in range(sides):
			var ang := (TAU * float(i)) / float(sides) + seed_v
			var crag := 1.0 + sin(ang * 3.0 + seed_v * 2.1 + v * 1.4) * 0.16 + cos(ang * 5.0 - seed_v) * 0.10
			var r := ring_r * crag
			pts.append(Vector3(base_center.x + cos(ang) * r, y, base_center.z + sin(ang) * r))
		rings.append(pts)

	for t_i in range(tiers):
		var r0: Array = rings[t_i]
		var r1: Array = rings[t_i + 1]
		var c0 := Color(0.70, 0.56, 0.50).lerp(Color(0.88, 0.74, 0.64), float(t_i) / float(tiers))
		var c1 := Color(0.70, 0.56, 0.50).lerp(Color(0.92, 0.80, 0.70), float(t_i + 1) / float(tiers))
		for i in range(sides):
			var ni := (i + 1) % sides
			st.set_color(c0); st.add_vertex(r0[i])
			st.set_color(c0); st.add_vertex(r0[ni])
			st.set_color(c1); st.add_vertex(r1[i])

			st.set_color(c0); st.add_vertex(r0[ni])
			st.set_color(c1); st.add_vertex(r1[ni])
			st.set_color(c1); st.add_vertex(r1[i])

	var top_ring: Array = rings[tiers]
	var top_center := Vector3(base_center.x, base_center.y + height + 0.35, base_center.z)
	var top_c := Color(0.90, 0.78, 0.66)
	for i in range(sides):
		var ni := (i + 1) % sides
		st.set_color(top_c); st.add_vertex(top_center)
		st.set_color(top_c); st.add_vertex(top_ring[i])
		st.set_color(top_c); st.add_vertex(top_ring[ni])

func _build_canyon_cliffs_and_ruins() -> void:
	# Paredões esculpidos de arenito emoldurando todo o cânion sem buracos no horizonte
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var buttes := [
		{ "pos": Vector3(-34.0, -2.5, -28.0), "br": 11.2, "tr": 5.5, "h": 16.5, "s": 0.4 },
		{ "pos": Vector3(-19.5, -2.5, -31.5), "br": 11.5, "tr": 5.8, "h": 15.0, "s": 1.3 },
		{ "pos": Vector3(11.0, -1.0, -28.5),  "br": 11.2, "tr": 5.8, "h": 14.5, "s": 2.2 },
		{ "pos": Vector3(25.5, -0.5, -14.5),  "br": 9.8,  "tr": 4.9, "h": 13.5, "s": 0.9 },
		{ "pos": Vector3(26.5, -0.5, 10.5),   "br": 10.5, "tr": 5.2, "h": 12.6, "s": 1.9 },
		{ "pos": Vector3(-37.5, -2.5, -4.5),  "br": 10.8, "tr": 5.2, "h": 14.2, "s": 2.7 },
		{ "pos": Vector3(-35.0, -2.5, 22.0),  "br": 11.2, "tr": 5.6, "h": 12.8, "s": 3.5 },
		{ "pos": Vector3(-22.0, -2.5, 29.0),  "br": 10.5, "tr": 5.2, "h": 12.4, "s": 4.1 },
		{ "pos": Vector3(8.5, -1.0, 27.5),    "br": 10.8, "tr": 5.4, "h": 12.2, "s": 5.0 },
	]
	for b in buttes:
		_add_sculpted_butte(st, b.pos, b.br, b.tr, b.h, b.s)

	st.generate_normals()
	var cliffs := MeshInstance3D.new()
	cliffs.name = "CanyonButtes"
	cliffs.mesh = st.commit()
	cliffs.material_override = _make_toon_mat(Color.WHITE, Color(0.34, 0.27, 0.50), 0.14, 0.0, true)
	add_child(cliffs)

	# Pilar ancestral parcialmente submerso com runa turquesa (espuma + profundidade ao redor!)
	var ruin_root := Node3D.new()
	ruin_root.name = "AncientLagoonPillar"
	ruin_root.position = Vector3(-4.4, _terrain_height(-4.4, 0.2), 0.2)
	add_child(ruin_root)

	var p_st := SurfaceTool.new()
	p_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_prism(p_st, Vector3(0.0, 0.45, 0.0), 1.25, 1.05, 0.9, 6, Color(0.55, 0.58, 0.64), Color(0.68, 0.72, 0.78), 0.25)
	_add_tapered_prism(p_st, Vector3(0.0, 1.85, 0.0), 0.78, 0.64, 2.2, 6, Color(0.62, 0.66, 0.72), Color(0.76, 0.79, 0.84), 0.25)
	p_st.generate_normals()
	var pillar := MeshInstance3D.new()
	pillar.mesh = p_st.commit()
	var ruin_mat := _make_toon_mat(Color.WHITE, Color(0.34, 0.34, 0.58), 0.12)
	if _tex_ruin != null:
		ruin_mat.set_shader_parameter("albedo_tex", _tex_ruin)
		ruin_mat.set_shader_parameter("use_texture", true)
		ruin_mat.set_shader_parameter("use_triplanar", true)
		ruin_mat.set_shader_parameter("triplanar_scale", 0.42)
	pillar.material_override = ruin_mat
	ruin_root.add_child(pillar)

	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color(0.22, 0.94, 0.88)
	rune_mat.emission_enabled = true
	rune_mat.emission = Color(0.20, 0.92, 0.88)
	rune_mat.emission_energy_multiplier = 2.1
	_rune_glow_mats.append(rune_mat)

	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.70
	cm.bottom_radius = 0.74
	cm.height = 0.16
	cm.radial_segments = 6
	ring.mesh = cm
	ring.position = Vector3(0.0, 2.25, 0.0)
	ring.rotation.y = 0.25
	ring.material_override = rune_mat
	ruin_root.add_child(ring)

func _add_box_beveled(parent: Node3D, pos: Vector3, size: Vector3, col: Color, rot_deg := Vector3.ZERO, shadow_tint := Color(0.38, 0.32, 0.56), paint_mode := 0) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = _make_toon_mat(col, shadow_tint, 0.22, 0.0, false, paint_mode)
	parent.add_child(mi)
	return mi

func _build_pier() -> void:
	var pier := Node3D.new()
	pier.name = "ArtisanalPier"
	add_child(pier)

	var pier_y := 0.56
	var pier_z := 3.5

	# Estacas cilíndricas profundas (fazem anéis de espuma reais no shader da água!)
	var pile_mat := _make_toon_mat(Color(0.42, 0.28, 0.18), Color(0.34, 0.30, 0.54), 0.12, 0.0, false, 1)
	for px in [3.6, 1.8, 0.0]:
		for pz in [pier_z - 1.05, pier_z + 1.05]:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.14
			cyl.bottom_radius = 0.17
			cyl.height = 2.95
			cyl.radial_segments = 10
			var post := MeshInstance3D.new()
			post.mesh = cyl
			post.position = Vector3(px, -0.32, pz)
			post.material_override = pile_mat
			pier.add_child(post)

	# Longarinas inferiores
	_add_box_beveled(pier, Vector3(1.85, pier_y - 0.12, pier_z - 0.85), Vector3(4.5, 0.14, 0.16), Color(0.48, 0.31, 0.19), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	_add_box_beveled(pier, Vector3(1.85, pier_y - 0.12, pier_z + 0.85), Vector3(4.5, 0.14, 0.16), Color(0.48, 0.31, 0.19), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)

	# Tábuas individuais com variação sutil de comprimento, altura e tonalidade pintada
	var plank_cols := [
		Color(0.68, 0.46, 0.28),
		Color(0.60, 0.40, 0.24),
		Color(0.73, 0.51, 0.32),
		Color(0.56, 0.37, 0.23),
	]
	for i in range(13):
		var px := 4.05 - float(i) * 0.35
		var p_len := 2.36 + sin(float(i) * 2.1) * 0.08
		var p_y := pier_y + cos(float(i) * 3.7) * 0.012
		var c: Color = plank_cols[i % plank_cols.size()]
		_add_box_beveled(pier, Vector3(px, p_y, pier_z), Vector3(0.30, 0.08, p_len), c, Vector3(0.0, sin(float(i) * 1.4) * 0.9, 0.0), Color(0.38, 0.32, 0.56), 1)

	# Rampa natural de madeira descendo até a terra seca no leste (x = 4.2..5.4)
	_add_box_beveled(pier, Vector3(4.78, 0.86, pier_z), Vector3(1.65, 0.11, 2.15), Color(0.62, 0.43, 0.26), Vector3(0.0, 0.0, 22.0), Color(0.38, 0.32, 0.56), 1)

	# Poste com lampião aconchegante na ponta do píer
	_add_box_beveled(pier, Vector3(-0.02, pier_y + 0.95, pier_z - 1.05), Vector3(0.11, 1.9, 0.11), Color(0.38, 0.25, 0.16), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	_add_box_beveled(pier, Vector3(0.18, pier_y + 1.82, pier_z - 1.05), Vector3(0.45, 0.08, 0.08), Color(0.38, 0.25, 0.16), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	var lan_mat := StandardMaterial3D.new()
	lan_mat.albedo_color = Color(1.0, 0.82, 0.38)
	lan_mat.emission_enabled = true
	lan_mat.emission = Color(1.0, 0.72, 0.28)
	lan_mat.emission_energy_multiplier = 2.4
	var lan_m := CylinderMesh.new()
	lan_m.top_radius = 0.09
	lan_m.bottom_radius = 0.11
	lan_m.height = 0.22
	lan_m.radial_segments = 8
	var lan := MeshInstance3D.new()
	lan.mesh = lan_m
	lan.position = Vector3(0.36, pier_y + 1.64, pier_z - 1.05)
	lan.material_override = lan_mat
	pier.add_child(lan)

	_pier_lantern_light = OmniLight3D.new()
	_pier_lantern_light.position = lan.position
	_pier_lantern_light.light_color = Color(1.0, 0.76, 0.36)
	_pier_lantern_light.light_energy = 1.6
	_pier_lantern_light.omni_range = 6.5
	pier.add_child(_pier_lantern_light)

func _add_capsule_part(parent: Node3D, pos: Vector3, r: float, h: float, col: Color, rot_deg := Vector3.ZERO) -> void:
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 12
	cm.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = _make_toon_mat(col, Color(0.35, 0.28, 0.54), 0.08)
	parent.add_child(mi)

func _build_pier_angler() -> void:
	# Silhueta estilizada Wild Arms (chapéu de fronteira, cachecol escarlate, túnica azul, vara de madeira)
	var hero := Node3D.new()
	hero.name = "FrontierAnglerPreview"
	hero.position = Vector3(1.15, 0.60, 3.45)
	hero.rotation_degrees.y = 108.0
	add_child(hero)

	# Botas e pernas estilizadas
	_add_capsule_part(hero, Vector3(-0.11, 0.28, 0.0), 0.085, 0.56, Color(0.34, 0.21, 0.14))
	_add_capsule_part(hero, Vector3( 0.11, 0.28, 0.0), 0.085, 0.56, Color(0.34, 0.21, 0.14))
	# Túnica / casaco azul cobalto WA3
	_add_capsule_part(hero, Vector3(0.0, 0.86, 0.0), 0.21, 0.68, Color(0.18, 0.34, 0.60))
	# Braços
	_add_capsule_part(hero, Vector3(-0.25, 0.86, 0.03), 0.07, 0.48, Color(0.20, 0.38, 0.66), Vector3(12.0, 0.0, 14.0))
	_add_capsule_part(hero, Vector3( 0.25, 0.88, -0.08), 0.07, 0.48, Color(0.20, 0.38, 0.66), Vector3(-28.0, 0.0, -14.0))
	# Lenço escarlate / poncho curto nos ombros
	var scarf_m := CylinderMesh.new()
	scarf_m.top_radius = 0.20
	scarf_m.bottom_radius = 0.30
	scarf_m.height = 0.24
	scarf_m.radial_segments = 14
	var scarf := MeshInstance3D.new()
	scarf.mesh = scarf_m
	scarf.position = Vector3(0.0, 1.12, 0.0)
	scarf.material_override = _make_toon_mat(Color(0.78, 0.20, 0.20), Color(0.36, 0.22, 0.48), 0.08)
	hero.add_child(scarf)
	# Cabeça
	var head_m := SphereMesh.new()
	head_m.radius = 0.18
	head_m.height = 0.36
	head_m.radial_segments = 14
	head_m.rings = 10
	var head := MeshInstance3D.new()
	head.mesh = head_m
	head.position = Vector3(0.0, 1.38, 0.0)
	head.material_override = _make_toon_mat(Color(0.92, 0.74, 0.58), Color(0.46, 0.34, 0.56), 0.06)
	hero.add_child(head)
	# Chapéu de explorador Western (aba larga + copa cônica)
	var brim_m := CylinderMesh.new()
	brim_m.top_radius = 0.36
	brim_m.bottom_radius = 0.38
	brim_m.height = 0.035
	brim_m.radial_segments = 16
	var brim := MeshInstance3D.new()
	brim.mesh = brim_m
	brim.position = Vector3(0.0, 1.50, 0.0)
	brim.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
	brim.material_override = _make_toon_mat(Color(0.48, 0.28, 0.18), Color(0.32, 0.24, 0.46), 0.10)
	hero.add_child(brim)
	var crown_m := CylinderMesh.new()
	crown_m.top_radius = 0.14
	crown_m.bottom_radius = 0.20
	crown_m.height = 0.22
	crown_m.radial_segments = 14
	var crown := MeshInstance3D.new()
	crown.mesh = crown_m
	crown.position = Vector3(0.0, 1.61, 0.0)
	crown.material_override = _make_toon_mat(Color(0.54, 0.32, 0.20), Color(0.32, 0.24, 0.46), 0.10)
	hero.add_child(crown)
	# Vara de pesca apoiada na mão
	var rod_m := CylinderMesh.new()
	rod_m.top_radius = 0.012
	rod_m.bottom_radius = 0.025
	rod_m.height = 2.05
	rod_m.radial_segments = 8
	var rod := MeshInstance3D.new()
	rod.mesh = rod_m
	rod.position = Vector3(0.28, 1.48, -0.68)
	rod.rotation_degrees = Vector3(-56.0, 0.0, 0.0)
	rod.material_override = _make_toon_mat(Color(0.58, 0.36, 0.20), Color(0.34, 0.26, 0.48), 0.08)
	hero.add_child(rod)

func _build_frontier_shop() -> void:
	var shop := Node3D.new()
	shop.name = "FrontierBaitOutpost"
	shop.position = Vector3(9.8, _terrain_height(9.8, -3.2), -3.2)
	add_child(shop)

	# Fundação de arenito arredondada (sem cantos duros)
	var base_st := SurfaceTool.new()
	base_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_prism(base_st, Vector3(0.0, 0.14, 0.0), 2.55, 2.38, 0.28, 8, Color(0.76, 0.45, 0.31), Color(0.84, 0.56, 0.38), PI * 0.125)
	base_st.generate_normals()
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = base_st.commit()
	base_mi.material_override = _make_toon_mat(Color.WHITE, Color(0.40, 0.31, 0.55), 0.24, 0.0, false, 3)
	shop.add_child(base_mi)

	# Corpo da loja com parede de madeira aquecida e janela lateral
	_add_box_beveled(shop, Vector3(0.0, 1.28, -0.35), Vector3(3.35, 2.02, 1.95), Color(0.70, 0.48, 0.30), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	# Platibanda frontal western escalonada (marca registrada de cidade fronteiriça)
	_add_box_beveled(shop, Vector3(0.0, 2.66, 0.54), Vector3(3.52, 0.78, 0.20), Color(0.76, 0.53, 0.34), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	_add_box_beveled(shop, Vector3(0.0, 3.16, 0.54), Vector3(1.95, 0.36, 0.22), Color(0.82, 0.59, 0.38), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	# Letreiro de madeira + detalhes de latão oxidado
	_add_box_beveled(shop, Vector3(0.0, 2.66, 0.68), Vector3(2.25, 0.42, 0.06), Color(0.64, 0.28, 0.21), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	_add_box_beveled(shop, Vector3(-1.58, 1.32, 0.64), Vector3(0.16, 2.08, 0.16), Color(0.72, 0.54, 0.26))
	_add_box_beveled(shop, Vector3(1.58, 1.32, 0.64), Vector3(0.16, 2.08, 0.16), Color(0.72, 0.54, 0.26))

	# Telhado inclinado com telhas pintadas
	_add_box_beveled(shop, Vector3(0.0, 2.40, -0.42), Vector3(3.82, 0.15, 2.38), Color(0.56, 0.26, 0.22), Vector3(-10.0, 0.0, 0.0), Color(0.38, 0.32, 0.56), 2)
	# Toldo de lona listrada reagindo ao vento!
	var awning_mat := _make_toon_mat(Color(1.04, 1.02, 0.98), Color(0.45, 0.35, 0.58), 0.18, 0.045)
	if _tex_awning != null:
		awning_mat.set_shader_parameter("albedo_tex", _tex_awning)
		awning_mat.set_shader_parameter("use_texture", true)
		awning_mat.set_shader_parameter("use_triplanar", true)
		awning_mat.set_shader_parameter("triplanar_scale", 0.50)
	var awning_m := BoxMesh.new()
	awning_m.size = Vector3(3.55, 0.07, 1.15)
	awning_m.subdivide_width = 6
	awning_m.subdivide_depth = 4
	var awning := MeshInstance3D.new()
	awning.mesh = awning_m
	awning.position = Vector3(0.0, 2.02, 1.12)
	awning.rotation_degrees = Vector3(16.0, 0.0, 0.0)
	awning.material_override = awning_mat
	shop.add_child(awning)

	# Balcão frontal de iscas
	_add_box_beveled(shop, Vector3(0.58, 0.66, 0.76), Vector3(1.90, 0.76, 0.44), Color(0.58, 0.38, 0.22), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	_add_box_beveled(shop, Vector3(0.58, 1.07, 0.78), Vector3(2.05, 0.08, 0.54), Color(0.76, 0.56, 0.34), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)

	# Janela iluminada quente + lampião da loja
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.84, 0.44)
	win_mat.emission_enabled = true
	win_mat.emission = Color(0.96, 0.72, 0.28)
	win_mat.emission_energy_multiplier = 1.15
	var win_bm := BoxMesh.new()
	win_bm.size = Vector3(0.84, 0.86, 0.08)
	var win_mi := MeshInstance3D.new()
	win_mi.mesh = win_bm
	win_mi.position = Vector3(-0.92, 1.38, 0.62)
	win_mi.material_override = win_mat
	shop.add_child(win_mi)

	_shop_lantern_light = OmniLight3D.new()
	_shop_lantern_light.position = Vector3(0.0, 1.92, 1.45)
	_shop_lantern_light.light_color = Color(1.0, 0.78, 0.40)
	_shop_lantern_light.light_energy = 0.35
	_shop_lantern_light.omni_range = 7.0
	shop.add_child(_shop_lantern_light)

func _build_player_house() -> void:
	# Casa do Pescador (Velho Oeste Fantasia — Wild Arms 2/3)
	var house := Node3D.new()
	house.name = "FishermanWesternHouse"
	var hy := _terrain_height(11.6, 5.4)
	house.position = Vector3(11.6, hy, 5.4)
	house.rotation_degrees.y = -62.0 # Frente (+Z local) voltada para a praça, fogueira e píer
	add_child(house)

	# 1. Fundação de pedra arenosa escalonada + degraus da varanda (+Z)
	var stone_st := SurfaceTool.new()
	stone_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_prism(stone_st, Vector3(0.0, 0.17, 0.15), 3.35, 3.16, 0.34, 8, Color(0.72, 0.47, 0.34), Color(0.84, 0.60, 0.42), PI * 0.125)
	stone_st.generate_normals()
	var plinth := MeshInstance3D.new()
	plinth.mesh = stone_st.commit()
	plinth.material_override = _make_toon_mat(Color.WHITE, Color(0.38, 0.30, 0.54), 0.24, 0.0, false, 3)
	house.add_child(plinth)

	_add_box_beveled(house, Vector3(0.0, 0.10, 2.55), Vector3(1.55, 0.18, 0.58), Color(0.72, 0.48, 0.34), Vector3.ZERO, Color(0.38, 0.30, 0.54), 3)
	_add_box_beveled(house, Vector3(0.0, 0.22, 2.15), Vector3(1.55, 0.20, 0.48), Color(0.78, 0.53, 0.37), Vector3.ZERO, Color(0.38, 0.30, 0.54), 3)

	# 2. Piso e vigas da varanda coberta (+Z = 1.4..2.2)
	_add_box_beveled(house, Vector3(0.0, 0.34, 1.56), Vector3(4.30, 0.10, 1.25), Color(0.62, 0.42, 0.26), Vector3.ZERO, Color(0.36, 0.29, 0.52), 1)
	# Corpo principal da casa (madeira ocre-castanho pintada à mão)
	_add_box_beveled(house, Vector3(0.0, 1.50, -0.25), Vector3(4.10, 2.30, 2.75), Color(0.74, 0.52, 0.33), Vector3.ZERO, Color(0.36, 0.29, 0.54), 1)

	# Empena triangular frontal/traseira para acompanhar o telhado de duas águas
	var gable_st := SurfaceTool.new()
	gable_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gz in [-1.62, 1.12]:
		var z_dir := -1.0 if gz < 0.0 else 1.0
		var v_l := Vector3(-2.05, 2.65, gz)
		var v_r := Vector3( 2.05, 2.65, gz)
		var v_t := Vector3( 0.00, 3.85, gz)
		gable_st.set_color(Color(0.76, 0.54, 0.35))
		if z_dir > 0.0:
			gable_st.add_vertex(v_l); gable_st.add_vertex(v_t); gable_st.add_vertex(v_r)
		else:
			gable_st.add_vertex(v_l); gable_st.add_vertex(v_r); gable_st.add_vertex(v_t)
	gable_st.generate_normals()
	var gables := MeshInstance3D.new()
	gables.mesh = gable_st.commit()
	gables.material_override = _make_toon_mat(Color.WHITE, Color(0.36, 0.29, 0.54), 0.22, 0.0, false, 1)
	house.add_child(gables)

	# Vigas estruturais externas escuras nos cantos e faixa horizontal
	for bx in [-2.02, 2.02]:
		for bz in [-1.58, 1.08]:
			_add_box_beveled(house, Vector3(bx, 1.50, bz), Vector3(0.20, 2.34, 0.20), Color(0.40, 0.25, 0.16), Vector3.ZERO, Color(0.34, 0.27, 0.50), 1)
	_add_box_beveled(house, Vector3(0.0, 2.64, -0.25), Vector3(4.24, 0.14, 2.88), Color(0.42, 0.26, 0.17), Vector3.ZERO, Color(0.34, 0.27, 0.50), 1)

	# 3. Telhado em duas águas inclinado (telhas terracota pintadas em aquarela) + beiral da varanda
	_add_box_beveled(house, Vector3(-1.26, 3.24, -0.25), Vector3(2.85, 0.16, 3.35), Color(0.64, 0.28, 0.22), Vector3(0.0, 0.0, 30.0), Color(0.36, 0.28, 0.52), 2)
	_add_box_beveled(house, Vector3( 1.26, 3.24, -0.25), Vector3(2.85, 0.16, 3.35), Color(0.64, 0.28, 0.22), Vector3(0.0, 0.0, -30.0), Color(0.36, 0.28, 0.52), 2)
	_add_box_beveled(house, Vector3(0.0, 3.92, -0.25), Vector3(0.28, 0.18, 3.42), Color(0.46, 0.24, 0.18), Vector3.ZERO, Color(0.36, 0.28, 0.52), 1)
	# Telhado da varanda frontal
	_add_box_beveled(house, Vector3(0.0, 2.28, 1.65), Vector3(4.45, 0.13, 1.38), Color(0.60, 0.27, 0.21), Vector3(14.0, 0.0, 0.0), Color(0.36, 0.28, 0.52), 2)

	# Colunas cilíndricas da varanda + guarda-corpo lateral
	var post_mat := _make_toon_mat(Color(0.50, 0.32, 0.20), Color(0.35, 0.28, 0.52), 0.20, 0.0, false, 1)
	for px in [-2.00, -0.82, 0.82, 2.00]:
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.10
		pm.height = 1.92
		pm.radial_segments = 10
		var col_m := MeshInstance3D.new()
		col_m.mesh = pm
		col_m.position = Vector3(px, 1.32, 2.10)
		col_m.material_override = post_mat
		house.add_child(col_m)
	_add_box_beveled(house, Vector3(-1.42, 0.92, 2.10), Vector3(1.16, 0.08, 0.09), Color(0.54, 0.35, 0.22), Vector3.ZERO, Color(0.36, 0.29, 0.52), 1)
	_add_box_beveled(house, Vector3( 1.42, 0.92, 2.10), Vector3(1.16, 0.08, 0.09), Color(0.54, 0.35, 0.22), Vector3.ZERO, Color(0.36, 0.29, 0.52), 1)

	# 4. Chaminé de pedra esculpida + anel de cobre
	_add_box_beveled(house, Vector3(1.58, 2.30, -0.92), Vector3(0.66, 3.65, 0.66), Color(0.62, 0.44, 0.36), Vector3.ZERO, Color(0.38, 0.30, 0.54), 3)
	_add_box_beveled(house, Vector3(1.58, 4.18, -0.92), Vector3(0.76, 0.16, 0.76), Color(0.58, 0.38, 0.26), Vector3.ZERO, Color(0.38, 0.30, 0.54))

	# 5. Porta de entrada com dobradiças/maçaneta de latão + moldura + janelas iluminadas
	_add_box_beveled(house, Vector3(0.0, 1.18, 1.15), Vector3(1.06, 1.66, 0.10), Color(0.42, 0.25, 0.16), Vector3.ZERO, Color(0.34, 0.27, 0.50), 1)
	_add_box_beveled(house, Vector3(0.0, 1.16, 1.17), Vector3(0.88, 1.54, 0.10), Color(0.58, 0.36, 0.21), Vector3.ZERO, Color(0.34, 0.27, 0.50), 1)
	_add_box_beveled(house, Vector3(0.30, 1.12, 1.24), Vector3(0.10, 0.10, 0.08), Color(0.86, 0.68, 0.28))

	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.85, 0.46)
	win_mat.emission_enabled = true
	win_mat.emission = Color(0.98, 0.74, 0.30)
	win_mat.emission_energy_multiplier = 1.18
	for wp in [
		{ "p": Vector3(-1.30, 1.48, 1.16), "s": Vector3(0.76, 0.78, 0.08), "f": Vector3(0.90, 0.92, 0.07) },
		{ "p": Vector3( 1.30, 1.48, 1.16), "s": Vector3(0.76, 0.78, 0.08), "f": Vector3(0.90, 0.92, 0.07) },
		{ "p": Vector3(-2.08, 1.52, -0.25), "s": Vector3(0.08, 0.78, 0.82), "f": Vector3(0.07, 0.92, 0.96) },
	]:
		_add_box_beveled(house, wp.p, wp.f, Color(0.40, 0.24, 0.16), Vector3.ZERO, Color(0.36, 0.28, 0.52), 1)
		var wbm := BoxMesh.new()
		wbm.size = wp.s
		var wmi := MeshInstance3D.new()
		wmi.mesh = wbm
		wmi.position = wp.p
		wmi.material_override = win_mat
		house.add_child(wmi)

	# Banco rústico e baú de equipamentos na varanda
	_add_box_beveled(house, Vector3(-1.42, 0.56, 1.58), Vector3(0.95, 0.26, 0.38), Color(0.68, 0.45, 0.27), Vector3.ZERO, Color(0.36, 0.28, 0.52), 1)
	_add_box_beveled(house, Vector3( 1.45, 0.58, 1.55), Vector3(0.58, 0.38, 0.42), Color(0.54, 0.34, 0.20), Vector3(0.0, -12.0, 0.0), Color(0.36, 0.28, 0.52), 1)

	# Lampião da varanda da casa
	var hl_m := CylinderMesh.new()
	hl_m.top_radius = 0.08
	hl_m.bottom_radius = 0.10
	hl_m.height = 0.20
	var hl := MeshInstance3D.new()
	hl.mesh = hl_m
	hl.position = Vector3(-0.82, 1.94, 2.20)
	hl.material_override = win_mat
	house.add_child(hl)

	_house_lantern_light = OmniLight3D.new()
	_house_lantern_light.position = hl.position
	_house_lantern_light.light_color = Color(1.0, 0.78, 0.38)
	_house_lantern_light.light_energy = 0.35
	_house_lantern_light.omni_range = 7.5
	house.add_child(_house_lantern_light)

func _build_campfire_spot() -> void:
	var camp := Node3D.new()
	camp.name = "FrontierCampfire"
	var cy := _terrain_height(7.8, 4.2)
	camp.position = Vector3(7.8, cy, 4.2)
	add_child(camp)

	var ring_st := SurfaceTool.new()
	ring_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(9):
		var a := (TAU * float(i)) / 9.0
		_add_tapered_prism(ring_st, Vector3(cos(a) * 0.62, 0.12, sin(a) * 0.62), 0.22, 0.16, 0.24, 6, Color(0.45, 0.42, 0.44), Color(0.62, 0.58, 0.58), a)
	ring_st.generate_normals()
	var stones := MeshInstance3D.new()
	stones.mesh = ring_st.commit()
	stones.material_override = _make_toon_mat(Color.WHITE, Color(0.35, 0.30, 0.52), 0.14)
	camp.add_child(stones)

	var fire_mat := StandardMaterial3D.new()
	fire_mat.albedo_color = Color(1.0, 0.65, 0.18)
	fire_mat.emission_enabled = true
	fire_mat.emission = Color(1.0, 0.48, 0.10)
	fire_mat.emission_energy_multiplier = 2.8
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.26
	cone.height = 0.52
	var flame := MeshInstance3D.new()
	flame.mesh = cone
	flame.position = Vector3(0.0, 0.32, 0.0)
	flame.material_override = fire_mat
	camp.add_child(flame)

	_campfire_light = OmniLight3D.new()
	_campfire_light.position = Vector3(0.0, 0.65, 0.0)
	_campfire_light.light_color = Color(1.0, 0.62, 0.24)
	_campfire_light.light_energy = 2.0
	_campfire_light.omni_range = 8.0
	camp.add_child(_campfire_light)

func _build_starter_boat() -> void:
	# Barco artesanal com casco curvo (proa afilada, popa larga, bancos e lampião) — zero caixas!
	_boat_pivot = Node3D.new()
	_boat_pivot.name = "StarterWoodenSkiff"
	_boat_pivot.position = _boat_base_pos
	_boat_pivot.rotation.y = _boat_base_yaw
	add_child(_boat_pivot)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Seções transversais ao longo do eixo Z (-Z = proa, +Z = popa)
	var sections := [
		{ "z": -1.65, "w": 0.05, "bw": 0.02, "keel": 0.02, "gun": 0.52 },
		{ "z": -1.05, "w": 0.48, "bw": 0.26, "keel": -0.14, "gun": 0.44 },
		{ "z": -0.20, "w": 0.78, "bw": 0.52, "keel": -0.20, "gun": 0.38 },
		{ "z":  0.75, "w": 0.80, "bw": 0.54, "keel": -0.20, "gun": 0.38 },
		{ "z":  1.48, "w": 0.62, "bw": 0.42, "keel": -0.12, "gun": 0.42 },
	]
	var hull_out := Color(0.68, 0.43, 0.25)
	var hull_keel := Color(0.46, 0.28, 0.17)
	var hull_in := Color(0.80, 0.58, 0.36)

	for i in range(sections.size() - 1):
		var s0 = sections[i]
		var s1 = sections[i + 1]
		var pts0 := [
			Vector3(-s0.w, s0.gun, s0.z),
			Vector3(-s0.bw, s0.keel + 0.08, s0.z),
			Vector3(0.0, s0.keel, s0.z),
			Vector3(s0.bw, s0.keel + 0.08, s0.z),
			Vector3(s0.w, s0.gun, s0.z),
		]
		var pts1 := [
			Vector3(-s1.w, s1.gun, s1.z),
			Vector3(-s1.bw, s1.keel + 0.08, s1.z),
			Vector3(0.0, s1.keel, s1.z),
			Vector3(s1.bw, s1.keel + 0.08, s1.z),
			Vector3(s1.w, s1.gun, s1.z),
		]
		var cols := [hull_out, hull_keel, hull_keel, hull_keel, hull_out]
		for j in range(4):
			# Face externa (sentido horário visto de fora)
			st.set_color(cols[j]); st.add_vertex(pts0[j])
			st.set_color(cols[j]); st.add_vertex(pts1[j])
			st.set_color(cols[j + 1]); st.add_vertex(pts0[j + 1])
			st.set_color(cols[j + 1]); st.add_vertex(pts0[j + 1])
			st.set_color(cols[j]); st.add_vertex(pts1[j])
			st.set_color(cols[j + 1]); st.add_vertex(pts1[j + 1])
			# Face interna (voltada para cima dentro do barco)
			st.set_color(hull_in); st.add_vertex(pts0[j] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts0[j + 1] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts1[j] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts0[j + 1] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts1[j + 1] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts1[j] + Vector3(0.0, 0.04, 0.0))

	st.generate_normals()
	var hull := MeshInstance3D.new()
	hull.mesh = st.commit()
	hull.material_override = _make_toon_mat(Color.WHITE, Color(0.36, 0.30, 0.56), 0.22, 0.0, false, 1)
	_boat_pivot.add_child(hull)

	# Banco de popa, convés central e pequeno leme
	_add_box_beveled(_boat_pivot, Vector3(0.0, 0.12, 0.25), Vector3(1.10, 0.07, 1.35), Color(0.75, 0.54, 0.34), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	_add_box_beveled(_boat_pivot, Vector3(0.0, 0.28, 1.05), Vector3(1.18, 0.08, 0.36), Color(0.66, 0.42, 0.24), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	_add_box_beveled(_boat_pivot, Vector3(0.0, 0.05, 1.62), Vector3(0.08, 0.42, 0.32), Color(0.50, 0.30, 0.18), Vector3(-12.0, 0.0, 0.0), Color(0.38, 0.32, 0.56), 1)

func _apply_toon_recursive(node: Node, _wind_amp: float) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var m: MeshInstance3D = node
		for s in range(m.mesh.get_surface_count()):
			var src_mat := m.get_active_material(s)
			var mat := ShaderMaterial.new()
			mat.shader = _toon_shader
			if src_mat is BaseMaterial3D:
				var bm: BaseMaterial3D = src_mat
				mat.set_shader_parameter("base_color", bm.albedo_color)
				if bm.albedo_texture != null:
					mat.set_shader_parameter("albedo_tex", bm.albedo_texture)
					mat.set_shader_parameter("use_texture", true)
					mat.set_shader_parameter("use_triplanar", false)
			mat.set_shader_parameter("shadow_tint", Color(0.38, 0.32, 0.56))
			mat.set_shader_parameter("hatch_strength", 0.20)
			m.set_surface_override_material(s, mat)
	for child in node.get_children():
		_apply_toon_recursive(child, _wind_amp)

func _spawn_glb_item(file_name: String, pos: Vector3, scale_v: float, yaw_deg: float, wind_amp := 0.0, sink_offset := -0.06) -> void:
	var path := "res://assets/models/%s" % file_name
	if not ResourceLoader.exists(path):
		return
	var res := load(path)
	if res is PackedScene:
		var ps: PackedScene = res
		var inst := ps.instantiate() as Node3D
		if inst == null:
			return
		inst.position = Vector3(pos.x, pos.y + sink_offset, pos.z)
		inst.scale = Vector3.ONE * scale_v
		inst.rotation_degrees.y = yaw_deg
		add_child(inst)
		_apply_toon_recursive(inst, wind_amp)

func _spawn_glb_nature() -> void:
	# Rochas reais (.glb) nas margens, falésias E submersas sob a água cristalina
	var rocks := [
		{ "f": "Rock_1.glb", "x": 3.4,  "z": -1.8, "s": 0.95, "y": 24.0 },
		{ "f": "Rock_3.glb", "x": 2.9,  "z": 6.4,  "s": 1.10, "y": 110.0 },
		{ "f": "Rock_5.glb", "x": 12.6, "z": 1.8,  "s": 1.25, "y": 65.0 },
		{ "f": "Rock_4.glb", "x": -1.8, "z": -1.2, "s": 0.85, "y": 42.0 }, # Submersa no raso (visível por refração!)
		{ "f": "Rock_6.glb", "x": -5.6, "z": 2.8,  "s": 1.15, "y": 15.0 }, # Submersa criando anel de profundidade
		{ "f": "Rock_2.glb", "x": 7.6,  "z": -7.8, "s": 1.35, "y": 80.0 },
		{ "f": "Rock_7.glb", "x": 13.8, "z": -6.0, "s": 1.20, "y": 140.0 },
	]
	for r in rocks:
		_spawn_glb_item(r.f, Vector3(r.x, _terrain_height(r.x, r.z), r.z), r.s, r.y, 0.0, -0.08)

	# Cactos, suculentas e arbustos com vento estilizado no planalto
	var plants := [
		{ "f": "Cactus_1.glb", "x": 3.8,  "z": -6.4, "s": 1.10, "y": 18.0, "w": 0.0 },
		{ "f": "Cactus_3.glb", "x": 16.5, "z": 1.8,  "s": 1.15, "y": 95.0, "w": 0.0 },
		{ "f": "CactusFlowers_5.glb", "x": 4.9, "z": 7.9, "s": 0.95, "y": 40.0, "w": 0.02 },
		{ "f": "Bush_1.glb",   "x": 4.6,  "z": -2.6, "s": 1.05, "y": 35.0, "w": 0.045 },
		{ "f": "Bush_2.glb",   "x": 15.2, "z": 3.6,  "s": 1.15, "y": 130.0,"w": 0.045 },
		{ "f": "Grass.glb",    "x": 4.9,  "z": 1.6,  "s": 1.15, "y": 10.0, "w": 0.065 },
		{ "f": "Grass.glb",    "x": 8.6,  "z": 0.4,  "s": 1.05, "y": 75.0, "w": 0.065 },
		{ "f": "Plant_2.glb",  "x": 8.4,  "z": -5.6, "s": 1.00, "y": 50.0, "w": 0.04 },
		{ "f": "Plant_4.glb",  "x": 10.2, "z": 1.8,  "s": 0.95, "y": 25.0, "w": 0.04 },
	]
	for p in plants:
		_spawn_glb_item(p.f, Vector3(p.x, _terrain_height(p.x, p.z), p.z), p.s, p.y, p.w, -0.03)

func _load_audio_opt(file_name: String) -> AudioStream:
	var path: String = "res://assets/audio/%s" % file_name
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream

func _setup_gameplay_systems() -> void:
	_step_player = AudioStreamPlayer.new()
	_step_player.volume_db = -13.0
	add_child(_step_player)

	for i in range(1, 5):
		var ws: AudioStream = _load_audio_opt("step_wood_%d.ogg" % i)
		if ws != null:
			_step_wood_streams.append(ws)
		var ss: AudioStream = _load_audio_opt("step_sand_%d.ogg" % i)
		if ss != null:
			_step_sand_streams.append(ss)

	var terrain_cb: Callable = Callable(self, "_terrain_height")
	var wave_cb: Callable = Callable(self, "_sample_wave_height")

	_camp = CampLandmarksScript.new() as CampLandmarks
	_camp.name = "CampLandmarks"
	add_child(_camp)
	_camp.setup(_toon_shader, terrain_cb, _tex_wood, _tex_stone, _tex_shingles, _tex_awning, _tex_ruin)

	_player = PlayerCtrlScript.new() as PlayerController
	_player.name = "PlayableAngler"
	add_child(_player)
	_player.setup(terrain_cb, _toon_shader)
	_player.pos = Vector3(5.6, _terrain_height(5.6, 3.5), 3.5)
	_player.yaw = -PI * 0.5
	_player.position = _player.pos
	_player.rotation.y = _player.yaw
	_player.step_sfx_requested.connect(_on_player_step)

	var colliders: Array = [
		{"type": "circle", "x": 9.8, "z": -3.3, "r": 2.15}, # Bait Shop
		{"type": "circle", "x": 11.9, "z": 5.4, "r": 2.35}, # House Cabin
		{"type": "circle", "x": 12.6, "z": 5.8, "r": 1.85}, # House Rear
		{"type": "circle", "x": 7.8, "z": 4.2, "r": 1.05},  # Campfire
		{"type": "circle", "x": -0.02, "z": 2.45, "r": 0.25}, # Pier Lantern Post
	]
	for cc in _camp.get_colliders():
		colliders.append(cc)
	_player.set_colliders(colliders)

	_lake_props = WorldLakePropsScript.new() as WorldLakeProps
	_lake_props.name = "WorldLakeProps"
	add_child(_lake_props)
	_lake_props.setup(
		_toon_shader,
		_waterfall_shader,
		_tex_ruin,
		_tex_cliff,
		_tex_wood,
		wave_cb,
		_load_audio_opt("ark_gear_2.ogg"),
		_load_audio_opt("splash_big.ogg"),
		_load_audio_opt("ether_crystal_2.ogg"),
		_load_audio_opt("fish_bucket_2.ogg"),
		_load_audio_opt("waterfall.ogg")
	)
	_lake_props.golem_awakened.connect(_on_golem_awakened)
	_lake_props.cinematic_focus_requested.connect(_on_cinematic_focus)
	_lake_props.collectible_picked.connect(_on_collectible_picked)

	var water_lap_stream: AudioStream = _load_audio_opt("water_lap.ogg")
	if water_lap_stream != null and "loop" in water_lap_stream:
		water_lap_stream.set("loop", true)

	_boat_ctrl = BoatCtrlScript.new() as BoatController
	_boat_ctrl.name = "BoatController"
	add_child(_boat_ctrl)
	_boat_ctrl.setup(_boat_pivot, wave_cb, terrain_cb, _toon_shader, water_lap_stream, _load_audio_opt("ark_gear_1.ogg"))
	_boat_ctrl.set_obstacles(_lake_props.get_boat_obstacles())

	_fishing = FishingSysScript.new() as FishingSystem
	_fishing.name = "FishingSystem"
	add_child(_fishing)
	_fishing.setup(
		_toon_shader,
		wave_cb,
		terrain_cb,
		_load_audio_opt("splash_small.ogg"),
		_load_audio_opt("splash_big.ogg"),
		_load_audio_opt("ether_crystal_1.ogg"),
		_load_audio_opt("fish_bucket_1.ogg")
	)
	_fishing.fish_caught.connect(_on_fish_caught)

func _on_player_step(on_wood: bool) -> void:
	if _step_player == null:
		return
	var pool: Array[AudioStream] = _step_wood_streams if on_wood else _step_sand_streams
	if pool.is_empty():
		return
	_step_player.stream = pool[randi() % pool.size()]
	_step_player.pitch_scale = randf_range(0.94, 1.08)
	_step_player.play()

func _on_fish_caught(species_name: String, length_cm: int, coins_earned: int, is_record: bool) -> void:
	var rec_tag: String = "  * NOVO RECORDE!" if is_record else ""
	_toast_text = "CAPTURA! %s — %d cm  (+%d Gella na loja)%s" % [species_name, length_cm, coins_earned, rec_tag]
	_toast_timer = 4.2

func _on_golem_awakened() -> void:
	_toast_text = "O Golem Ancestral despertou! Passagem antiga revelada no lago."
	_toast_timer = 4.5

func _on_cinematic_focus(target_pos: Vector3, active: bool) -> void:
	_cinematic_active = active
	_cinematic_target = target_pos

func _on_collectible_picked(kind: String, label: String, count_now: int, max_count: int) -> void:
	var prefix: String = "FRAGMENTO" if kind == "fragment" else "TÁBUA"
	_toast_text = "%s COLETADO: %s (%d/%d)" % [prefix, label, count_now, max_count]
	_toast_timer = 3.5

func _setup_ambient_audio() -> void:
	var tracks := [
		{ "file": "wind.ogg",      "db": -16.0 },
		{ "file": "water_lap.ogg", "db": -14.0 },
		{ "file": "campfire.ogg",  "db": -19.0 },
	]
	for tr in tracks:
		var path := "res://assets/audio/%s" % tr.file
		if not ResourceLoader.exists(path):
			continue
		var stream := load(path) as AudioStream
		if stream != null:
			if "loop" in stream:
				stream.set("loop", true)
			var asp := AudioStreamPlayer.new()
			asp.stream = stream
			asp.volume_db = tr.db
			asp.autoplay = true
			add_child(asp)

func _make_hud_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	return sb

func _setup_hud() -> void:
	var cl: CanvasLayer = CanvasLayer.new()
	add_child(cl)

	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.08, 0.09, 0.14, 0.80), Color(0.84, 0.66, 0.34, 0.92)))
	cl.add_child(panel)

	_hud_label = Label.new()
	_hud_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84))
	_hud_label.add_theme_font_size_override("font_size", 14)
	panel.add_child(_hud_label)

	# Bottom-center interaction / fishing / toast prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -320
	_prompt_panel.offset_right = 320
	_prompt_panel.offset_top = -74
	_prompt_panel.offset_bottom = -20
	_prompt_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.09, 0.10, 0.16, 0.86), Color(0.90, 0.72, 0.36, 0.95)))
	cl.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.82))
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_panel.add_child(_prompt_label)

	# SINC Fishing Battle HUD
	_battle_panel = PanelContainer.new()
	_battle_panel.anchor_left = 0.5
	_battle_panel.anchor_right = 0.5
	_battle_panel.anchor_top = 1.0
	_battle_panel.anchor_bottom = 1.0
	_battle_panel.offset_left = -260
	_battle_panel.offset_right = 260
	_battle_panel.offset_top = -170
	_battle_panel.offset_bottom = -84
	_battle_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.12, 0.08, 0.16, 0.90), Color(0.30, 0.92, 0.86, 0.95)))
	_battle_panel.visible = false
	cl.add_child(_battle_panel)

	var b_vb: VBoxContainer = VBoxContainer.new()
	b_vb.add_theme_constant_override("separation", 6)
	_battle_panel.add_child(b_vb)

	_battle_label = Label.new()
	_battle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_battle_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	_battle_label.add_theme_font_size_override("font_size", 16)
	b_vb.add_child(_battle_label)

	_battle_bar = ProgressBar.new()
	_battle_bar.min_value = 0.0
	_battle_bar.max_value = 100.0
	_battle_bar.custom_minimum_size = Vector2(460, 22)
	b_vb.add_child(_battle_bar)

	# Interactive Bait Shop Modal
	_shop_panel = PanelContainer.new()
	_shop_panel.anchor_left = 0.5
	_shop_panel.anchor_right = 0.5
	_shop_panel.anchor_top = 0.5
	_shop_panel.anchor_bottom = 0.5
	_shop_panel.offset_left = -270
	_shop_panel.offset_right = 270
	_shop_panel.offset_top = -185
	_shop_panel.offset_bottom = 185
	_shop_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.09, 0.08, 0.12, 0.94), Color(0.88, 0.66, 0.30, 0.98)))
	_shop_panel.visible = false
	cl.add_child(_shop_panel)

	var s_vb: VBoxContainer = VBoxContainer.new()
	s_vb.add_theme_constant_override("separation", 12)
	_shop_panel.add_child(s_vb)

	var s_title: Label = Label.new()
	s_title.text = "LOJA DE ISCAS DA FRONTEIRA"
	s_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.40))
	s_title.add_theme_font_size_override("font_size", 19)
	s_vb.add_child(s_title)

	_shop_info_label = Label.new()
	_shop_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shop_info_label.custom_minimum_size = Vector2(480, 220)
	_shop_info_label.add_theme_color_override("font_color", Color(0.94, 0.91, 0.82))
	_shop_info_label.add_theme_font_size_override("font_size", 15)
	s_vb.add_child(_shop_info_label)

	var s_hb: HBoxContainer = HBoxContainer.new()
	s_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	s_hb.add_theme_constant_override("separation", 16)
	s_vb.add_child(s_hb)

	var btn_sell: Button = Button.new()
	btn_sell.text = "Vender Todos os Peixes"
	btn_sell.pressed.connect(_on_sell_bag_pressed)
	s_hb.add_child(btn_sell)

	var btn_close: Button = Button.new()
	btn_close.text = "Fechar [E / Esc]"
	btn_close.pressed.connect(_close_shop_modal)
	s_hb.add_child(btn_close)

	# Universal Info / Bestiary / NPC Dialogue Modal
	_info_panel = PanelContainer.new()
	_info_panel.anchor_left = 0.5
	_info_panel.anchor_right = 0.5
	_info_panel.anchor_top = 0.5
	_info_panel.anchor_bottom = 0.5
	_info_panel.offset_left = -280
	_info_panel.offset_right = 280
	_info_panel.offset_top = -180
	_info_panel.offset_bottom = 180
	_info_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.08, 0.09, 0.14, 0.94), Color(0.32, 0.88, 0.84, 0.96)))
	_info_panel.visible = false
	cl.add_child(_info_panel)

	var i_vb: VBoxContainer = VBoxContainer.new()
	i_vb.add_theme_constant_override("separation", 12)
	_info_panel.add_child(i_vb)

	_info_title_label = Label.new()
	_info_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_title_label.add_theme_color_override("font_color", Color(0.40, 0.95, 0.88))
	_info_title_label.add_theme_font_size_override("font_size", 19)
	i_vb.add_child(_info_title_label)

	_info_body_label = Label.new()
	_info_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_body_label.custom_minimum_size = Vector2(500, 220)
	_info_body_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86))
	_info_body_label.add_theme_font_size_override("font_size", 15)
	i_vb.add_child(_info_body_label)

	var i_hb: HBoxContainer = HBoxContainer.new()
	i_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	i_hb.add_theme_constant_override("separation", 14)
	i_vb.add_child(i_hb)

	_shipyard_action_btn = Button.new()
	_shipyard_action_btn.text = "Montar / Equipar Barco Turbo"
	_shipyard_action_btn.visible = false
	_shipyard_action_btn.pressed.connect(_on_shipyard_action_pressed)
	i_hb.add_child(_shipyard_action_btn)

	var btn_info_close: Button = Button.new()
	btn_info_close.text = "Fechar [E / Esc]"
	btn_info_close.pressed.connect(_close_info_modal)
	i_hb.add_child(btn_info_close)

	_refresh_hud()

func _refresh_shop_text() -> void:
	if _shop_info_label == null or _fishing == null:
		return
	var txt: String = "Saldo: %d Gella   |   Peixes na Sacola: %d\n\n" % [_fishing.coins, _fishing.caught_bag.size()]
	if _fishing.caught_bag.is_empty():
		txt += "Sacola vazia — pesque no píer ou de barco com [Q] + Mouse!\n"
	else:
		var total_v: int = 0
		for item in _fishing.caught_bag:
			var it: Dictionary = item
			var v: int = int(it.get("value", 0))
			total_v += v
			txt += "- %s (%d cm) -- %d Gella\n" % [str(it.get("name", "Peixe")), int(it.get("length_cm", 0)), v]
		txt += "\nValor total da sacola: +%d Gella\n" % total_v
	if not _fishing.records.is_empty():
		txt += "\nRecordes do Cânion:\n"
		for k in _fishing.records.keys():
			txt += "  * %s: %d cm\n" % [str(k), int(_fishing.records[k])]
	_shop_info_label.text = txt

func _on_sell_bag_pressed() -> void:
	if _fishing == null:
		return
	var res: Dictionary = _fishing.sell_all_bag()
	var cnt: int = int(res.get("count", 0))
	var tot: int = int(res.get("total", 0))
	if cnt > 0:
		_toast_text = "Vendeu %d peixe(s) por +%d Gella!" % [cnt, tot]
		_toast_timer = 3.5
	else:
		_toast_text = "Nenhum peixe na sacola para vender."
		_toast_timer = 2.5
	_refresh_shop_text()

func _close_shop_modal() -> void:
	_shop_modal_open = false
	if _shop_panel != null:
		_shop_panel.visible = false

func _open_info_modal(title: String, body: String, show_shipyard: bool = false) -> void:
	_info_modal_open = true
	if _info_title_label != null:
		_info_title_label.text = title
	if _info_body_label != null:
		_info_body_label.text = body
	if _shipyard_action_btn != null:
		_shipyard_action_btn.visible = show_shipyard
		if show_shipyard and _boat_ctrl != null:
			_shipyard_action_btn.text = ("Alternar p/ Barco Madeira" if _boat_ctrl.is_turbo_mode else "Equipar Barco Turbo (2 Turbinas)")
	if _info_panel != null:
		_info_panel.visible = true

func _close_info_modal() -> void:
	_info_modal_open = false
	if _info_panel != null:
		_info_panel.visible = false

func _on_shipyard_action_pressed() -> void:
	if _boat_ctrl == null:
		return
	_boat_ctrl.turbo_unlocked = true
	_boat_ctrl.set_turbo_mode(not _boat_ctrl.is_turbo_mode)
	_toast_text = "Barco Turbo (2 Turbinas) equipado! Use [B] para alternar." if _boat_ctrl.is_turbo_mode else "Barco Artesanal equipado!"
	_toast_timer = 3.5
	_close_info_modal()

func _get_context_action() -> Dictionary:
	if _player == null or _boat_ctrl == null:
		return {"action": "", "label": ""}
	if _player.is_on_boat:
		if _lake_props != null:
			if _lake_props.golem_state == WorldLakeProps.GolemState.SLEEPING:
				if Vector2(_player.pos.x - WorldLakeProps.LEVER_POS.x, _player.pos.z - WorldLakeProps.LEVER_POS.z).length() < 4.8:
					return {"action": "LEVER", "label": "[E] Acionar Alavanca Ancestral (Despertar Golem)"}
			var frag_p: String = _lake_props.get_nearest_fragment_prompt(_player.pos)
			if frag_p != "":
				return {"action": "FRAGMENT", "label": frag_p}
			if Vector2(_player.pos.x - WorldLakeProps.WATERFALL_POS.x, _player.pos.z - (WorldLakeProps.WATERFALL_POS.z + 3.2)).length() < 4.6:
				if _boat_ctrl.is_turbo_mode:
					return {"action": "WATERFALL", "label": "[E] Acionar Turbinas na Cachoeira (Subida p/ Área 2.0)"}
				return {"action": "WATERFALL_LOCKED", "label": "Cachoeira Norte — Requer Barco Turbo (2 Turbinas) no Estaleiro"}
			if Vector2(_player.pos.x - WorldLakeProps.SOUTH_PORTAL_POS.x, _player.pos.z - WorldLakeProps.SOUTH_PORTAL_POS.z).length() < 4.4:
				return {"action": "SOUTH_PORTAL", "label": "[E] Portal Sul — Passagem para Área 1.1 (Santuário do Sino)"}
		var d_pier: float = Vector2(_player.pos.x - 1.2, _player.pos.z - 3.5).length()
		if d_pier < 4.8:
			return {"action": "DISEMBARK", "label": "[E] Desembarcar no Píer   |   [Q] Vara   |   WASD: Navegar"}
		return {"action": "", "label": "[Q] Vara   |   [B] Trocar Barco   |   WASD: Navegar no Lago"}
	if _player.pos.distance_to(_boat_ctrl.pos) < 3.9:
		return {"action": "BOARD", "label": "[E] Embarcar no Barco   |   [Q] Pescar do Píer"}
	if Vector2(_player.pos.x - 9.4, _player.pos.z - (-2.6)).length() < 3.5:
		return {"action": "SHOP", "label": "[E] Loja de Iscas (Vender Peixes & Recordes)"}
	if Vector2(_player.pos.x - 9.8, _player.pos.z - 6.2).length() < 3.3:
		return {"action": "REST", "label": "[E] Descansar na Casa (Mudar Dia / Tarde / Noite)"}
	if Vector2(_player.pos.x - CampLandmarks.ARK_POS.x, _player.pos.z - CampLandmarks.ARK_POS.z).length() < 3.1:
		return {"action": "ARK", "label": "[E] Falar com ARK (Golem de Missões)"}
	if Vector2(_player.pos.x - CampLandmarks.VESPER_POS.x, _player.pos.z - CampLandmarks.VESPER_POS.z).length() < 2.9:
		return {"action": "VESPER", "label": "[E] Falar com Vesper (Cartógrafo)"}
	if Vector2(_player.pos.x - CampLandmarks.BESTIARY_POS.x, _player.pos.z - CampLandmarks.BESTIARY_POS.z).length() < 2.8:
		return {"action": "BESTIARY", "label": "[E] Consultar Estante do Bestiário"}
	if Vector2(_player.pos.x - CampLandmarks.SHIPYARD_POS.x, _player.pos.z - CampLandmarks.SHIPYARD_POS.z).length() < 3.1:
		return {"action": "SHIPYARD", "label": "[E] Estaleiro (Construir / Equipar Barco Turbo)"}
	return {"action": "", "label": ""}

func _refresh_hud() -> void:
	if _hud_label == null or _player == null or _fishing == null:
		return
	var phases := ["Dia Dourado", "Entardecer WA3", "Noite na Fronteira"]
	var boat_tag: String = "Barco Turbo" if (_boat_ctrl != null and _boat_ctrl.is_turbo_mode) else "Barco"
	var mode_str: String = boat_tag if _player.is_on_boat else ("Vara Equipada" if _player.is_fishing_equipped else "A Pé")
	var cam_str: String = "Livre [1-5]" if _free_cam_mode else "Seguir"
	var pl_cnt: int = _lake_props.planks_collected if _lake_props != null else 0
	var fr_cnt: int = _lake_props.fragments_collected if _lake_props != null else 0
	_hud_label.text = (
		"WILD WATERS • FILGAIA  |  %d Gella  |  Sacola: %d  |  Bestiário: %d/4  |  Tábuas: %d/6  |  Frag: %d/10  |  FPS: %d\n"
		+ "Modo: %s | WASD: Mover/Navegar | [Q]: Vara | [E]: Interagir | [B]: Barco | [F9]: Reset Golem | [C]: %s | [T]: %s"
	) % [_fishing.coins, _fishing.caught_bag.size(), _fishing.records.size(), pl_cnt, fr_cnt, Engine.get_frames_per_second(), mode_str, cam_str, phases[_phase_idx]]

	# Battle HUD
	var in_battle: bool = _fishing.current_state == FishingSystem.State.BATTLE
	_battle_panel.visible = in_battle
	if in_battle:
		var sp_name: String = str(_fishing.hooked_species.get("name", "Peixe"))
		_battle_label.text = "FISGADO: %s!   Aperte [%s] para Puxar (ou segure Clique/Espaço)" % [sp_name, _fishing.battle_prompt]
		_battle_bar.value = _fishing.battle_sinc

	# Prompt / Toast banner
	var ptxt: String = ""
	if _toast_timer > 0.0:
		ptxt = _toast_text
	elif _fishing.current_state == FishingSystem.State.BITE:
		ptxt = "! FISGADA !  Clique Esquerdo ou Espaço AGORA!"
	elif _fishing.current_state == FishingSystem.State.CHARGING:
		ptxt = "Carregando Arremesso... %d%% (Solte para lançar)" % int(_fishing.charge_power * 100.0)
	elif _fishing.current_state == FishingSystem.State.WAITING:
		ptxt = "Isca na água... Aguarde o '!' (Clique / Espaço para recolher)"
	elif _player.is_fishing_equipped and _fishing.current_state == FishingSystem.State.IDLE:
		var ctx_f: Dictionary = _get_context_action()
		var base_hint: String = "Mire na água com o Mouse e segure Clique / Espaço para arremessar ([Q] Guardar)"
		ptxt = ("%s   •   %s" % [str(ctx_f["label"]), base_hint]) if str(ctx_f["action"]) != "" else base_hint
	else:
		var ctx: Dictionary = _get_context_action()
		ptxt = str(ctx["label"])

	_prompt_panel.visible = ptxt != ""
	if ptxt != "":
		_prompt_label.text = ptxt

func _apply_time_phase(idx: int) -> void:
	_phase_idx = posmod(idx, 3)
	var env := _world_env.environment
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
	if _phase_idx == 0:
		_sun.light_color = Color(1.0, 0.92, 0.78)
		_sun.light_energy = 1.05
		_sun.rotation_degrees = Vector3(-42.0, 132.0, 0.0)
		env.ambient_light_color = Color(0.46, 0.40, 0.68)
		env.ambient_light_energy = 0.34
		env.fog_light_color = Color(0.86, 0.70, 0.54)
		sky_mat.sky_top_color = Color(0.24, 0.48, 0.80)
		sky_mat.sky_horizon_color = Color(0.92, 0.74, 0.54)
	elif _phase_idx == 1:
		_sun.light_color = Color(1.0, 0.62, 0.34)
		_sun.light_energy = 0.92
		_sun.rotation_degrees = Vector3(-19.0, 108.0, 0.0)
		env.ambient_light_color = Color(0.48, 0.32, 0.60)
		env.ambient_light_energy = 0.32
		env.fog_light_color = Color(0.88, 0.52, 0.38)
		sky_mat.sky_top_color = Color(0.24, 0.20, 0.46)
		sky_mat.sky_horizon_color = Color(0.92, 0.52, 0.32)
	else:
		_sun.light_color = Color(0.55, 0.68, 0.98)
		_sun.light_energy = 0.32
		_sun.rotation_degrees = Vector3(-48.0, -52.0, 0.0)
		env.ambient_light_color = Color(0.22, 0.26, 0.48)
		env.ambient_light_energy = 0.30
		env.fog_light_color = Color(0.12, 0.16, 0.28)
		sky_mat.sky_top_color = Color(0.05, 0.08, 0.18)
		sky_mat.sky_horizon_color = Color(0.14, 0.20, 0.36)
	var lantern_k := 1.65 if _phase_idx == 2 else (0.85 if _phase_idx == 1 else 0.32)
	if _pier_lantern_light: _pier_lantern_light.light_energy = lantern_k
	if _shop_lantern_light: _shop_lantern_light.light_energy = lantern_k
	if _house_lantern_light: _house_lantern_light.light_energy = lantern_k
	if _campfire_light: _campfire_light.light_energy = lantern_k * 1.25
	if _camp != null:
		_camp.set_phase_lighting(_phase_idx)

func _apply_camera_preset(idx: int) -> void:
	if idx < 0 or idx >= CAMERA_PRESETS.size():
		return
	var p: Dictionary = CAMERA_PRESETS[idx]
	_cam_target = p.target
	_cam_yaw = deg_to_rad(p.yaw)
	_cam_pitch = deg_to_rad(p.pitch)
	_cam_dist = p.dist

func _sample_wave_height(wx: float, wz: float, t: float) -> float:
	var wt := t * 1.15
	var d1 := Vector2(0.85, 0.52).normalized()
	var d2 := Vector2(-0.62, 0.78).normalized()
	var d3 := Vector2(0.20, -0.98).normalized()
	var amp := 0.048
	var p1 := wx * d1.x * 0.72 + wz * d1.y * 0.72 + wt * 1.4
	var p2 := wx * d2.x * 1.15 + wz * d2.y * 1.15 - wt * 1.8
	var p3 := wx * d3.x * 1.85 + wz * d3.y * 1.85 + wt * 2.3
	return sin(p1) * amp + sin(p2) * (amp * 0.55) + sin(p3) * (amp * 0.30)

func _handle_interact_key() -> void:
	if _shop_modal_open:
		_close_shop_modal()
		return
	if _info_modal_open:
		_close_info_modal()
		return
	if _fishing.current_state != FishingSystem.State.IDLE:
		return
	var ctx: Dictionary = _get_context_action()
	var act: String = str(ctx.get("action", ""))
	if act == "BOARD":
		_player.is_on_boat = true
		_player.update_on_boat(0.016, _boat_ctrl.get_seat_world_position(), _boat_ctrl.yaw + PI)
		_toast_text = "Embarcou! Use WASD para navegar pelo cânion ou [Q] para pescar."
		_toast_timer = 3.2
	elif act == "DISEMBARK":
		_player.is_on_boat = false
		_player.pos = Vector3(1.8, 0.60, 3.5)
		_player.position = _player.pos
		_toast_text = "Desembarcou no píer!"
		_toast_timer = 2.2
	elif act == "LEVER" and _lake_props != null:
		if _lake_props.trigger_golem_awakening():
			_toast_text = "Alavanca acionada! Algo colossal desperta sob o lago..."
			_toast_timer = 3.8
	elif act == "FRAGMENT" and _lake_props != null:
		_lake_props.try_collect_nearby_fragment(_player.pos)
	elif act == "WATERFALL":
		_open_info_modal(
			"CACHOEIRA NORTE • TURBINAS PRONTAS",
			"As duas turbinas do Barco Turbo rugem contra a correnteza!\n\nA subida guiada para a Área 2.0 (Gruta Celestial) será conectada na Fase 5 (Viagem entre Mapas)."
		)
	elif act == "WATERFALL_LOCKED":
		_toast_text = "A correnteza é forte demais! Visite o Estaleiro (ou aperte [B]) para usar o Barco Turbo."
		_toast_timer = 3.5
	elif act == "SOUTH_PORTAL":
		_open_info_modal(
			"PORTAL SUL • PILARES ANCESTRAIS",
			"Você alcançou a passagem entre os dois pilares antigos.\n\nA transição de cena para a Área 1.1 (Santuário do Sino Afogado) será conectada na Fase 5!"
		)
	elif act == "SHOP":
		_shop_modal_open = true
		_refresh_shop_text()
		if _shop_panel != null:
			_shop_panel.visible = true
	elif act == "REST":
		_apply_time_phase(_phase_idx + 1)
		var phases := ["Dia Dourado", "Entardecer WA3", "Noite na Fronteira"]
		_toast_text = "Descansou na casa — Horário: %s" % phases[_phase_idx]
		_toast_timer = 2.8
	elif act == "ARK":
		var disc: int = _fishing.records.size()
		var pl_cnt: int = _lake_props.planks_collected if _lake_props != null else 0
		var fr_cnt: int = _lake_props.fragments_collected if _lake_props != null else 0
		var body_ark: String = (
			"ARK: \"Sistemas ancestrais operantes! Detectei vida marinha e relíquias antigas nesta bacia.\"\n\n"
			+ "Missões do Cânion:\n"
			+ "  1. Bestiário: %d/4 espécies registradas\n"
			+ "  2. Tábuas Flutuantes: %d/6 coletadas de barco\n"
			+ "  3. Fragmentos do Passado: %d/10 recuperados\n"
			+ "  4. Acione a Alavanca no canal noroeste para despertar o Golem!"
		) % [disc, pl_cnt, fr_cnt]
		_open_info_modal("ARK • Golem Guardião das Missões", body_ark)
	elif act == "VESPER":
		var body_vesper: String = (
			"Vesper: \"O lago foi mapeado em toda sua extensão!\"\n\n"
			+ "- Norte: Cachoeira Ancestral (requer Barco Turbo com 2 turbinas).\n"
			+ "- Noroeste: Plataforma da Alavanca e o Golem adormecido nas profundezas.\n"
			+ "- Sul: Os dois Pilares do Portal para o Santuário do Sino.\n"
			+ "- Lagoa: 6 Tábuas flutuantes e 10 Cristais Fragmentos espalhados!"
		)
		_open_info_modal("Vesper • Posto de Cartografia", body_vesper)
	elif act == "BESTIARY":
		var cat: Array = _fishing.get_species_catalog()
		var btxt: String = "Espécies registradas nesta região (%d/%d):\n\n" % [_fishing.records.size(), cat.size()]
		for entry in cat:
			var sp: Dictionary = entry
			var sname: String = str(sp.get("name", "Desconhecida"))
			if _fishing.records.has(sname):
				btxt += "  * %s — Recorde: %d cm  (Base: %d Gella)\n" % [sname, int(_fishing.records[sname]), int(sp.get("value", 0))]
			else:
				btxt += "  ? ??? — Espécie ainda não capturada\n"
		_open_info_modal("ESTANTE DO BESTIÁRIO • FILGAIA", btxt)
	elif act == "SHIPYARD":
		var pl_cnt: int = _lake_props.planks_collected if _lake_props != null else 0
		var fr_cnt: int = _lake_props.fragments_collected if _lake_props != null else 0
		var st_str: String = "EQUIPADO (2 Turbinas)" if _boat_ctrl.is_turbo_mode else "Pronto para Teste / Montagem"
		var sbody: String = (
			"Bancada de Engenharia do Barco Turbo:\n\n"
			+ "- Tábuas Flutuantes recolhidas: %d / 6\n"
			+ "- Fragmentos do Passado: %d / 10\n"
			+ "- Estado do Barco Turbo: %s\n\n"
			+ "Use o botão abaixo (ou a tecla [B] a qualquer momento) para alternar entre o Barco Artesanal e o Barco Turbo!"
		) % [pl_cnt, fr_cnt, st_str]
		_open_info_modal("ESTALEIRO DO CÂNION", sbody, true)

func _face_player_to_aim() -> void:
	if _player == null or _fishing == null or not _fishing.is_aim_valid():
		return
	var ap: Vector3 = _fishing.get_aim_pos()
	var d: Vector3 = ap - _player.pos
	if d.length_squared() > 0.01:
		_player.yaw = atan2(d.x, d.z)
		_player.rotation.y = _player.yaw

func _unhandled_input(event: InputEvent) -> void:
	var modal_open: bool = _shop_modal_open or _info_modal_open
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbit_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist - 0.85, 3.2, 36.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist + 0.85, 3.2, 36.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not modal_open and not _free_cam_mode:
			if _player != null and _player.is_fishing_equipped and _fishing != null:
				if mb.pressed:
					_face_player_to_aim()
					_fishing.handle_action_press(_player.rod_tip.global_position)
				else:
					if _fishing.current_state == FishingSystem.State.CHARGING:
						_face_player_to_aim()
						_player.rod_cast_anim = 1.0
					_fishing.handle_action_release(_player.rod_tip.global_position)
	elif event is InputEventMouseMotion and _orbit_dragging:
		var mm: InputEventMouseMotion = event
		_cam_yaw -= mm.relative.x * 0.0065
		_cam_pitch = clampf(_cam_pitch + mm.relative.y * 0.0055, deg_to_rad(8.0), deg_to_rad(72.0))
	elif event is InputEventKey:
		var ek: InputEventKey = event
		if ek.keycode == KEY_SPACE and not ek.echo and not modal_open and not _free_cam_mode:
			if _player != null and _player.is_fishing_equipped and _fishing != null:
				if ek.pressed:
					_face_player_to_aim()
					_fishing.handle_action_press(_player.rod_tip.global_position)
				else:
					if _fishing.current_state == FishingSystem.State.CHARGING:
						_face_player_to_aim()
						_player.rod_cast_anim = 1.0
					_fishing.handle_action_release(_player.rod_tip.global_position)
			return

		if not ek.pressed or ek.echo:
			return

		if _fishing != null and _fishing.current_state == FishingSystem.State.BATTLE:
			if ek.keycode == KEY_W: _fishing.send_battle_input("W"); return
			elif ek.keycode == KEY_A: _fishing.send_battle_input("A"); return
			elif ek.keycode == KEY_S: _fishing.send_battle_input("S"); return
			elif ek.keycode == KEY_D: _fishing.send_battle_input("D"); return

		if ek.keycode == KEY_ESCAPE and modal_open:
			_close_shop_modal()
			_close_info_modal()
		elif ek.keycode == KEY_E:
			_handle_interact_key()
		elif ek.keycode == KEY_B:
			if not modal_open and _boat_ctrl != null:
				_boat_ctrl.set_turbo_mode(not _boat_ctrl.is_turbo_mode)
				_toast_text = "Barco Turbo (2 Turbinas) ativado!" if _boat_ctrl.is_turbo_mode else "Barco Artesanal ativado!"
				_toast_timer = 2.8
		elif ek.keycode == KEY_F9:
			if _lake_props != null:
				_lake_props.reset_golem()
				_cinematic_active = false
				_toast_text = "[F9] Alavanca e Golem resetados!"
				_toast_timer = 2.6
		elif ek.keycode == KEY_Q or ek.keycode == KEY_F:
			if not modal_open and _player != null:
				var next_eq: bool = not _player.is_fishing_equipped
				_player.set_rod_equipped(next_eq)
				if not next_eq and _fishing != null:
					_fishing.cancel_fishing()
		elif ek.keycode == KEY_C:
			_free_cam_mode = not _free_cam_mode
			if not _free_cam_mode:
				_cam_dist = 10.2
				_cam_pitch = deg_to_rad(26.0)
		elif ek.keycode == KEY_T:
			_apply_time_phase(_phase_idx + 1)
		elif ek.keycode == KEY_O:
			_outline_enabled = not _outline_enabled
			_outline_quad.visible = _outline_enabled
		elif ek.keycode == KEY_1:
			_free_cam_mode = true
			_apply_camera_preset(0)
		elif ek.keycode == KEY_2:
			_free_cam_mode = true
			_apply_camera_preset(1)
		elif ek.keycode == KEY_3:
			_free_cam_mode = true
			_apply_camera_preset(2)
		elif ek.keycode == KEY_4:
			_free_cam_mode = true
			_apply_camera_preset(3)
		elif ek.keycode == KEY_5:
			_free_cam_mode = true
			_apply_camera_preset(4)

func _process(delta: float) -> void:
	_time_elapsed += delta
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)

	var modal_open: bool = _shop_modal_open or _info_modal_open
	var in_battle: bool = _fishing != null and _fishing.current_state == FishingSystem.State.BATTLE
	var casting_lock: bool = _player != null and _player.is_fishing_equipped and _fishing != null and _fishing.current_state != FishingSystem.State.IDLE

	var move_in := Vector2.ZERO
	if not modal_open and not in_battle and not _cinematic_active:
		if Input.is_key_pressed(KEY_W): move_in.y -= 1.0
		if Input.is_key_pressed(KEY_S): move_in.y += 1.0
		if Input.is_key_pressed(KEY_A): move_in.x -= 1.0
		if Input.is_key_pressed(KEY_D): move_in.x += 1.0

	if _free_cam_mode:
		if move_in.length_squared() > 0.0:
			move_in = move_in.normalized()
			var fwd := Vector3(sin(_cam_yaw), 0.0, cos(_cam_yaw))
			var right := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw))
			_cam_target += (right * move_in.x + fwd * move_in.y) * delta * 9.5
		if _boat_ctrl != null:
			_boat_ctrl.update_boat(delta, _time_elapsed, false, 0.0, 0.0)
	else:
		if _player != null and _boat_ctrl != null:
			if _player.is_on_boat:
				var throt: float = 0.0
				var steer: float = 0.0
				if not casting_lock and not modal_open and not in_battle and not _cinematic_active:
					throt = -move_in.y
					steer = -move_in.x
				_boat_ctrl.update_boat(delta, _time_elapsed, true, throt, steer)
				_player.update_on_boat(delta, _boat_ctrl.get_seat_world_position(), _boat_ctrl.yaw + PI)
			else:
				_boat_ctrl.update_boat(delta, _time_elapsed, false, 0.0, 0.0)
				var world_move := Vector3.ZERO
				if move_in.length_squared() > 0.0 and not casting_lock:
					var nm: Vector2 = move_in.normalized()
					var fwd_v := Vector3(sin(_cam_yaw), 0.0, cos(_cam_yaw))
					var right_v := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw))
					world_move = right_v * nm.x + fwd_v * nm.y
				_player.update_on_foot(delta, world_move, Input.is_key_pressed(KEY_SHIFT), casting_lock or in_battle or modal_open or _cinematic_active)

			if _fishing != null:
				_fishing.update_aim(_cam, get_viewport().get_mouse_position(), _player.pos, _player.is_fishing_equipped and not modal_open and not _cinematic_active)
				var reel_hold: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE)
				_player.is_reeling_anim = in_battle and reel_hold
				_fishing.update_system(delta, _time_elapsed, _player.rod_tip.global_position, _player.is_fishing_equipped, reel_hold)

			var follow_target: Vector3 = _cinematic_target if _cinematic_active else (_player.pos + Vector3(0.0, 1.35, 0.0))
			_cam_target = _cam_target.lerp(follow_target, minf(1.0, delta * (4.2 if _cinematic_active else 8.5)))

	if _camp != null and _fishing != null:
		_camp.update_animations(delta, _time_elapsed, _fishing.records.size())
	if _lake_props != null and _player != null:
		_lake_props.update_world(delta, _time_elapsed, _player.pos, _player.is_on_boat)

	# Atualiza câmera orbital suave
	var cp := cos(_cam_pitch)
	var cam_offset := Vector3(sin(_cam_yaw) * cp, sin(_cam_pitch), cos(_cam_yaw) * cp) * _cam_dist
	_cam.global_position = _cam_target + cam_offset
	_cam.look_at(_cam_target, Vector3.UP)

	# Cintilação suave de fogueira e runas ancestrais
	if _campfire_light != null:
		var base_e := 2.0 if _phase_idx == 2 else (1.05 if _phase_idx == 1 else 0.40)
		_campfire_light.light_energy = base_e + sin(_time_elapsed * 9.5) * 0.14 + cos(_time_elapsed * 15.2) * 0.08
	for rm in _rune_glow_mats:
		rm.emission_energy_multiplier = 1.25 + sin(_time_elapsed * 2.6) * 0.22

	_refresh_hud()
