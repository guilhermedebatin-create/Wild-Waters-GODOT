@tool
extends Node3D

# Cena Piloto PC (Godot 4.8 Forward+) — Wild Waters • Filgaia
# Direção artística: Entre Wild Arms 2 e Wild Arms 3 (toon colorido + outline + água com profundidade/espuma)

const TOON_SHADER_PATH := "res://shaders/wa_toon.gdshader"
const WATER_SHADER_PATH := "res://shaders/wa_water.gdshader"
const OUTLINE_SHADER_PATH := "res://shaders/wa_outline_post.gdshader"
const WATERFALL_SHADER_PATH := "res://shaders/wa_waterfall.gdshader"
const SAVE_PATH := "user://wild_waters_save.json"
const SaveStore := preload("res://scripts/save_store.gd")
const FilgaiaUI := preload("res://scripts/ui/filgaia_ui.gd")
const FrontierMenu := preload("res://scripts/ui/frontier_menu.gd")
const AUTOSAVE_INTERVAL := 10.0
var _autosave_elapsed := 0.0
var _save_ready := false

const PlayerCtrlScript := preload("res://scripts/player_controller.gd")
const BoatCtrlScript := preload("res://scripts/boat_controller.gd")
const FishingSysScript := preload("res://scripts/fishing_system.gd")
const FishModelsScript := preload("res://scripts/fish_models_3d.gd")
const FishingCameraFx := preload("res://scripts/fishing_camera_fx.gd")
const FishingMotion := preload("res://scripts/fishing_motion.gd")
const SonarRadarScript := preload("res://scripts/sonar_radar.gd")
const CampLandmarksScript := preload("res://scripts/camp_landmarks.gd")
const OasisLandscape := preload("res://scripts/oasis_landscape.gd")
const WorldLighting := preload("res://scripts/world/world_lighting.gd")
const TerrainProfile := preload("res://scripts/world/terrain_profile.gd")
const TerrainBuilder := preload("res://scripts/world/terrain_builder.gd")
const WaterBuilder := preload("res://scripts/world/water_builder.gd")
const DeveloperMenu := preload("res://scripts/ui/developer_menu.gd")
const DeveloperBridge := preload("res://scripts/ui/developer_bridge.gd")
const OasisSceneryBuilder := preload("res://scripts/world/oasis_scenery_builder.gd")
const WorldLayout := preload("res://scripts/world_layout.gd")
const WorldLakePropsScript := preload("res://scripts/world_lake_props.gd")
const WatercolorTexRes := preload("res://scripts/watercolor_tex.gd")
const PlayerHouseScript := preload("res://scripts/player_house.gd")
const PlayerHouseScene := preload("res://scenes/props/PlayerHouse.tscn")
const BaitShopScript := preload("res://scripts/bait_shop.gd")
const BaitShopScene := preload("res://scenes/props/BaitShop.tscn")
const PierScript := preload("res://scripts/pier.gd")
const PierScene := preload("res://scenes/props/Pier.tscn")
const ArkScript := preload("res://scripts/ark_sanctuary.gd")
const VesperScript := preload("res://scripts/vesper_post.gd")
const BestiaryScript := preload("res://scripts/bestiary_stand.gd")
const WindmillScript := preload("res://scripts/windmill.gd")
const ShipyardScript := preload("res://scripts/shipyard.gd")
const CampfireScript := preload("res://scripts/campfire_spot.gd")
const CampfireScene := preload("res://scenes/props/Campfire.tscn")
const PathLanternScript := preload("res://scripts/path_lantern.gd")
const PathLanternScene := preload("res://scenes/props/PathLantern.tscn")

@export_group("Pesca • ritmo")
@export_range(0.10, 0.35, 0.01) var fishing_windup_seconds := 0.15
@export_range(0.5, 1.5, 0.05) var fishing_wait_scale := 0.80
@export_range(0.75, 1.5, 0.05) var fishing_reaction_scale := 1.0
@export_range(0.05, 0.4, 0.01) var fishing_technique_transition := 0.16
@export_group("Pesca • efeitos")
@export_range(0.0, 1.5, 0.05) var fishing_splash_strength := 1.0
@export_range(-30.0, 6.0, 1.0) var fishing_cue_gain_db := 0.0

@export_group("Aquarela (Wild Arms 3)")
@export_range(0.0, 0.6, 0.01) var watercolor_wash_strength: float = 0.24
@export_range(0.0, 0.25, 0.005) var watercolor_paper_strength: float = 0.045
@export_range(0.0, 0.6, 0.01) var pigment_edge_strength: float = 0.20
@export_range(0.0, 0.5, 0.01) var hatch_strength: float = 0.08

var _toon_shader: Shader
var _water_shader: Shader
var _outline_shader: Shader
var _waterfall_shader: Shader

var _wc_paper_tex: Texture2D
var _wc_wash_tex: Texture2D

var _tex_terrain: Texture2D
var _tex_lakebed: Texture2D
var _tex_cliff: Texture2D
var _tex_wood: Texture2D
var _tex_shingles: Texture2D
var _tex_stone: Texture2D
var _tex_awning: Texture2D
var _tex_ruin: Texture2D

var _build_backdrop_container: Node3D
var _cam: Camera3D
var _outline_quad: MeshInstance3D
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _water_mat: ShaderMaterial
var _wave_amp := 0.048
var _wave_speed := 1.15
var _dev_menu: CanvasLayer
var _terrain_material: ShaderMaterial
var _outline_mat: ShaderMaterial

var _boat_pivot: Node3D
var _boat_base_pos := Vector3(-3.15, 0.15, 4.35)
var _boat_base_yaw := deg_to_rad(72.0)

var _player: PlayerController
var _boat_ctrl: BoatController
var _fishing: FishingSystem
var _camp: CampLandmarks
var _lake_props: WorldLakeProps
var _player_house: PlayerHouseScript
var _bait_shop: BaitShopScript
var _pier: PierScript
var _ark_node: ArkScript
var _vesper_node: VesperScript
var _bestiary_node: BestiaryScript
var _windmill_node: WindmillScript
var _shipyard_node: ShipyardScript
var _campfire_node: CampfireScript

var _campfire_light: OmniLight3D
var _pier_lantern_light: OmniLight3D
var _shop_lantern_light: OmniLight3D
var _rune_glow_mats: Array[StandardMaterial3D] = []

var _cam_target := Vector3(4.2, 1.85, 3.5)
var _cam_yaw := deg_to_rad(52.0)
var _cam_pitch := deg_to_rad(26.0)
var _cam_dist := 10.2
var _battle_cam_dist := 10.2
var _battle_cam_yaw_offset := 0.0
var _fishing_camera_fx := FishingCameraFx.new()
var _orbit_dragging := false
var _free_cam_mode := false
var _cinematic_active := false
var _cinematic_target := Vector3.ZERO

var _time_elapsed := 0.0
@export_group("Atmosfera do oásis")
@export var ciclo_automatico := false
@export_range(60,7200,10) var duracao_ciclo := 1200.0
@export_range(.2,12,.1) var transicao_luz := 3.0
@export_range(0.,2.,.05) var nevoa := 1.
@export_range(.5,2.,.05) var luz_ambiente := 1.
@export_range(0.,3.,.1) var vento_nuvens := 1.
@export_group("")
var _clock := 1.
var _light_state := []
var _light_start := []
var _fade := 1.
var _phase_idx := 1 # 0 = Amanhecer, 1 = Dia Dourado, 2 = Entardecer WA3, 3 = Noite na Fronteira
var _weather_idx := 0 # 0 = Sol, 1 = Chuva, 2 = Chuva de Éter
var _outline_enabled := true
var _ps1_mode := false
var _cloud_ring: Node3D
var _area_banner_panel: PanelContainer
var _area_banner_timer := 4.8
var _water_ripple_age := 99.0

var _path_lantern_lights: Array[OmniLight3D] = []
var _rain_particles: CPUParticles3D
var _ether_particles: CPUParticles3D
var _dust_particles: CPUParticles3D
var _firefly_particles: CPUParticles3D

var _shop_modal_open := false
var _info_modal_open := false
var _toast_text := ""
var _toast_timer := 0.0

var _step_wood_streams: Array[AudioStream] = []
var _step_sand_streams: Array[AudioStream] = []
var _step_player: AudioStreamPlayer
var _amb_birds_dawn: AudioStreamPlayer
var _amb_crickets: AudioStreamPlayer
var _amb_rain: AudioStreamPlayer
var _amb_campfire_3d: AudioStreamPlayer3D
var _amb_ruins_drip_3d: AudioStreamPlayer3D

var _status_panel: PanelContainer
var _hud_label: Label
var _frontier_menu: FrontierMenu
var _sales_return_to_shop := false
var _quest_label: Label
var _modal_shade: ColorRect
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _sonar_panel: PanelContainer
var _sonar_radar: SonarRadarScript
var _sonar_label: Label
var _vignette_overlay: ColorRect
var _vignette_color: Color = Color(1.0, 0.88, 0.30)
var _vignette_alpha: float = 0.0
var _float_layer: Control
var _float_items: Array[Dictionary] = []
var _free_tech_panel: PanelContainer
var _free_tech_level_label: Label
var _free_tech_sinc_bar: ProgressBar
var _free_tech_sinc_sb: StyleBoxFlat
var _free_tech_pills: Dictionary = {}
var _cast_panel: PanelContainer
var _cast_label: Label
var _cast_bar: ProgressBar
var _cast_fill_sb: StyleBoxFlat
var _cast_sweet_rect: ColorRect
var _sinc_panel: PanelContainer
var _sinc_panel_sb: StyleBoxFlat
var _sinc_title_label: Label
var _sinc_pips_label: Label
var _sinc_keys_box: HBoxContainer
var _sinc_state_label: Label
var _sinc_bar: ProgressBar
var _sinc_fill_sb: StyleBoxFlat
var _sinc_timer_bar: ProgressBar
var _sinc_sub_label: Label
var _sinc_last_sig: String = ""
var _battle_panel: PanelContainer
var _battle_label: Label
var _battle_action_label: Label
var _battle_sub_label: Label
var _battle_bar: ProgressBar
var _tension_bar: ProgressBar
var _tension_fill_sb: StyleBoxFlat
var _tension_panel: PanelContainer
var _tension_label: Label
var _catch_panel: PanelContainer
var _catch_panel_sb: StyleBoxFlat
var _catch_banner_label: Label
var _catch_title_label: Label
var _catch_meta_label: Label
var _catch_metrics_label: Label
var _catch_xp_label: Label
var _catch_lore_label: Label
var _catch_modal_open: bool = false
var _catch_viewport: SubViewport
var _catch_3d_holder: Node3D
var _catch_3d_bundle: Dictionary = {}
var _catch_intro: Tween
var _catch_reveal_left := 0.0
var _catch_reveal_duration := 1.05
var _reveal_size := 0.5
var _hook_impact := 0.0
var _cast_button := 0
var _capture_cam_orbit := 0.0
var _water_fight_focus := 0.0
var _cast_slow_active := false
var _cast_previous_time_scale := 1.0
var _cast_slow_generation := 0
var _catch_reveal_info: Dictionary = {}
var _catch_reveal_holder: Node3D
var _catch_reveal_spray: CPUParticles3D
var _catch_reveal_started := false
var _catch_reveal_mat: ShaderMaterial
var _shop_panel: PanelContainer
var _shop_info_label: Label
var _shop_gear_box: VBoxContainer
var _info_panel: PanelContainer
var _info_title_label: Label
var _info_body_label: Label
var _info_actions_box: VBoxContainer
var _shipyard_action_btn: Button

const CAMERA_PRESETS := [
	{ "name": "1 • Vista Geral do Cânion", "target": Vector3(4.2, 1.35, 2.2), "yaw": 42.0, "pitch": 23.0, "dist": 15.8 },
	{ "name": "2 • Píer, Pescador & Barco", "target": Vector3(0.0, 0.65, 4.2), "yaw": 54.0, "pitch": 19.0, "dist": 7.6 },
	{ "name": "3 • Loja de Iscas & Praça", "target": Vector3(9.4, 1.75, -2.5), "yaw": 26.0, "pitch": 17.0, "dist": 7.6 },
	{ "name": "4 • Fundo Submerso & Ruína", "target": Vector3(-4.2, 0.1, 0.2), "yaw": 32.0, "pitch": 34.0, "dist": 9.8 },
	{ "name": "5 • Casa do Pescador", "target": Vector3(11.4, 2.25, 5.4), "yaw": -46.0, "pitch": 17.0, "dist": 8.4 },
]

func _ready() -> void:
	var old_backdrop: Node = get_node_or_null("_EditorRuntimeBackdrop")
	if old_backdrop != null:
		remove_child(old_backdrop)
		old_backdrop.free()

	_toon_shader = load(TOON_SHADER_PATH) as Shader
	_water_shader = load(WATER_SHADER_PATH) as Shader
	_outline_shader = load(OUTLINE_SHADER_PATH) as Shader
	_waterfall_shader = load(WATERFALL_SHADER_PATH) as Shader

	_wc_paper_tex = WatercolorTexRes.create_paper_texture(256)
	_wc_wash_tex = WatercolorTexRes.create_wash_texture(256)

	_tex_terrain = load("res://assets/textures/wa_terrain_earth.png") as Texture2D
	_tex_lakebed = load("res://assets/textures/wa_lakebed_sand.png") as Texture2D
	_tex_cliff = load("res://assets/textures/wa_sandstone_cliff.png") as Texture2D
	_tex_wood = load("res://assets/textures/wa_wood_planks.png") as Texture2D
	_tex_shingles = load("res://assets/textures/wa_roof_shingles.png") as Texture2D
	_tex_stone = load("res://assets/textures/wa_stone_masonry.png") as Texture2D
	_tex_awning = load("res://assets/textures/wa_canvas_awning.png") as Texture2D
	_tex_ruin = load("res://assets/textures/wa_ruin_stone.png") as Texture2D

	if Engine.is_editor_hint():
		var ed_root := Node3D.new()
		ed_root.name = "_EditorRuntimeBackdrop"
		add_child(ed_root)
		_build_backdrop_container = ed_root
		_setup_environment_and_sun()
		_build_terrain_and_lakebed()
		_build_water_surface()
		_build_canyon_cliffs_and_ruins()
		return

	_build_backdrop_container = self
	_setup_environment_and_sun()
	_setup_camera_and_outline()
	_build_terrain_and_lakebed()
	_build_water_surface()
	_build_canyon_cliffs_and_ruins()
	_spawn_pier_scene()
	_spawn_bait_shop_scene()
	_spawn_player_house_scene()
	_build_campfire_spot()
	_build_path_lanterns()
	_build_starter_boat()
	_spawn_glb_nature()
	_setup_gameplay_systems()
	_setup_atmosphere_particles()
	_setup_ambient_audio()
	_setup_hud()
	_apply_time_phase(1)
	_apply_weather(0)
	_load_progress()
	_save_ready = true
	var menu := DeveloperMenu.new()
	menu.name = "DeveloperMenu"
	menu.game = DeveloperBridge.new(self)
	_dev_menu = menu
	add_child(menu)

func _setup_environment_and_sun() -> void:
	var lighting := WorldLighting.create(_build_backdrop_container)
	_world_env = lighting["world_env"]
	_sun = lighting["sun"]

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

# Altura exata do terreno e fundo do lago (+1m raso na margem/ilhota até +5m no abismo oeste)
func _terrain_height(x: float, z: float) -> float:
	return TerrainProfile.height(x, z)

func _make_toon_mat(color: Color, shadow_tint := Color(0.32, 0.30, 0.56), _watercolor := 0.22, _wind := 0.0, strata := false, paint_mode := 0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _toon_shader
	mat.set_shader_parameter("shadow_tint", shadow_tint)
	mat.set_shader_parameter("hatch_strength", hatch_strength)
	mat.set_shader_parameter("watercolor_wash_strength", watercolor_wash_strength)
	mat.set_shader_parameter("watercolor_paper_strength", watercolor_paper_strength)
	mat.set_shader_parameter("pigment_edge_strength", pigment_edge_strength)
	if strata:
		mat.set_shader_parameter("strata_strength", 0.72)
	if _wc_paper_tex != null and _wc_wash_tex != null:
		mat.set_shader_parameter("paper_tex", _wc_paper_tex)
		mat.set_shader_parameter("wash_tex", _wc_wash_tex)
		mat.set_shader_parameter("use_wc_maps", true)
	if paint_mode == 1 and _tex_wood != null:
		mat.set_shader_parameter("albedo_tex", _tex_wood)
		mat.set_shader_parameter("use_texture", true)
		mat.set_shader_parameter("use_triplanar", true)
		mat.set_shader_parameter("triplanar_scale", 0.56)
		mat.set_shader_parameter("base_color", color.lerp(Color.WHITE, 0.62) * 1.12)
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
		mat.set_shader_parameter("base_color", color.lerp(Color.WHITE, 0.74) * 1.10)
	elif strata and _tex_cliff != null:
		mat.set_shader_parameter("albedo_tex", _tex_cliff)
		mat.set_shader_parameter("use_texture", true)
		mat.set_shader_parameter("use_triplanar", true)
		mat.set_shader_parameter("triplanar_scale", 0.12)
		mat.set_shader_parameter("base_color", color)
	else:
		mat.set_shader_parameter("base_color", color)
		mat.set_shader_parameter("use_texture", false)
	return mat

func _build_terrain_and_lakebed() -> void:
	_terrain_material = TerrainBuilder.build(_build_backdrop_container, _terrain_height,
		_make_toon_mat, _tex_terrain, _tex_lakebed)

func _build_water_surface() -> void:
	_water_mat = WaterBuilder.build(_build_backdrop_container, _terrain_height, _water_shader)
	_water_mat.set_shader_parameter("wave_amp", _wave_amp)
	_water_mat.set_shader_parameter("wave_speed", _wave_speed)

func _build_canyon_cliffs_and_ruins() -> void:
	OasisSceneryBuilder.build(_build_backdrop_container, _terrain_height, _make_toon_mat, _terrain_material)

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

func _spawn_pier_scene() -> void:
	var existing: Node = get_node_or_null("CampBuildings/Pier")
	if existing is PierScript:
		_pier = existing as PierScript
		_pier.set_watercolor_params(watercolor_wash_strength, watercolor_paper_strength, pigment_edge_strength, hatch_strength)
	else:
		var inst: Node = PierScene.instantiate()
		_pier = inst as PierScript
		if _pier == null:
			return
		_pier.configure_shared_resources(_toon_shader, _wc_paper_tex, _wc_wash_tex, _tex_wood)
		_pier.watercolor_wash_strength = watercolor_wash_strength
		_pier.watercolor_paper_strength = watercolor_paper_strength
		_pier.pigment_edge_strength = pigment_edge_strength
		_pier.hatch_strength = hatch_strength
		_pier.position = Vector3(0.0, 0.0, 3.5)
		add_child(_pier)
	_pier_lantern_light = _pier.get_lantern_light()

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

func _spawn_bait_shop_scene() -> void:
	var existing: Node = get_node_or_null("CampBuildings/BaitShop")
	if existing is BaitShopScript:
		_bait_shop = existing as BaitShopScript
		_bait_shop.set_watercolor_params(watercolor_wash_strength, watercolor_paper_strength, pigment_edge_strength, hatch_strength)
	else:
		var inst: Node = BaitShopScene.instantiate()
		_bait_shop = inst as BaitShopScript
		if _bait_shop == null:
			return
		_bait_shop.configure_shared_resources(_toon_shader, _wc_paper_tex, _wc_wash_tex, _tex_wood, _tex_shingles, _tex_stone, _tex_awning)
		_bait_shop.watercolor_wash_strength = watercolor_wash_strength
		_bait_shop.watercolor_paper_strength = watercolor_paper_strength
		_bait_shop.pigment_edge_strength = pigment_edge_strength
		_bait_shop.hatch_strength = hatch_strength
		_bait_shop.position = Vector3(9.8, _terrain_height(9.8, -3.2), -3.2)
		add_child(_bait_shop)
	_shop_lantern_light = _bait_shop.get_lantern_light()

func _spawn_player_house_scene() -> void:
	var existing: Node = get_node_or_null("CampBuildings/PlayerHouse")
	if existing is PlayerHouseScript:
		_player_house = existing as PlayerHouseScript
		_player_house.set_watercolor_params(watercolor_wash_strength, watercolor_paper_strength, pigment_edge_strength)
	else:
		var inst: Node = PlayerHouseScene.instantiate()
		_player_house = inst as PlayerHouseScript
		if _player_house == null:
			return
		_player_house.configure_shared_resources(_toon_shader, _wc_paper_tex, _wc_wash_tex, _tex_wood, _tex_shingles, _tex_stone)
		_player_house.watercolor_wash_strength = watercolor_wash_strength
		_player_house.watercolor_paper_strength = watercolor_paper_strength
		_player_house.pigment_edge_strength = pigment_edge_strength
		var hy: float = _terrain_height(11.6, 5.4)
		_player_house.position = Vector3(11.6, hy, 5.4)
		_player_house.rotation_degrees.y = -62.0
		add_child(_player_house)

func _build_campfire_spot() -> void:
	var existing: Node = get_node_or_null("CampAssets/Campfire")
	if existing is CampfireScript:
		_campfire_node = existing as CampfireScript
		_campfire_node.set_watercolor_params(watercolor_wash_strength, watercolor_paper_strength, pigment_edge_strength, hatch_strength)
	else:
		var inst: Node = CampfireScene.instantiate()
		_campfire_node = inst as CampfireScript
		if _campfire_node != null:
			_campfire_node.position = Vector3(7.8, _terrain_height(7.8, 4.2), 4.2)
			add_child(_campfire_node)
	if _campfire_node != null:
		_campfire_light = _campfire_node.get_lantern_light()

func _build_path_lanterns() -> void:
	_path_lantern_lights.clear()
	var assets_group: Node = get_node_or_null("CampAssets")
	if assets_group != null:
		for child in assets_group.get_children():
			if child is PathLanternScript:
				var lan := child as PathLanternScript
				lan.set_watercolor_params(watercolor_wash_strength, watercolor_paper_strength, pigment_edge_strength, hatch_strength)
				var ol: OmniLight3D = lan.get_lantern_light()
				if ol != null:
					_path_lantern_lights.append(ol)
	if not _path_lantern_lights.is_empty():
		return

	var coords: Array = [
		Vector2(6.2, 2.1),
		Vector2(8.8, -0.8),
		Vector2(9.6, 4.8),
		Vector2(13.2, 1.8),
	]
	for i in range(coords.size()):
		var pt: Vector2 = coords[i]
		var lan := PathLanternScene.instantiate() as PathLanternScript
		if lan != null:
			lan.name = "PathLantern_%d" % i
			lan.position = Vector3(pt.x, _terrain_height(pt.x, pt.y), pt.y)
			add_child(lan)
			var ol: OmniLight3D = lan.get_lantern_light()
			if ol != null:
				_path_lantern_lights.append(ol)

func _build_starter_boat() -> void:
	# Barco artesanal WA3 (~35% maior, casco curvo, baú de tralhas, boias, corda, remo articulado, bandeirola & lampião)
	_boat_pivot = Node3D.new()
	_boat_pivot.name = "StarterWoodenSkiff"
	_boat_pivot.scale = Vector3(1.12, 1.0, 1.12)
	_boat_pivot.position = _boat_base_pos
	_boat_pivot.rotation.y = _boat_base_yaw
	add_child(_boat_pivot)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Seções transversais ao longo do eixo Z (-Z = proa, +Z = popa), ~35% maior
	var sections := [
		{ "z": -2.05, "w": 0.06, "bw": 0.02, "keel": 0.05, "gun": 0.62 },
		{ "z": -1.32, "w": 0.60, "bw": 0.34, "keel": -0.15, "gun": 0.50 },
		{ "z": -0.25, "w": 0.94, "bw": 0.64, "keel": -0.22, "gun": 0.44 },
		{ "z":  0.95, "w": 0.96, "bw": 0.66, "keel": -0.22, "gun": 0.44 },
		{ "z":  1.82, "w": 0.74, "bw": 0.50, "keel": -0.13, "gun": 0.48 },
	]
	var profile := PackedVector4Array()
	var rims := PackedFloat32Array()
	for section in sections:
		profile.append(Vector4(section.z, section.w, section.bw, section.keel))
		rims.append(section.gun)
	_water_mat.set_shader_parameter("hull_sections", profile)
	_water_mat.set_shader_parameter("gunwale", rims)
	_water_mat.set_shader_parameter("hull_enabled", true)
	RenderingServer.frame_pre_draw.connect(_sync_water_mask)
	var hull_out := Color(0.68, 0.43, 0.25)
	var hull_keel := Color(0.46, 0.28, 0.17)
	var hull_in := Color(0.80, 0.58, 0.36)

	for i in range(sections.size() - 1):
		var s0 = sections[i]
		var s1 = sections[i + 1]
		var pts0 := [
			Vector3(-s0.w, s0.gun, s0.z),
			Vector3(-s0.bw, s0.keel + 0.09, s0.z),
			Vector3(0.0, s0.keel, s0.z),
			Vector3(s0.bw, s0.keel + 0.09, s0.z),
			Vector3(s0.w, s0.gun, s0.z),
		]
		var pts1 := [
			Vector3(-s1.w, s1.gun, s1.z),
			Vector3(-s1.bw, s1.keel + 0.09, s1.z),
			Vector3(0.0, s1.keel, s1.z),
			Vector3(s1.bw, s1.keel + 0.09, s1.z),
			Vector3(s1.w, s1.gun, s1.z),
		]
		var cols := [hull_out, hull_keel, hull_keel, hull_keel, hull_out]
		for j in range(4):
			st.set_color(cols[j]); st.add_vertex(pts0[j])
			st.set_color(cols[j]); st.add_vertex(pts1[j])
			st.set_color(cols[j + 1]); st.add_vertex(pts0[j + 1])
			st.set_color(cols[j + 1]); st.add_vertex(pts0[j + 1])
			st.set_color(cols[j]); st.add_vertex(pts1[j])
			st.set_color(cols[j + 1]); st.add_vertex(pts1[j + 1])

			st.set_color(hull_in); st.add_vertex(pts0[j] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts0[j + 1] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts1[j] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts0[j + 1] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts1[j + 1] + Vector3(0.0, 0.04, 0.0))
			st.set_color(hull_in); st.add_vertex(pts1[j] + Vector3(0.0, 0.04, 0.0))

	st.set_smooth_group(-1)
	# Fecha as extremidades e a borda entre a face externa e a interna.
	for s in [sections[0], sections[sections.size() - 1]]:
		var edge := [
			Vector3(-s.w, s.gun, s.z), Vector3(-s.bw, s.keel + 0.09, s.z),
			Vector3(0, s.keel, s.z), Vector3(s.bw, s.keel + 0.09, s.z),
			Vector3(s.w, s.gun, s.z)
		]
		var middle := Vector3(0, (s.gun + s.keel) * 0.5, s.z)
		for j in range(edge.size()):
			var a: Vector3 = edge[j]
			var b: Vector3 = edge[(j + 1) % edge.size()]
			for point in [middle, a, b, middle, b, a]:
				st.set_color(hull_out)
				st.add_vertex(point)
	for i in range(sections.size() - 1):
		var a = sections[i]
		var b = sections[i + 1]
		for side in [-1.0, 1.0]:
			var p0 := Vector3(side * a.w, a.gun, a.z)
			var p1 := Vector3(side * b.w, b.gun, b.z)
			var q0 := p0 + Vector3.UP * 0.04
			var q1 := p1 + Vector3.UP * 0.04
			for point in [p0, p1, q0, q0, p1, q1, q0, p1, p0, q1, p1, q0]:
				st.set_color(hull_in)
				st.add_vertex(point)
	st.generate_normals()
	var hull := MeshInstance3D.new()
	hull.mesh = st.commit()
	hull.material_override = _make_toon_mat(Color.WHITE, Color(0.36, 0.30, 0.56), 0.22, 0.0, false, 1)
	_boat_pivot.add_child(hull)

	# Convés central, castelo de proa, banco de popa e bordas laterais reforçadas
	_add_box_beveled(_boat_pivot, Vector3(0.0, 0.14, 0.28), Vector3(1.36, 0.08, 1.75), Color(0.76, 0.55, 0.35), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	_add_box_beveled(_boat_pivot, Vector3(0.0, 0.53, 0.50), Vector3(1.42, 0.10, 0.48), Color(0.64, 0.40, 0.22), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)
	_add_box_beveled(_boat_pivot, Vector3(0.0, 0.34, -1.05), Vector3(0.84, 0.08, 0.58), Color(0.64, 0.40, 0.22), Vector3.ZERO, Color(0.38, 0.32, 0.56), 1)

	# Compartimento / baú de pesca com fecho em latão + rolo de corda na proa
	_add_box_beveled(_boat_pivot, Vector3(-0.36, 0.28, -0.32), Vector3(0.42, 0.24, 0.34), Color(0.56, 0.34, 0.20), Vector3(0.0, 12.0, 0.0), Color(0.36, 0.30, 0.54), 1)
	_add_box_beveled(_boat_pivot, Vector3(-0.36, 0.34, -0.15), Vector3(0.14, 0.08, 0.04), Color(0.86, 0.66, 0.28), Vector3(0.0, 12.0, 0.0))
	var rope_mi := MeshInstance3D.new()
	var rope_tm := TorusMesh.new(); rope_tm.inner_radius = 0.09; rope_tm.outer_radius = 0.20; rope_tm.rings = 12; rope_tm.ring_segments = 6
	rope_mi.mesh = rope_tm; rope_mi.position = Vector3(0.18, 0.41, -1.10)
	rope_mi.material_override = _make_toon_mat(Color(0.82, 0.72, 0.50), Color(0.38, 0.32, 0.54), 0.14)
	_boat_pivot.add_child(rope_mi)

	# Boias laterais (vermelho queimado & creme)
	var buoy_tm := TorusMesh.new(); buoy_tm.inner_radius = 0.10; buoy_tm.outer_radius = 0.19; buoy_tm.rings = 12; buoy_tm.ring_segments = 6
	var buoy_mat := _make_toon_mat(Color(0.78, 0.26, 0.20), Color(0.36, 0.24, 0.48), 0.12)
	for side_b in [-1.0, 1.0]:
		var b_mi := MeshInstance3D.new()
		b_mi.mesh = buoy_tm
		b_mi.position = Vector3(side_b * 0.96, 0.28, 0.35)
		b_mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		b_mi.material_override = buoy_mat
		_boat_pivot.add_child(b_mi)

	# Remo / Leme articulado na popa (animado por BoatController via OarPivot)
	var oar_piv := Node3D.new()
	oar_piv.name = "OarPivot"
	oar_piv.position = Vector3(0.0, 0.43, 1.75)
	_boat_pivot.add_child(oar_piv)
	_add_box_beveled(oar_piv, Vector3(0.0, -0.08, 0.32), Vector3(0.07, 0.07, 0.85), Color(0.54, 0.34, 0.20), Vector3(-22.0, 0.0, 0.0), Color(0.36, 0.30, 0.52), 1)
	_add_box_beveled(oar_piv, Vector3(0.0, -0.19, 0.53), Vector3(0.10, 0.34, 0.28), Color(0.74, 0.28, 0.22), Vector3(-16.0, 0.0, 0.0), Color(0.36, 0.26, 0.50), 1)

	# Pequeno mastro de popa com bandeirola WA3 balançando (PennantPivot)
	var mast_mi := MeshInstance3D.new()
	var mast_cm := CylinderMesh.new(); mast_cm.top_radius = 0.03; mast_cm.bottom_radius = 0.045; mast_cm.height = 1.45; mast_cm.radial_segments = 8
	mast_mi.mesh = mast_cm; mast_mi.position = Vector3(0.56, 1.05, 1.50)
	mast_mi.material_override = _make_toon_mat(Color(0.54, 0.34, 0.20), Color(0.36, 0.30, 0.52), 0.12)
	_boat_pivot.add_child(mast_mi)
	var pen_piv := Node3D.new()
	pen_piv.name = "PennantPivot"
	pen_piv.position = Vector3(0.56, 1.66, 1.50)
	_boat_pivot.add_child(pen_piv)
	_add_box_beveled(pen_piv, Vector3(0.0, -0.08, 0.28), Vector3(0.03, 0.22, 0.56), Color(0.82, 0.24, 0.22), Vector3(0.0, 0.0, 0.0))

	# Lampião suspenso na proa (LanternPivot)
	_add_box_beveled(_boat_pivot, Vector3(0.0, 0.88, -1.78), Vector3(0.07, 0.62, 0.07), Color(0.46, 0.28, 0.18), Vector3(-14.0, 0.0, 0.0), Color(0.36, 0.30, 0.52), 1)
	var lan_piv := Node3D.new()
	lan_piv.name = "LanternPivot"
	lan_piv.position = Vector3(0.0, 1.15, -1.90)
	_boat_pivot.add_child(lan_piv)
	var lan_mat := StandardMaterial3D.new()
	lan_mat.albedo_color = Color(1.0, 0.84, 0.42)
	lan_mat.emission_enabled = true
	lan_mat.emission = Color(1.0, 0.74, 0.30)
	lan_mat.emission_energy_multiplier = 2.0
	var l_mi := MeshInstance3D.new(); var l_cm := CylinderMesh.new(); l_cm.top_radius = 0.07; l_cm.bottom_radius = 0.09; l_cm.height = 0.18; l_cm.radial_segments = 8
	l_mi.mesh = l_cm; l_mi.position = Vector3(0.0, -0.14, 0.0); l_mi.material_override = lan_mat
	lan_piv.add_child(l_mi)

func _sync_water_mask() -> void:
	if is_inside_tree() and is_instance_valid(_boat_pivot):
		_water_mat.set_shader_parameter("world_to_hull", _boat_pivot.global_transform.affine_inverse())

func _apply_toon_recursive(node: Node, _wind_amp: float, fallback_foliage: bool = false) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var m: MeshInstance3D = node
		for s in range(m.mesh.get_surface_count()):
			var src_mat := m.get_active_material(s)
			var mat := ShaderMaterial.new()
			mat.shader = _toon_shader
			var is_grass_tint: bool = fallback_foliage and _wind_amp >= 0.06
			if src_mat is BaseMaterial3D:
				var bm: BaseMaterial3D = src_mat
				var bc: Color = bm.albedo_color
				if is_grass_tint:
					bc = Color(0.46, 0.60, 0.32)
				elif fallback_foliage and bc.get_luminance() < 0.22:
					bc = Color(0.42, 0.56, 0.28)
				mat.set_shader_parameter("base_color", bc)
				if bm.albedo_texture != null and not is_grass_tint:
					mat.set_shader_parameter("albedo_tex", bm.albedo_texture)
					mat.set_shader_parameter("use_texture", true)
					mat.set_shader_parameter("use_triplanar", false)
			elif fallback_foliage:
				mat.set_shader_parameter("base_color", Color(0.44, 0.58, 0.30))
			mat.set_shader_parameter("shadow_tint", Color(0.32, 0.30, 0.56))
			mat.set_shader_parameter("hatch_strength", hatch_strength)
			mat.set_shader_parameter("watercolor_wash_strength", watercolor_wash_strength)
			mat.set_shader_parameter("watercolor_paper_strength", watercolor_paper_strength)
			mat.set_shader_parameter("pigment_edge_strength", pigment_edge_strength)
			if _wc_paper_tex != null and _wc_wash_tex != null:
				mat.set_shader_parameter("paper_tex", _wc_paper_tex)
				mat.set_shader_parameter("wash_tex", _wc_wash_tex)
				mat.set_shader_parameter("use_wc_maps", true)
			m.set_surface_override_material(s, mat)
	for child in node.get_children():
		_apply_toon_recursive(child, _wind_amp, fallback_foliage)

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
		var is_foliage: bool = ("Grass" in file_name) or ("Bush" in file_name) or ("Plant" in file_name) or ("Cactus" in file_name)
		_apply_toon_recursive(inst, wind_amp, is_foliage)

func _style_nature_container(node: Node, nature_root: Node) -> void:
	if node != nature_root and node is Node3D and (node.scene_file_path != "" or node is MeshInstance3D):
		var label: String = (node.scene_file_path + " " + node.name).to_lower()
		var is_foliage: bool = ("grass" in label) or ("bush" in label) or ("plant" in label) or ("cactus" in label)
		var wind_amp: float = 0.0
		if "grass" in label:
			wind_amp = 0.065
		elif "bush" in label:
			wind_amp = 0.045
		elif "plant" in label:
			wind_amp = 0.04
		elif "cactusflowers" in label:
			wind_amp = 0.02
		_apply_toon_recursive(node, wind_amp, is_foliage)
		return
	for child in node.get_children():
		_style_nature_container(child, nature_root)

func _spawn_glb_nature() -> void:
	var nature_root: Node = get_node_or_null("NatureAssets")
	if nature_root != null:
		_style_nature_container(nature_root, nature_root)
		return

	# Fallback caso NatureAssets não exista na cena
	var rocks := [
		{ "f": "Rock_1.glb", "x": 3.4,  "z": -1.8,  "s": 0.95, "y": 24.0 },
		{ "f": "Rock_3.glb", "x": 2.9,  "z": 6.4,   "s": 1.10, "y": 110.0 },
		{ "f": "Rock_5.glb", "x": 12.6, "z": 1.8,   "s": 1.25, "y": 65.0 },
		{ "f": "Rock_4.glb", "x": -1.8, "z": -1.2,  "s": 0.85, "y": 42.0 },
		{ "f": "Rock_6.glb", "x": -5.6, "z": 2.8,   "s": 1.15, "y": 15.0 },
		{ "f": "Rock_2.glb", "x": 7.6,  "z": -7.8,  "s": 1.35, "y": 80.0 },
		{ "f": "Rock_7.glb", "x": 13.8, "z": -6.0,  "s": 1.20, "y": 140.0 },
		{ "f": "Rock_2.glb", "x": 17.5, "z": -13.2, "s": 2.15, "y": 32.0 },
		{ "f": "Rock_5.glb", "x": 18.8, "z": -10.4, "s": 1.75, "y": 120.0 },
		{ "f": "Rock_3.glb", "x": 18.4, "z": 10.6,  "s": 2.10, "y": 75.0 },
		{ "f": "Rock_7.glb", "x": 19.8, "z": 7.2,   "s": 1.85, "y": 190.0 },
		{ "f": "Rock_6.glb", "x": 6.2,  "z": -18.5, "s": 2.25, "y": 48.0 },
		{ "f": "Rock_1.glb", "x": 11.4, "z": -17.8, "s": 1.90, "y": 145.0 },
	]
	for r in rocks:
		_spawn_glb_item(r.f, Vector3(r.x, _terrain_height(r.x, r.z), r.z), r.s, r.y, 0.0, -0.10)

	var plants := [
		{ "f": "Cactus_1.glb", "x": 3.8,  "z": -6.4, "s": 1.10, "y": 18.0, "w": 0.0 },
		{ "f": "Cactus_3.glb", "x": 16.5, "z": 1.8,  "s": 1.15, "y": 95.0, "w": 0.0 },
		{ "f": "CactusFlowers_5.glb", "x": 4.1, "z": 9.1, "s": 0.95, "y": 40.0, "w": 0.02 },
		{ "f": "Bush_1.glb",   "x": 4.4,  "z": -2.8, "s": 1.05, "y": 35.0, "w": 0.045 },
		{ "f": "Bush_2.glb",   "x": 15.2, "z": 3.6,  "s": 1.15, "y": 130.0,"w": 0.045 },
		{ "f": "Grass.glb",    "x": 4.6,  "z": 1.0,  "s": 1.10, "y": 10.0, "w": 0.065 },
		{ "f": "Grass.glb",    "x": 15.6, "z": 0.6,  "s": 1.05, "y": 75.0, "w": 0.065 },
		{ "f": "Plant_2.glb",  "x": 8.4,  "z": -5.6, "s": 1.00, "y": 50.0, "w": 0.04 },
		{ "f": "Plant_4.glb",  "x": 10.4, "z": 1.6,  "s": 0.95, "y": 25.0, "w": 0.04 },
	]
	for p in plants:
		_spawn_glb_item(p.f, Vector3(p.x, _terrain_height(p.x, p.z), p.z), p.s, p.y, p.w, -0.03)

func _collect_colliders_recursive(node: Node, out_cols: Array) -> void:
	if node is CollisionShape3D:
		var cs := node as CollisionShape3D
		if cs.get_parent().has_meta("nature_collision") and cs.shape is CylinderShape3D:
			var cylinder := cs.shape as CylinderShape3D
			var top := cs.global_position.y + cylinder.height * 0.5 * cs.global_basis.y.length()
			if top < _terrain_height(cs.global_position.x, cs.global_position.z) + 0.22:
				return
		if not cs.disabled and cs.shape != null:
			var gp: Vector3 = cs.global_position
			var gb: Basis = cs.global_basis
			if cs.shape is CylinderShape3D:
				var cyl := cs.shape as CylinderShape3D
				var s_rad: float = maxf(gb.x.length(), gb.z.length())
				out_cols.append({"type": "circle", "x": gp.x, "z": gp.z, "r": cyl.radius * s_rad})
			elif cs.shape is BoxShape3D:
				var bx := cs.shape as BoxShape3D
				var rx_v := Vector2(gb.x.x, gb.x.z)
				var fz_v := Vector2(gb.z.x, gb.z.z)
				var sx: float = rx_v.length()
				var sz: float = fz_v.length()
				if sx > 0.001 and sz > 0.001:
					out_cols.append({
						"type": "obb",
						"x": gp.x,
						"z": gp.z,
						"hx": bx.size.x * 0.5 * sx,
						"hz": bx.size.z * 0.5 * sz,
						"rx": rx_v.x / sx,
						"rz": rx_v.y / sx,
						"fx": fz_v.x / sz,
						"fz": fz_v.y / sz,
					})
	for child in node.get_children(true):
		_collect_colliders_recursive(child, out_cols)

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

	_ark_node = get_node_or_null("CampBuildings/Ark") as ArkScript
	_vesper_node = get_node_or_null("CampBuildings/Vesper") as VesperScript
	_bestiary_node = get_node_or_null("CampBuildings/Bestiary") as BestiaryScript
	_windmill_node = get_node_or_null("CampBuildings/Windmill") as WindmillScript
	_shipyard_node = get_node_or_null("CampBuildings/Shipyard") as ShipyardScript

	_camp = CampLandmarksScript.new() as CampLandmarks
	_camp.name = "CampLandmarks"
	add_child(_camp)
	_camp.bind_existing(_ark_node, _vesper_node, _bestiary_node, _windmill_node, _shipyard_node)
	_camp.setup(_toon_shader, terrain_cb, _tex_wood, _tex_stone, _tex_shingles, _tex_awning, _tex_ruin, _wc_paper_tex, _wc_wash_tex)
	_camp.set_watercolor_params(watercolor_wash_strength, watercolor_paper_strength, pigment_edge_strength, hatch_strength)

	_player = PlayerCtrlScript.new() as PlayerController
	_player.name = "PlayableAngler"
	add_child(_player)
	_player.setup(terrain_cb, _toon_shader)
	_player.set_pier_node(_pier)
	var start_world: Vector3 = _pier.to_global(Vector3(5.6, 0.0, 0.0)) if _pier != null else Vector3(5.6, 0.0, 3.5)
	_player.pos = Vector3(start_world.x, _terrain_height(start_world.x, start_world.z), start_world.z)
	_player.yaw = -PI * 0.5
	_player.position = _player.pos
	_player.rotation.y = _player.yaw
	_player.step_sfx_requested.connect(_on_player_step)

	var colliders: Array = []
	var buildings_group: Node = get_node_or_null("CampBuildings")
	var assets_group: Node = get_node_or_null("CampAssets")
	if buildings_group != null:
		_collect_colliders_recursive(buildings_group, colliders)
	if assets_group != null:
		_collect_colliders_recursive(assets_group, colliders)
	if _player_house != null and (buildings_group == null or not buildings_group.is_ancestor_of(_player_house)):
		_collect_colliders_recursive(_player_house, colliders)
	var nature := get_node_or_null("NatureAssets")
	if nature != null:
		_collect_colliders_recursive(nature, colliders)
	var landmarks := get_node_or_null("EditableLandmarks")
	if landmarks != null:
		for landmark in landmarks.get_children():
			if landmark.has_method("walk_colliders"):
				colliders.append_array(landmark.walk_colliders())
	if colliders.is_empty():
		colliders = [
			{"type": "circle", "x": 9.8, "z": -3.3, "r": 2.15},
			{"type": "circle", "x": 11.9, "z": 5.4, "r": 2.35},
			{"type": "circle", "x": 12.6, "z": 5.8, "r": 1.85},
			{"type": "circle", "x": 7.8, "z": 4.2, "r": 1.05},
			{"type": "circle", "x": -0.02, "z": 2.45, "r": 0.25},
		]
		for cc in _camp.get_colliders():
			colliders.append(cc)
	colliders.append({"type": "circle", "x": CampLandmarksScript.GUILD_POLE_POS.x, "z": CampLandmarksScript.GUILD_POLE_POS.z, "r": 0.65})
	_player.set_colliders(colliders)

	_lake_props = WorldLakePropsScript.new() as WorldLakeProps
	_lake_props.name = "WorldLakeProps"
	add_child(_lake_props)
	_lake_props.configure_layout(get_node_or_null("EditableLakeMarkers") as Node3D)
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
		_load_audio_opt("waterfall.ogg"),
		_wc_paper_tex,
		_wc_wash_tex,
		terrain_cb
	)
	_lake_props.golem_awakened.connect(_on_golem_awakened)
	_lake_props.cinematic_focus_requested.connect(_on_cinematic_focus)
	_water_mat.set_shader_parameter("falls_base", Vector2(_lake_props.waterfall_pos.x, _lake_props.waterfall_pos.z))
	_lake_props.collectible_picked.connect(_on_collectible_picked)

	var water_lap_stream: AudioStream = _load_audio_opt("water_lap.ogg")
	if water_lap_stream != null and "loop" in water_lap_stream:
		water_lap_stream.set("loop", true)

	_boat_ctrl = BoatCtrlScript.new() as BoatController
	_boat_ctrl.name = "BoatController"
	add_child(_boat_ctrl)
	_boat_ctrl.setup(_boat_pivot, wave_cb, terrain_cb, _toon_shader, water_lap_stream, _load_audio_opt("ark_gear_1.ogg"))
	var water_obstacles: Array = _lake_props.get_boat_obstacles().duplicate()
	if nature != null and nature.has_method("get_water_obstacles"):
		water_obstacles.append_array(nature.call("get_water_obstacles"))
	_boat_ctrl.set_obstacles(water_obstacles)
	_boat_ctrl.set_pier_node(_pier)

	_fishing = FishingSysScript.new() as FishingSystem
	_fishing.name = "FishingSystem"
	_fishing.windup_seconds = fishing_windup_seconds
	_fishing.wait_scale = fishing_wait_scale
	_fishing.reaction_scale = fishing_reaction_scale
	_fishing.technique_transition = fishing_technique_transition
	_fishing.splash_strength = fishing_splash_strength
	_fishing.cue_gain_db = fishing_cue_gain_db
	add_child(_fishing)
	_fishing.setup(
		_toon_shader,
		wave_cb,
		terrain_cb,
		_load_audio_opt("splash_small.ogg"),
		_load_audio_opt("splash_big.ogg"),
		_load_audio_opt("ether_crystal_1.ogg"),
		_load_audio_opt("fish_bucket_1.ogg"),
		_load_audio_opt("ether_crystal_2.ogg"),
		_load_audio_opt("ether_crystal_3.ogg"),
		_load_audio_opt("fish_bucket_2.ogg"),
		_load_audio_opt("ark_gear_1.ogg")
	)
	_fishing.fish_caught.connect(_on_fish_caught)
	_fishing.state_changed.connect(_on_fishing_state_changed)
	_fishing.rod_impulse.connect(_player.apply_rod_impulse)
	_fishing.battle_feedback.connect(_on_battle_feedback)
	_fishing.rank_up.connect(_on_rank_up)
	_fishing.order_completed.connect(_on_order_completed)
	_fishing.ether_rain_requested.connect(_on_ether_rain_requested)
	_fishing.milestone_unlocked.connect(_on_milestone_unlocked)
	_fishing.float_text_requested.connect(_on_float_text_requested)
	_fishing.vignette_flash_requested.connect(_on_vignette_flash_requested)

func _on_fishing_state_changed(state_name: String) -> void:
	if state_name == "BATTLE":
		_hook_impact = 0.22
	if state_name == "IDLE":
		_cast_button = 0
		_hook_impact = 0.0
	if state_name in ["CHARGING", "STRIKE", "BATTLE"]:
		_toast_timer = 0.0
	if state_name == "CAST_FLIGHT" and _fishing != null and not _free_cam_mode and not _cinematic_active:
		var flight := _fishing.get_cast_flight_snapshot()
		if FishingMotion.use_cast_slowdown(float(flight["distance"])) and not _cast_slow_active:
			_cast_previous_time_scale = Engine.time_scale
			_cast_slow_active = true
			_cast_slow_generation += 1
			Engine.time_scale = _cast_previous_time_scale * 0.68
			# Limite em tempo real para restaurar mesmo se a cena for pausada.
			var generation := _cast_slow_generation
			get_tree().create_timer(2.0, true, false, true).timeout.connect(func() -> void:
				if generation == _cast_slow_generation:
					_end_cast_slowdown()
			)
	elif state_name != "CAST_WINDUP":
		_end_cast_slowdown()

func _end_cast_slowdown() -> void:
	if _cast_slow_active:
		Engine.time_scale = _cast_previous_time_scale
		_cast_slow_active = false
		_cast_slow_generation += 1

func _exit_tree() -> void:
	_end_cast_slowdown()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _save_ready and not Engine.is_editor_hint():
		_save_progress()

func _make_weather_particles(amt: int, col: Color, drop_size: Vector3, box_ext: Vector3, grav: Vector3, life: float, vel_min: float, vel_max: float) -> CPUParticles3D:
	var em := CPUParticles3D.new()
	em.amount = amt
	em.lifetime = life
	em.emitting = false
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	em.emission_box_extents = box_ext
	em.direction = Vector3(0.12, -1.0, 0.05) if grav.y < 0.0 else Vector3(1.0, 0.15, 0.4)
	em.spread = 18.0 if grav.y < 0.0 else 120.0
	em.initial_velocity_min = vel_min
	em.initial_velocity_max = vel_max
	em.gravity = grav
	var bm := BoxMesh.new()
	bm.size = drop_size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.material = mat
	em.mesh = bm
	add_child(em)
	return em

func _setup_atmosphere_particles() -> void:
	_rain_particles = _make_weather_particles(150, Color(0.76, 0.88, 0.98, 0.65), Vector3(0.03, 0.48, 0.03), Vector3(18.0, 1.0, 18.0), Vector3(0.0, -14.0, 0.0), 1.05, 8.0, 12.0)
	_rain_particles.position = Vector3(0.0, 13.0, 0.0)

	_ether_particles = _make_weather_particles(110, Color(0.28, 0.96, 0.92, 0.85), Vector3(0.07, 0.24, 0.07), Vector3(18.0, 1.0, 18.0), Vector3(0.0, -5.5, 0.0), 1.85, 2.5, 5.0)
	_ether_particles.position = Vector3(0.0, 11.5, 0.0)

	_dust_particles = _make_weather_particles(32, Color(0.92, 0.80, 0.58, 0.42), Vector3(0.08, 0.08, 0.08), Vector3(8.0, 1.2, 8.0), Vector3(0.4, 0.05, 0.2), 3.4, 0.4, 1.1)
	_dust_particles.position = Vector3(9.5, 2.0, 2.2)

	_firefly_particles = _make_weather_particles(28, Color(0.84, 0.98, 0.48, 0.85), Vector3(0.07, 0.07, 0.07), Vector3(9.0, 1.4, 9.0), Vector3(0.0, 0.12, 0.0), 2.8, 0.25, 0.75)
	_firefly_particles.position = Vector3(8.2, 2.1, 2.8)

func _on_player_step(on_wood: bool) -> void:
	if _step_player == null:
		return
	var pool: Array[AudioStream] = _step_wood_streams if on_wood else _step_sand_streams
	if pool.is_empty():
		return
	_step_player.stream = pool[randi() % pool.size()]
	_step_player.pitch_scale = randf_range(0.94, 1.08)
	_step_player.play()

func _on_battle_feedback(msg: String) -> void:
	_toast_text = msg
	_toast_timer = 3.2

func _on_float_text_requested(txt: String, world_pos: Vector3, col: Color, is_crit: bool) -> void:
	if _float_layer == null:
		return
	for prev in _float_items:
		prev["offset_y"] = float(prev["offset_y"]) + 24.0
		prev["timer"] = minf(float(prev["timer"]), 0.6)
	while _float_items.size() >= 3:
		var old: Dictionary = _float_items.pop_front()
		var olbl: Label = old.get("label", null) as Label
		if olbl != null and is_instance_valid(olbl):
			olbl.queue_free()
	var lbl := Label.new()
	lbl.text = txt
	lbl.custom_minimum_size = Vector2(220.0, 24.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 18 if is_crit else 15)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.30) if is_crit else col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.06, 0.12, 0.92))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	_float_layer.add_child(lbl)
	_float_items.append({"label": lbl, "world_pos": world_pos, "offset_y": 24.0, "timer": 1.15 if is_crit else 0.95})

func _on_vignette_flash_requested(col: Color, intensity: float) -> void:
	_vignette_color = col
	_vignette_alpha = clampf(intensity, 0.0, 0.45)

func _on_fish_caught(_species_name: String, _length_cm: int, _coins_earned: int, _is_record: bool) -> void:
	if _fishing != null and not _fishing.last_catch_info.is_empty():
		_start_catch_reveal(_fishing.last_catch_info)
	_save_progress()

func _start_catch_reveal(info: Dictionary) -> void:
	_clear_catch_reveal()
	_catch_reveal_info = info.duplicate(true)
	var rarity := str(info.get("type", "COMUM"))
	var special := bool(info.get("is_record", false)) or rarity in ["ÚNICO", "LENDÁRIO"]
	_reveal_size = clampf(float(info.get("size_ratio", 0.5)), 0.0, 1.0)
	_catch_reveal_duration = 1.34 if special else (1.0 if rarity == "RARO" else 0.82)
	_catch_reveal_left = _catch_reveal_duration
	_catch_modal_open = true
	_player.play_catch_reveal(_catch_reveal_duration, _reveal_size)
	_refresh_hud()
	for sp_raw in _fishing.get_species_catalog():
		var sp: Dictionary = sp_raw
		if str(sp.get("id", "")) != str(info.get("id", "")):
			continue
		var bundle := FishModelsScript.instantiate_fish_node(sp, _fishing._fish_shader, _fishing._fish_atlas)
		_catch_reveal_holder = Node3D.new()
		add_child(_catch_reveal_holder)
		var model: Node3D = bundle["root"]
		_catch_reveal_mat = bundle["mat"] as ShaderMaterial
		var fit := lerpf(0.61, 1.04, _reveal_size) / maxf(0.55, float(sp.get("scale", 1.0)) * 1.15)
		model.scale = Vector3.ONE * fit
		_catch_reveal_holder.add_child(model)
		_catch_reveal_spray = CPUParticles3D.new()
		_catch_reveal_spray.one_shot = true
		_catch_reveal_spray.explosiveness = 0.85
		_catch_reveal_spray.amount = 26 if special else (15 if rarity == "RARO" else 8)
		_catch_reveal_spray.lifetime = 0.75
		_catch_reveal_spray.local_coords = false
		_catch_reveal_spray.emitting = false
		_catch_reveal_spray.direction = Vector3.UP
		_catch_reveal_spray.spread = 65.0
		_catch_reveal_spray.initial_velocity_min = 0.35
		_catch_reveal_spray.initial_velocity_max = 1.25
		_catch_reveal_spray.gravity = Vector3(0.0, -3.0, 0.0)
		var drop := SphereMesh.new()
		drop.radius = 0.025
		drop.height = 0.065
		drop.radial_segments = 6
		drop.rings = 3
		var drop_mat := StandardMaterial3D.new()
		drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		drop_mat.albedo_color = Color(0.96, 0.80, 0.42) if special else Color(0.66, 0.89, 0.95)
		drop.material = drop_mat
		_catch_reveal_spray.mesh = drop
		_catch_reveal_holder.add_child(_catch_reveal_spray)
		break

func _update_catch_reveal(delta: float) -> void:
	if _catch_reveal_left <= 0.0:
		return
	_catch_reveal_left = maxf(0.0, _catch_reveal_left - delta)
	if _catch_reveal_mat != null:
		_catch_reveal_mat.set_shader_parameter("swim_time", _time_elapsed)
		_catch_reveal_mat.set_shader_parameter("flex_amp", lerpf(0.065, 0.028, _reveal_size))
		_catch_reveal_mat.set_shader_parameter("flex_freq", lerpf(8.0, 4.2, _reveal_size))
	if _catch_reveal_holder != null and _cam != null and _player != null:
		var basis := _cam.global_basis.orthonormalized()
		var age := _catch_reveal_duration - _catch_reveal_left
		var lift := smoothstep(0.0, 0.36, age)
		var flick := sin(age * 13.0) * exp(-2.6 * age)
		var height := lerpf(0.38, 0.28, _reveal_size)
		var pos := _player.pos + Vector3.UP * 0.90 + basis.y * lerpf(0.01, height, lift) + basis.z * 0.65 + basis.x * lerpf(0.36, 0.48, _reveal_size)
		var pose := basis * Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, flick * 0.21)
		_catch_reveal_holder.global_transform = Transform3D(pose, pos)
		if not _catch_reveal_started and _catch_reveal_spray != null:
			_catch_reveal_started = true
			_catch_reveal_spray.restart()
			_catch_reveal_spray.emitting = true
	if _catch_reveal_left <= 0.0:
		_finish_catch_reveal()

func _clear_catch_reveal() -> void:
	_catch_reveal_left = 0.0
	_catch_reveal_started = false
	_catch_reveal_spray = null
	_catch_reveal_mat = null
	_catch_reveal_info.clear()
	if is_instance_valid(_catch_reveal_holder):
		_catch_reveal_holder.queue_free()
	_catch_reveal_holder = null
	if _player != null:
		_player.stop_catch_reveal()

func _finish_catch_reveal() -> void:
	var info := _catch_reveal_info.duplicate(true)
	_clear_catch_reveal()
	if not info.is_empty():
		_show_catch_card(info)

func _show_catch_card(info: Dictionary) -> void:
	if _catch_panel == null:
		return
	var stype: String = str(info.get("type", "COMUM"))
	var border_col: Color = Color(0.95, 0.78, 0.30, 0.96)
	if stype == "LENDÁRIO":
		border_col = Color(1.0, 0.85, 0.22, 0.98)
	elif stype == "ÚNICO":
		border_col = Color(0.82, 0.42, 0.98, 0.98)
	elif stype == "RARO":
		border_col = Color(0.32, 0.88, 0.98, 0.96)
	if _catch_panel_sb != null:
		_catch_panel_sb.border_color = border_col

	var tags: Array[String] = [stype]
	if bool(info.get("is_new", false)):
		tags.append("★ NOVA ESPÉCIE!")
	if bool(info.get("is_record", false)):
		tags.append("🏆 NOVO RECORDE!")
	if bool(info.get("perfect_seq", false)):
		tags.append("⚡ SINC PERFEITO (+20%)")
	_catch_banner_label.text = "  •  ".join(tags)

	var g: String = str(info.get("grade", "Normal"))
	var g_tag: String = "  [%s]" % g if g != "Normal" else ""
	_catch_title_label.text = "%s%s" % [str(info.get("name", "Peixe")), g_tag]

	var len_cm: int = int(info.get("length_cm", 0))
	var wt_kg: float = float(info.get("weight_kg", 0.0))
	var prev_r: int = int(info.get("prev_rec", 0))
	var rec_s := "Primeiro exemplar" if prev_r <= 0 else "Recorde de %d cm" % prev_r
	if bool(info.get("is_record", false)) and prev_r > 0:
		rec_s = "Recorde +%d cm" % (len_cm - prev_r)
	_catch_meta_label.text = "%d cm  •  %.2f kg  •  %s" % [len_cm, wt_kg, rec_s]

	var val_g: int = int(info.get("value", 0))
	var xp_g: int = int(info.get("xp_gain", 0))
	var score: Dictionary = info.get("score_breakdown", {})
	_catch_metrics_label.text = "Pontuação: %d/1000  •  Venda: %d Gella" % [int(info.get("score", 0)), val_g]
	if not score.is_empty():
		_catch_meta_label.text += "\nTamanho %d  •  Arremesso %d  •  Técnica %d\nFisgada %d  •  Controle %d" % [
			int(score.get("size", 0)), int(score.get("cast", 0)), int(score.get("technique", 0)),
			int(score.get("hook", 0)), int(score.get("control", 0))
		]
	_catch_xp_label.text = "+%d XP de Pesca" % xp_g
	_catch_lore_label.text = str(info.get("lore", ""))

	if _catch_3d_holder != null:
		for ch in _catch_3d_holder.get_children():
			ch.queue_free()
		_catch_3d_bundle.clear()
		var sp_found: Dictionary = {}
		if _fishing != null:
			var sid_target: String = str(info.get("id", ""))
			for sp_raw in _fishing.get_species_catalog():
				var spd: Dictionary = sp_raw
				if str(spd.get("id", "")) == sid_target:
					sp_found = spd
					break
			if not sp_found.is_empty() and _fishing._fish_shader != null:
				_catch_3d_bundle = FishModelsScript.instantiate_fish_node(sp_found, _fishing._fish_shader, _fishing._fish_atlas)
				var froot: Node3D = _catch_3d_bundle["root"] as Node3D
				var base_sc: float = float(sp_found.get("scale", 1.0)) * 1.15
				var norm_fit: float = 0.96 / maxf(0.55, base_sc)
				froot.scale = Vector3.ONE * norm_fit
				_catch_3d_holder.add_child(froot)
				_catch_3d_holder.rotation = Vector3(0.08, deg_to_rad(58.0), 0.0)

	_catch_modal_open = true
	_catch_panel.visible = true
	_refresh_hud()
	if _catch_intro != null:
		_catch_intro.kill()
	_catch_panel.pivot_offset = _catch_panel.size * 0.5
	_catch_panel.scale = Vector2.ONE * 0.94
	_catch_panel.modulate.a = 0.0
	_catch_intro = create_tween().set_parallel(true)
	_catch_intro.tween_property(_catch_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_catch_intro.tween_property(_catch_panel, "modulate:a", 1.0, 0.18)

func _close_catch_card() -> void:
	_clear_catch_reveal()
	_reveal_size = 0.5
	_catch_modal_open = false
	if _catch_intro != null:
		_catch_intro.kill()
	if _catch_3d_holder != null:
		for ch in _catch_3d_holder.get_children():
			ch.queue_free()
	_catch_3d_bundle.clear()
	if _catch_panel != null:
		_catch_panel.visible = false
	_refresh_hud()

func _on_milestone_unlocked(title: String, coins_reward: int, xp_reward: int) -> void:
	_toast_text = "MARCO DO BESTIÁRIO: %s! (+%d Gella, +%d XP)" % [title, coins_reward, xp_reward]
	_toast_timer = 4.8
	_save_progress()

func _on_golem_awakened() -> void:
	if _fishing != null:
		_fishing.set_world_conditions(_phase_idx, true, _weather_idx)
		_fishing.notify_golem_awakened()
	_toast_text = "O Golem Ancestral despertou! Guardião Abissal liberado no lago."
	_toast_timer = 4.5
	_save_progress()

func _on_rank_up(new_lv: int, rank_name: String, bonus_coins: int) -> void:
	var coin_txt: String = " (+%d Gella)" % bonus_coins if bonus_coins > 0 else ""
	_toast_text = "NOVA PATENTE Nv.%d: %s!%s" % [new_lv, rank_name, coin_txt]
	_toast_timer = 4.4

func _on_order_completed(order_title: String, is_story: bool) -> void:
	var prefix: String = "CONTRATO CONCLUÍDO" if is_story else "ENCOMENDA PRONTA"
	_toast_text = "%s: '%s'! Fale com o ARK para resgatar." % [prefix, order_title]
	_toast_timer = 4.2

func _on_ether_rain_requested() -> void:
	_apply_weather(2)
	_toast_text = "Chuva de Éter invocada pelo Caldo Real de Éter!"
	_toast_timer = 3.8
	_save_progress()

func _on_cinematic_focus(target_pos: Vector3, active: bool) -> void:
	_cinematic_active = active
	_cinematic_target = target_pos

func _on_collectible_picked(kind: String, label: String, count_now: int, max_count: int) -> void:
	var prefix: String = "FRAGMENTO"
	var xp_amt: int = 35
	if kind == "plank":
		prefix = "TÁBUA"
		xp_amt = 18
	elif kind == "wood":
		prefix = "MADEIRA ANTIGA"
		xp_amt = 15
	if _fishing != null:
		_fishing.grant_xp(xp_amt)
	_toast_text = "%s COLETADA: %s (%d/%d)  +%d XP" % [prefix, label, count_now, max_count, xp_amt]
	_toast_timer = 3.5
	_save_progress()

func _save_progress() -> void:
	if Engine.is_editor_hint() or _fishing == null or _lake_props == null or _boat_ctrl == null:
		return
	var data: Dictionary = {
		"version": 2,
		"phase_idx": _phase_idx,
		"oasis_clock": _clock,
		"weather_idx": _weather_idx,
		"fishing": _fishing.export_state(),
		"world": _lake_props.export_state(),
		"wood_boat_repaired": _boat_ctrl.wood_boat_repaired,
		"turbo_unlocked": _boat_ctrl.turbo_unlocked,
		"is_turbo_mode": _boat_ctrl.is_turbo_mode,
		"house_lv": _player_house.house_lv if _player_house != null else 1,
	}
	if _player != null:
		data["player"] = {"x": _player.pos.x, "z": _player.pos.z, "yaw": _player.yaw, "on_boat": _player.is_on_boat}
	data["boat"] = {"x": _boat_ctrl.pos.x, "z": _boat_ctrl.pos.z, "yaw": _boat_ctrl.yaw}
	if SaveStore.write_save(SAVE_PATH, data):
		_autosave_elapsed = 0.0

func _load_progress() -> void:
	if Engine.is_editor_hint():
		return
	var d: Dictionary = SaveStore.read_save(SAVE_PATH)
	if d.is_empty():
		return
	if d.has("fishing") and d["fishing"] is Dictionary and _fishing != null:
		_fishing.restore_state(d["fishing"] as Dictionary)
	if d.has("world") and d["world"] is Dictionary and _lake_props != null:
		_lake_props.restore_state(d["world"] as Dictionary)
	if _boat_ctrl != null:
		_boat_ctrl.wood_boat_repaired = bool(d.get("wood_boat_repaired", false))
		_boat_ctrl.turbo_unlocked = bool(d.get("turbo_unlocked", false))
		var use_turbo: bool = bool(d.get("is_turbo_mode", false)) and _boat_ctrl.turbo_unlocked
		_boat_ctrl.set_turbo_mode(use_turbo)
	if _player_house != null:
		_player_house.set_house_level(int(d.get("house_lv", 1)))
	if _shipyard_node != null and _lake_props != null:
		_shipyard_node.set_assembly_stage(_lake_props.fragments_installed)
	_restore_positions(d)
	_apply_time_phase(int(d.get("phase_idx", 1)))
	_clock = fposmod(float(d.get("oasis_clock",_clock)),5.)
	_apply_weather(int(d.get("weather_idx", 0)))
	_refresh_hud()

func _restore_positions(data: Dictionary) -> void:
	var boat: Variant = data.get("boat", {})
	var boat_valid := false
	if boat is Dictionary and (boat as Dictionary).has_all(["x", "z", "yaw"]) and _boat_ctrl != null:
		var b := boat as Dictionary
		var x := float(b["x"])
		var z := float(b["z"])
		var heading := float(b["yaw"])
		if is_finite(x) and is_finite(z) and is_finite(heading) and absf(x) < 100.0 and absf(z) < 100.0 and _terrain_height(x, z) < 0.22:
			if _boat_ctrl.touches_pier(x, z, heading):
				x = _boat_base_pos.x
				z = _boat_base_pos.z
				heading = _boat_base_yaw
			_boat_ctrl.pos.x = x
			_boat_ctrl.pos.z = z
			_boat_ctrl.yaw = heading
			_boat_ctrl.velocity = 0.0
			_boat_ctrl.update_boat(0.016, _time_elapsed, false, 0.0, 0.0)
			boat_valid = true
	var player: Variant = data.get("player", {})
	if not (player is Dictionary) or _player == null:
		return
	var p := player as Dictionary
	if not p.has_all(["x", "z", "yaw"]):
		return
	var x := float(p["x"])
	var z := float(p["z"])
	var heading := float(p["yaw"])
	if not is_finite(x) or not is_finite(z) or not is_finite(heading) or absf(x) >= 100.0 or absf(z) >= 100.0:
		return
	if bool(p.get("on_boat", false)) and boat_valid:
		_player.is_on_boat = true
		_player.update_on_boat(0.016, _boat_ctrl.get_seat_world_position(), _boat_ctrl.yaw + PI)
	elif _player._can_stand_at(x, z):
		_player.pos = Vector3(x, _player._surface_height_at(x, z), z)
		_player.yaw = heading
		_player.position = _player.pos
		_player.rotation.y = heading

func _reset_progress() -> void:
	SaveStore.delete_save(SAVE_PATH)
	_autosave_elapsed = 0.0
	if _fishing != null:
		_fishing.reset_state()
	if _lake_props != null:
		_lake_props.reset_collectibles()
	if _boat_ctrl != null:
		_boat_ctrl.wood_boat_repaired = false
		_boat_ctrl.turbo_unlocked = false
		_boat_ctrl.set_turbo_mode(false)
	if _player_house != null:
		_player_house.set_house_level(1)
	if _shipyard_node != null:
		_shipyard_node.set_assembly_stage(0)
	_cinematic_active = false
	_apply_time_phase(1)
	_apply_weather(0)
	_refresh_hud()
	_toast_text = "Progresso reiniciado para um novo jogo!"
	_toast_timer = 3.5

func _spawn_loop_audio(file_name: String, volume_db_val: float) -> AudioStreamPlayer:
	var stream := _load_audio_opt(file_name)
	if stream == null:
		return null
	if "loop" in stream:
		stream.set("loop", true)
	var asp := AudioStreamPlayer.new()
	asp.stream = stream
	asp.volume_db = volume_db_val
	asp.autoplay = true
	add_child(asp)
	return asp

func _spawn_spatial_audio(file_name: String, world_pos: Vector3, volume_db_val: float, max_dist: float) -> AudioStreamPlayer3D:
	var stream := _load_audio_opt(file_name)
	if stream == null:
		return null
	if "loop" in stream:
		stream.set("loop", true)
	var asp3d := AudioStreamPlayer3D.new()
	asp3d.stream = stream
	asp3d.volume_db = volume_db_val
	asp3d.unit_size = 3.2
	asp3d.max_distance = max_dist
	asp3d.position = world_pos
	asp3d.autoplay = true
	add_child(asp3d)
	return asp3d

func _setup_ambient_audio() -> void:
	_spawn_loop_audio("wind.ogg", -16.0)
	_spawn_loop_audio("water_lap.ogg", -14.0)

	_amb_birds_dawn = _spawn_loop_audio("birds_dawn.ogg", -60.0)
	_amb_crickets = _spawn_loop_audio("crickets_night.ogg", -60.0)
	_amb_rain = _spawn_loop_audio("rain.ogg", -60.0)

	var cf_pos: Vector3 = _campfire_node.global_position if (_campfire_node != null and _campfire_node.is_inside_tree()) else Vector3(5.4659, 1.32, 5.8466)
	_amb_campfire_3d = _spawn_spatial_audio("campfire.ogg", cf_pos + Vector3(0.0, 0.35, 0.0), -8.0, 16.0)
	_amb_ruins_drip_3d = _spawn_spatial_audio("ruins_drip.ogg", Vector3(-4.4, 0.4, 0.2), -11.0, 18.0)

func _make_hud_box(_bg: Color, border: Color) -> StyleBoxFlat:
	return FilgaiaUI.panel_box(FilgaiaUI.JADE if border.g > border.r else FilgaiaUI.BRASS)

func _setup_hud() -> void:
	var cl: CanvasLayer = CanvasLayer.new()
	add_child(cl)
	var ui_root := Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = FilgaiaUI.create_theme()
	cl.add_child(ui_root)

	_vignette_overlay = ColorRect.new()
	_vignette_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_vignette_overlay.visible = false
	ui_root.add_child(_vignette_overlay)

	_float_layer = Control.new()
	_float_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(_float_layer)

	var panel: PanelContainer = PanelContainer.new()
	_status_panel = panel
	panel.position = Vector2(18, 18)
	panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.08, 0.09, 0.14, 0.80), Color(0.84, 0.66, 0.34, 0.92)))
	ui_root.add_child(panel)
	var status_column := VBoxContainer.new()
	status_column.add_theme_constant_override("separation", 3)
	panel.add_child(status_column)
	var masthead := Label.new()
	masthead.text = "WILD WATERS"
	FilgaiaUI.heading(masthead, 23)
	status_column.add_child(masthead)
	var location := Label.new()
	location.text = "FILGAIA  /  CÂNION 1.0"
	location.add_theme_color_override("font_color", FilgaiaUI.JADE)
	location.add_theme_font_size_override("font_size", 13)
	status_column.add_child(location)
	status_column.add_child(HSeparator.new())

	_hud_label = Label.new()
	_hud_label.add_theme_color_override("font_color", FilgaiaUI.IVORY)
	_hud_label.add_theme_font_size_override("font_size", 16)
	status_column.add_child(_hud_label)
	_quest_label = Label.new()
	_quest_label.custom_minimum_size.x = 330
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_label.add_theme_color_override("font_color", FilgaiaUI.JADE)
	_quest_label.add_theme_font_size_override("font_size", 15)
	status_column.add_child(_quest_label)
	var help_button := Button.new()
	help_button.text = "H  •  Controles"
	help_button.focus_mode = Control.FOCUS_NONE
	help_button.pressed.connect(_open_controls_help)
	status_column.add_child(help_button)
	var bag_button := Button.new()
	bag_button.text = "I  •  Bolsa do viajante"
	bag_button.focus_mode = Control.FOCUS_NONE
	bag_button.pressed.connect(func() -> void: _open_frontier_menu("inventory"))
	status_column.add_child(bag_button)

	_area_banner_panel = PanelContainer.new()
	_area_banner_panel.anchor_left = 0.5
	_area_banner_panel.anchor_right = 0.5
	_area_banner_panel.offset_left = -220
	_area_banner_panel.offset_right = 220
	_area_banner_panel.offset_top = 88
	_area_banner_panel.offset_bottom = 136
	_area_banner_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.06, 0.08, 0.14, 0.86), Color(0.92, 0.74, 0.34, 0.95)))
	ui_root.add_child(_area_banner_panel)
	var b_lbl := Label.new()
	b_lbl.text = "CÂNION DE FILGAIA  •  ÁREA 1.0  •  BACIA DAS RUÍNAS"
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.74))
	b_lbl.add_theme_font_size_override("font_size", 14)
	_area_banner_panel.add_child(b_lbl)

	# Top-right Depth Sonar Radar [X]
	_sonar_panel = PanelContainer.new()
	_sonar_panel.anchor_left = 1.0
	_sonar_panel.anchor_right = 1.0
	_sonar_panel.offset_left = -430
	_sonar_panel.offset_right = -18
	_sonar_panel.offset_top = 18
	_sonar_panel.offset_bottom = 266
	_sonar_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.05, 0.10, 0.15, 0.88), Color(0.28, 0.90, 0.86, 0.92)))
	ui_root.add_child(_sonar_panel)

	var son_vb := VBoxContainer.new()
	son_vb.add_theme_constant_override("separation", 6)
	_sonar_panel.add_child(son_vb)

	_sonar_radar = SonarRadarScript.new() as SonarRadarScript
	_sonar_radar.custom_minimum_size = Vector2(384, 130)
	son_vb.add_child(_sonar_radar)

	_sonar_label = Label.new()
	_sonar_label.add_theme_color_override("font_color", Color(0.84, 0.98, 0.95))
	_sonar_label.add_theme_font_size_override("font_size", 12)
	son_vb.add_child(_sonar_label)

	# Bottom-center interaction / fishing / toast prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -350
	_prompt_panel.offset_right = 350
	_prompt_panel.offset_top = -74
	_prompt_panel.offset_bottom = -20
	_prompt_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.09, 0.10, 0.16, 0.86), Color(0.90, 0.72, 0.36, 0.95)))
	ui_root.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.82))
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_panel.add_child(_prompt_label)

	# 1) Barra de Arremesso com Zona Verde Ideal (CHARGING)
	_cast_panel = PanelContainer.new()
	_cast_panel.anchor_left = 0.5
	_cast_panel.anchor_right = 0.5
	_cast_panel.anchor_top = 1.0
	_cast_panel.anchor_bottom = 1.0
	_cast_panel.offset_left = -215
	_cast_panel.offset_right = 215
	_cast_panel.offset_top = -152
	_cast_panel.offset_bottom = -84
	_cast_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.08, 0.11, 0.18, 0.92), Color(0.95, 0.78, 0.30, 0.95)))
	_cast_panel.visible = false
	ui_root.add_child(_cast_panel)

	var c_vb: VBoxContainer = VBoxContainer.new()
	c_vb.add_theme_constant_override("separation", 6)
	_cast_panel.add_child(c_vb)

	_cast_label = Label.new()
	_cast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cast_label.add_theme_font_size_override("font_size", 14)
	c_vb.add_child(_cast_label)

	var c_track := Control.new()
	c_track.custom_minimum_size = Vector2(394, 18)
	c_vb.add_child(c_track)

	_cast_bar = ProgressBar.new()
	_cast_bar.min_value = 0.0
	_cast_bar.max_value = 100.0
	_cast_bar.show_percentage = false
	_cast_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	var cast_bg_sb := StyleBoxFlat.new()
	cast_bg_sb.bg_color = Color(0.05, 0.08, 0.14, 0.95)
	cast_bg_sb.border_color = Color(0.35, 0.44, 0.56, 0.75)
	cast_bg_sb.set_border_width_all(1)
	cast_bg_sb.set_corner_radius_all(4)
	_cast_bar.add_theme_stylebox_override("background", cast_bg_sb)
	_cast_fill_sb = StyleBoxFlat.new()
	_cast_fill_sb.bg_color = Color(0.96, 0.72, 0.22)
	_cast_fill_sb.set_corner_radius_all(4)
	_cast_bar.add_theme_stylebox_override("fill", _cast_fill_sb)
	c_track.add_child(_cast_bar)

	_cast_sweet_rect = ColorRect.new()
	_cast_sweet_rect.anchor_left = 0.42
	_cast_sweet_rect.anchor_right = 0.58
	_cast_sweet_rect.anchor_top = 0.0
	_cast_sweet_rect.anchor_bottom = 1.0
	_cast_sweet_rect.color = Color(0.28, 0.98, 0.58, 0.32)
	_cast_sweet_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_track.add_child(_cast_sweet_rect)

	# 1b) Painel das 4 Técnicas Livres (WAITING antes do ataque SINC: W, A, S, D + Ritmo SINC)
	_free_tech_panel = PanelContainer.new()
	_free_tech_panel.anchor_left = 0.5
	_free_tech_panel.anchor_right = 0.5
	_free_tech_panel.anchor_top = 1.0
	_free_tech_panel.anchor_bottom = 1.0
	_free_tech_panel.offset_left = -335
	_free_tech_panel.offset_right = 335
	_free_tech_panel.offset_top = -188
	_free_tech_panel.offset_bottom = -82
	_free_tech_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.07, 0.10, 0.18, 0.92), Color(0.32, 0.88, 0.96, 0.92)))
	_free_tech_panel.visible = false
	ui_root.add_child(_free_tech_panel)

	var ft_vb := VBoxContainer.new()
	ft_vb.add_theme_constant_override("separation", 6)
	_free_tech_panel.add_child(ft_vb)

	_free_tech_level_label = Label.new()
	_free_tech_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_free_tech_level_label.add_theme_font_size_override("font_size", 13)
	_free_tech_level_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.50))
	ft_vb.add_child(_free_tech_level_label)

	var ft_track := Control.new()
	ft_track.custom_minimum_size = Vector2(630, 10)
	ft_vb.add_child(ft_track)

	_free_tech_sinc_bar = ProgressBar.new()
	_free_tech_sinc_bar.min_value = 0.0
	_free_tech_sinc_bar.max_value = 100.0
	_free_tech_sinc_bar.show_percentage = false
	_free_tech_sinc_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ft_bg_sb := StyleBoxFlat.new()
	ft_bg_sb.bg_color = Color(0.05, 0.08, 0.14, 0.95)
	ft_bg_sb.set_corner_radius_all(3)
	_free_tech_sinc_bar.add_theme_stylebox_override("background", ft_bg_sb)
	_free_tech_sinc_sb = StyleBoxFlat.new()
	_free_tech_sinc_sb.bg_color = Color(0.32, 0.62, 0.88)
	_free_tech_sinc_sb.set_corner_radius_all(3)
	_free_tech_sinc_bar.add_theme_stylebox_override("fill", _free_tech_sinc_sb)
	ft_track.add_child(_free_tech_sinc_bar)

	var ft_sweet := ColorRect.new()
	ft_sweet.anchor_left = 0.24
	ft_sweet.anchor_right = 0.70
	ft_sweet.anchor_top = 0.0
	ft_sweet.anchor_bottom = 1.0
	ft_sweet.color = Color(0.26, 0.98, 0.58, 0.30)
	ft_sweet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ft_track.add_child(ft_sweet)

	var ft_row := HBoxContainer.new()
	ft_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ft_row.add_theme_constant_override("separation", 8)
	ft_vb.add_child(ft_row)

	var pill_defs := [
		{"key": "TWITCHING", "text": "TWITCH [A↔D]", "color": Color(0.40, 0.91, 0.98)},
		{"key": "PULO_DUPLO", "text": "PULO [W→W]", "color": Color(1.0, 0.94, 0.54)},
		{"key": "QUEDA_FUNDO", "text": "FUNDO [S→S]", "color": Color(0.58, 0.78, 1.0)},
		{"key": "ONDA_TRIPLA", "text": "ONDA [A→S→D]", "color": Color(0.37, 0.92, 0.83)},
	]
	_free_tech_pills.clear()
	for pd in pill_defs:
		var p_box := PanelContainer.new()
		var p_sb := StyleBoxFlat.new()
		var pc: Color = pd["color"]
		p_sb.bg_color = Color(0.08, 0.12, 0.20, 0.88)
		p_sb.border_color = Color(pc.r, pc.g, pc.b, 0.55)
		p_sb.set_border_width_all(2)
		p_sb.set_corner_radius_all(5)
		p_sb.set_content_margin_all(5)
		p_box.add_theme_stylebox_override("panel", p_sb)
		var p_lbl := Label.new()
		p_lbl.text = str(pd["text"])
		p_lbl.add_theme_font_size_override("font_size", 13)
		p_lbl.add_theme_color_override("font_color", pc)
		p_box.add_child(p_lbl)
		ft_row.add_child(p_box)
		_free_tech_pills[str(pd["key"])] = {"sb": p_sb, "lbl": p_lbl, "color": pc, "text": str(pd["text"])}

	# 2) Menu Horizontal de Comandos SINC (WAITING quando peixe ataca a isca)
	_sinc_panel = PanelContainer.new()
	_sinc_panel.anchor_left = 0.5
	_sinc_panel.anchor_right = 0.5
	_sinc_panel.anchor_top = 1.0
	_sinc_panel.anchor_bottom = 1.0
	_sinc_panel.offset_left = -265
	_sinc_panel.offset_right = 265
	_sinc_panel.offset_top = -208
	_sinc_panel.offset_bottom = -82
	_sinc_panel_sb = _make_hud_box(Color(0.08, 0.11, 0.19, 0.94), Color(0.32, 0.90, 0.96, 0.96))
	_sinc_panel.add_theme_stylebox_override("panel", _sinc_panel_sb)
	_sinc_panel.visible = false
	ui_root.add_child(_sinc_panel)

	var sinc_vb: VBoxContainer = VBoxContainer.new()
	sinc_vb.add_theme_constant_override("separation", 5)
	_sinc_panel.add_child(sinc_vb)

	var s_hdr := HBoxContainer.new()
	s_hdr.add_theme_constant_override("separation", 10)
	sinc_vb.add_child(s_hdr)

	_sinc_title_label = Label.new()
	_sinc_title_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
	_sinc_title_label.add_theme_font_size_override("font_size", 15)
	_sinc_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_hdr.add_child(_sinc_title_label)

	_sinc_pips_label = Label.new()
	_sinc_pips_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.98))
	_sinc_pips_label.add_theme_font_size_override("font_size", 15)
	s_hdr.add_child(_sinc_pips_label)

	var s_mid := HBoxContainer.new()
	s_mid.add_theme_constant_override("separation", 8)
	sinc_vb.add_child(s_mid)

	_sinc_keys_box = HBoxContainer.new()
	_sinc_keys_box.add_theme_constant_override("separation", 6)
	_sinc_keys_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_sinc_keys_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_mid.add_child(_sinc_keys_box)

	_sinc_state_label = Label.new()
	_sinc_state_label.custom_minimum_size = Vector2(48, 0)
	_sinc_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sinc_state_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_sinc_state_label.add_theme_font_size_override("font_size", 14)
	s_mid.add_child(_sinc_state_label)

	_sinc_bar = ProgressBar.new()
	_sinc_bar.min_value = 0.0
	_sinc_bar.max_value = 100.0
	_sinc_bar.show_percentage = false
	_sinc_bar.custom_minimum_size = Vector2(490, 10)
	var sinc_bg_sb := StyleBoxFlat.new()
	sinc_bg_sb.bg_color = Color(0.05, 0.08, 0.14, 0.92)
	sinc_bg_sb.set_corner_radius_all(3)
	_sinc_bar.add_theme_stylebox_override("background", sinc_bg_sb)
	_sinc_fill_sb = StyleBoxFlat.new()
	_sinc_fill_sb.bg_color = Color(0.22, 0.88, 0.98)
	_sinc_fill_sb.set_corner_radius_all(3)
	_sinc_bar.add_theme_stylebox_override("fill", _sinc_fill_sb)
	sinc_vb.add_child(_sinc_bar)

	_sinc_timer_bar = ProgressBar.new()
	_sinc_timer_bar.min_value = 0.0
	_sinc_timer_bar.max_value = 100.0
	_sinc_timer_bar.show_percentage = false
	_sinc_timer_bar.custom_minimum_size = Vector2(490, 6)
	var st_bg_sb := StyleBoxFlat.new()
	st_bg_sb.bg_color = Color(0.06, 0.06, 0.10, 0.85)
	st_bg_sb.set_corner_radius_all(2)
	_sinc_timer_bar.add_theme_stylebox_override("background", st_bg_sb)
	var st_fill_sb := StyleBoxFlat.new()
	st_fill_sb.bg_color = Color(0.96, 0.72, 0.24)
	st_fill_sb.set_corner_radius_all(2)
	_sinc_timer_bar.add_theme_stylebox_override("fill", st_fill_sb)
	sinc_vb.add_child(_sinc_timer_bar)

	_sinc_sub_label = Label.new()
	_sinc_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sinc_sub_label.add_theme_color_override("font_color", Color(0.76, 0.88, 0.98))
	_sinc_sub_label.add_theme_font_size_override("font_size", 12)
	sinc_vb.add_child(_sinc_sub_label)

	# 3) HUD da Batalha Direcional + Distância + Tensão + Bobina Voltaica
	_battle_panel = PanelContainer.new()
	_battle_panel.anchor_left = 0.5
	_battle_panel.anchor_right = 0.5
	_battle_panel.anchor_top = 1.0
	_battle_panel.anchor_bottom = 1.0
	_battle_panel.offset_left = -285
	_battle_panel.offset_right = 285
	_battle_panel.offset_top = -232
	_battle_panel.offset_bottom = -82
	_battle_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.10, 0.09, 0.16, 0.94), Color(0.30, 0.92, 0.86, 0.95)))
	_battle_panel.visible = false
	ui_root.add_child(_battle_panel)

	var b_vb: VBoxContainer = VBoxContainer.new()
	b_vb.add_theme_constant_override("separation", 5)
	_battle_panel.add_child(b_vb)

	_battle_label = Label.new()
	_battle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_battle_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	_battle_label.add_theme_font_size_override("font_size", 14)
	b_vb.add_child(_battle_label)

	_battle_action_label = Label.new()
	_battle_action_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_battle_action_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.65))
	_battle_action_label.add_theme_font_size_override("font_size", 15)
	b_vb.add_child(_battle_action_label)

	_battle_bar = ProgressBar.new()
	_battle_bar.min_value = 0.0
	_battle_bar.max_value = 100.0
	_battle_bar.show_percentage = false
	_battle_bar.custom_minimum_size = Vector2(510, 15)
	var b_bg_sb := StyleBoxFlat.new()
	b_bg_sb.bg_color = Color(0.06, 0.10, 0.16, 0.92)
	b_bg_sb.set_corner_radius_all(3)
	_battle_bar.add_theme_stylebox_override("background", b_bg_sb)
	var b_fill_sb := StyleBoxFlat.new()
	b_fill_sb.bg_color = Color(0.24, 0.78, 0.96)
	b_fill_sb.set_corner_radius_all(3)
	_battle_bar.add_theme_stylebox_override("fill", b_fill_sb)
	b_vb.add_child(_battle_bar)

	_battle_sub_label = Label.new()
	_battle_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_battle_sub_label.add_theme_color_override("font_color", Color(0.76, 0.94, 1.0))
	_battle_sub_label.add_theme_font_size_override("font_size", 13)
	b_vb.add_child(_battle_sub_label)

	_tension_bar = ProgressBar.new()
	_tension_bar.min_value = 0.0
	_tension_bar.max_value = 100.0
	_tension_bar.show_percentage = false
	_tension_bar.custom_minimum_size = Vector2(190, 18)
	var t_bg_sb := StyleBoxFlat.new()
	t_bg_sb.bg_color = Color(0.06, 0.06, 0.10, 0.92)
	t_bg_sb.set_corner_radius_all(3)
	_tension_bar.add_theme_stylebox_override("background", t_bg_sb)
	_tension_fill_sb = StyleBoxFlat.new()
	_tension_fill_sb.bg_color = Color(0.20, 0.84, 0.52)
	_tension_fill_sb.set_corner_radius_all(3)
	_tension_bar.add_theme_stylebox_override("fill", _tension_fill_sb)
	_tension_panel = PanelContainer.new()
	_tension_panel.anchor_top = 1.0
	_tension_panel.anchor_bottom = 1.0
	_tension_panel.offset_left = 20
	_tension_panel.offset_right = 250
	_tension_panel.offset_top = -112
	_tension_panel.offset_bottom = -20
	_tension_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.10, 0.09, 0.16, 0.94), Color(0.30, 0.92, 0.86, 0.95)))
	_tension_panel.visible = false
	ui_root.add_child(_tension_panel)
	var tension_box := VBoxContainer.new()
	_tension_panel.add_child(tension_box)
	_tension_label = Label.new()
	_tension_label.add_theme_font_size_override("font_size", 15)
	tension_box.add_child(_tension_label)
	tension_box.add_child(_tension_bar)

	_modal_shade = ColorRect.new()
	_modal_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_shade.color = Color(0.025, 0.045, 0.035, 0.48)
	_modal_shade.visible = false
	ui_root.add_child(_modal_shade)

	# 4) Card de Vitrine de Captura (Catch Presentation + Preview 3D)
	_catch_panel = PanelContainer.new()
	_catch_panel.anchor_left = 0.5
	_catch_panel.anchor_right = 0.5
	_catch_panel.anchor_top = 0.5
	_catch_panel.anchor_bottom = 0.5
	_catch_panel.offset_left = -260
	_catch_panel.offset_right = 260
	_catch_panel.offset_top = -320
	_catch_panel.offset_bottom = 320
	_catch_panel_sb = _make_hud_box(Color(0.08, 0.10, 0.17, 0.96), Color(0.95, 0.78, 0.30, 0.96))
	_catch_panel.add_theme_stylebox_override("panel", _catch_panel_sb)
	_catch_panel.visible = false
	ui_root.add_child(_catch_panel)

	var cap_vb := VBoxContainer.new()
	cap_vb.add_theme_constant_override("separation", 6)
	_catch_panel.add_child(cap_vb)

	_catch_banner_label = Label.new()
	_catch_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_banner_label.add_theme_color_override("font_color", Color(0.99, 0.86, 0.38))
	_catch_banner_label.add_theme_font_size_override("font_size", 13)
	cap_vb.add_child(_catch_banner_label)

	var cap_vp_box := PanelContainer.new()
	cap_vp_box.add_theme_stylebox_override("panel", _make_hud_box(Color(0.03, 0.08, 0.14, 0.92), Color(0.28, 0.74, 0.88, 0.65)))
	cap_vb.add_child(cap_vp_box)

	var cap_svc := SubViewportContainer.new()
	cap_svc.custom_minimum_size = Vector2(480, 230)
	cap_svc.stretch = true
	cap_vp_box.add_child(cap_svc)

	_catch_viewport = SubViewport.new()
	_catch_viewport.own_world_3d = true
	_catch_viewport.transparent_bg = true
	_catch_viewport.msaa_3d = SubViewport.MSAA_4X
	_catch_viewport.size = Vector2i(480, 230)
	cap_svc.add_child(_catch_viewport)

	var vp_env := Environment.new()
	vp_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	vp_env.ambient_light_color = Color(0.86, 0.90, 1.0)
	vp_env.ambient_light_energy = 0.82
	var vp_we := WorldEnvironment.new()
	vp_we.environment = vp_env
	_catch_viewport.add_child(vp_we)

	var vp_key := DirectionalLight3D.new()
	vp_key.rotation_degrees = Vector3(-34.0, 36.0, 0.0)
	vp_key.light_energy = 1.45
	_catch_viewport.add_child(vp_key)

	var vp_cam := Camera3D.new()
	vp_cam.position = Vector3(0.0, 0.18, 2.05)
	vp_cam.fov = 42.0
	_catch_viewport.add_child(vp_cam)
	vp_cam.look_at(Vector3.ZERO, Vector3.UP)

	_catch_3d_holder = Node3D.new()
	_catch_viewport.add_child(_catch_3d_holder)

	_catch_title_label = Label.new()
	_catch_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_title_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	_catch_title_label.add_theme_font_size_override("font_size", 20)
	cap_vb.add_child(_catch_title_label)

	_catch_meta_label = Label.new()
	_catch_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_meta_label.add_theme_color_override("font_color", Color(0.76, 0.92, 1.0))
	_catch_meta_label.add_theme_font_size_override("font_size", 14)
	cap_vb.add_child(_catch_meta_label)

	_catch_metrics_label = Label.new()
	_catch_metrics_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_metrics_label.add_theme_color_override("font_color", Color(0.88, 0.94, 0.98))
	_catch_metrics_label.add_theme_font_size_override("font_size", 14)
	cap_vb.add_child(_catch_metrics_label)

	_catch_xp_label = Label.new()
	_catch_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_xp_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.68))
	_catch_xp_label.add_theme_font_size_override("font_size", 14)
	cap_vb.add_child(_catch_xp_label)

	_catch_lore_label = Label.new()
	_catch_lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_catch_lore_label.custom_minimum_size = Vector2(360, 64)
	_catch_lore_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_catch_lore_label.add_theme_color_override("font_color", Color(0.80, 0.85, 0.92))
	_catch_lore_label.add_theme_font_size_override("font_size", 12)
	cap_vb.add_child(_catch_lore_label)

	var cap_btn := Button.new()
	cap_btn.text = "[Espaço / E] Continuar     [Esc] Fechar"
	cap_btn.pressed.connect(_close_catch_card)
	cap_vb.add_child(cap_btn)

	# Interactive Bait Shop & Gear Modal (Varas, Iscas, Bobina Voltaica & Venda)
	_shop_panel = PanelContainer.new()
	_shop_panel.anchor_left = 0.5
	_shop_panel.anchor_right = 0.5
	_shop_panel.anchor_top = 0.5
	_shop_panel.anchor_bottom = 0.5
	_shop_panel.offset_left = -400
	_shop_panel.offset_right = 400
	_shop_panel.offset_top = -300
	_shop_panel.offset_bottom = 300
	_shop_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.09, 0.08, 0.12, 0.95), Color(0.88, 0.66, 0.30, 0.98)))
	_shop_panel.visible = false
	ui_root.add_child(_shop_panel)

	var s_vb: VBoxContainer = VBoxContainer.new()
	s_vb.add_theme_constant_override("separation", 8)
	_shop_panel.add_child(s_vb)

	var s_title: Label = Label.new()
	s_title.text = "LOJA DE ISCAS & EQUIPAMENTOS • FILGAIA"
	s_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.40))
	s_title.add_theme_font_size_override("font_size", 18)
	s_vb.add_child(s_title)

	_shop_info_label = Label.new()
	_shop_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shop_info_label.add_theme_color_override("font_color", Color(0.94, 0.91, 0.82))
	_shop_info_label.add_theme_font_size_override("font_size", 14)
	s_vb.add_child(_shop_info_label)

	var s_scroll: ScrollContainer = ScrollContainer.new()
	s_scroll.custom_minimum_size = Vector2(750, 390)
	s_vb.add_child(s_scroll)

	_shop_gear_box = VBoxContainer.new()
	_shop_gear_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_gear_box.add_theme_constant_override("separation", 6)
	s_scroll.add_child(_shop_gear_box)

	var s_hb: HBoxContainer = HBoxContainer.new()
	s_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	s_hb.add_theme_constant_override("separation", 16)
	s_vb.add_child(s_hb)

	var btn_sell: Button = Button.new()
	btn_sell.text = "Abrir balcão de vendas"
	btn_sell.pressed.connect(_open_sales_from_shop)
	s_hb.add_child(btn_sell)

	var btn_close: Button = Button.new()
	btn_close.text = "Fechar [E / G / Esc]"
	btn_close.pressed.connect(_close_shop_modal)
	s_hb.add_child(btn_close)

	# Scrollable Universal Info / Bestiary (27 espécies) / NPC Dialogue Modal
	_info_panel = PanelContainer.new()
	_info_panel.anchor_left = 0.5
	_info_panel.anchor_right = 0.5
	_info_panel.anchor_top = 0.5
	_info_panel.anchor_bottom = 0.5
	_info_panel.offset_left = -400
	_info_panel.offset_right = 400
	_info_panel.offset_top = -300
	_info_panel.offset_bottom = 300
	_info_panel.add_theme_stylebox_override("panel", _make_hud_box(Color(0.08, 0.09, 0.14, 0.95), Color(0.32, 0.88, 0.84, 0.96)))
	_info_panel.visible = false
	ui_root.add_child(_info_panel)

	var i_vb: VBoxContainer = VBoxContainer.new()
	i_vb.add_theme_constant_override("separation", 10)
	_info_panel.add_child(i_vb)

	_info_title_label = Label.new()
	_info_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_title_label.add_theme_color_override("font_color", Color(0.40, 0.95, 0.88))
	_info_title_label.add_theme_font_size_override("font_size", 18)
	i_vb.add_child(_info_title_label)

	var i_scroll: ScrollContainer = ScrollContainer.new()
	i_scroll.custom_minimum_size = Vector2(750, 450)
	i_vb.add_child(i_scroll)

	var i_content_vb: VBoxContainer = VBoxContainer.new()
	i_content_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	i_content_vb.add_theme_constant_override("separation", 10)
	i_scroll.add_child(i_content_vb)

	_info_body_label = Label.new()
	_info_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_body_label.custom_minimum_size = Vector2(730, 0)
	_info_body_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86))
	_info_body_label.add_theme_font_size_override("font_size", 14)
	i_content_vb.add_child(_info_body_label)

	_info_actions_box = VBoxContainer.new()
	_info_actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_actions_box.add_theme_constant_override("separation", 6)
	i_content_vb.add_child(_info_actions_box)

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

	for node in ui_root.find_children("*", "PanelContainer", true, false):
		FilgaiaUI.decorate(node as PanelContainer)
	for label in [_sinc_title_label, _battle_label, _catch_banner_label, _catch_title_label, _info_title_label, s_title]:
		FilgaiaUI.heading(label, 18)
	for node in ui_root.find_children("*", "Label", true, false):
		var label := node as Label
		if label.has_theme_font_size_override("font_size"):
			label.add_theme_font_size_override("font_size", roundi(label.get_theme_font_size("font_size") * 1.2))
	_frontier_menu = FrontierMenu.new()
	ui_root.add_child(_frontier_menu)
	_frontier_menu.requested.connect(_on_frontier_requested)
	_frontier_menu.closed.connect(_on_frontier_closed)
	_refresh_hud()

func _open_controls_help() -> void:
	if _shop_modal_open or _info_modal_open or _catch_modal_open:
		return
	_open_info_modal("CONTROLES • FILGAIA",
		"W A S D   Mover / navegar\nShift   Correr\nE   Interagir\nQ / F   Equipar ou guardar a vara\n" +
		"Espaço / clique esquerdo   Arremessar e recolher\nR   Trocar isca\nI   Bolsa e equipamentos\nG   Loja\nX   Sonar\n" +
		"B   Alternar barco disponível\nC   Câmera livre / seguir\nT   Horário\nK   Clima\nP   Estilo visual\nF10   Desenvolvedor")

func _refresh_shop_text() -> void:
	if _shop_info_label == null or _fishing == null:
		return
	var rod: Dictionary = _fishing.get_equipped_rod()
	var lure: Dictionary = _fishing.get_equipped_lure()
	var art: Dictionary = _fishing.get_equipped_artifact()
	var art_str: String = str(art.get("name", "Nenhum")) if not art.is_empty() else "Nenhum"
	var bag_max: int = _fishing.get_bucket_max()
	var rk_info: Dictionary = _fishing.get_rank_info()
	var rk_cur: Dictionary = rk_info["cur"]
	var disc_txt: String = " (-15% Loja!)" if _fishing.rank_lv >= 6 else (" (-10% Loja!)" if _fishing.rank_lv >= 3 else "")
	var txt: String = "Saldo: %d Gella   |   Patente Nv.%d (%s%s)   |   Balde: %d/%d   |   Vara: %s   |   Isca: %s   |   Artefato: %s\n" % [
		_fishing.coins, _fishing.rank_lv, str(rk_cur.get("short", "Aprendiz")), disc_txt,
		_fishing.caught_bag.size(), bag_max, str(rod.get("short", "Bambu")), str(lure.get("short", "Popper")), art_str
	]
	if not _fishing.caught_bag.is_empty():
		var total_v: int = 0
		for item in _fishing.caught_bag:
			total_v += int((item as Dictionary).get("value", 0))
		var full_note: String = "  (BALDE CHEIO!)" if _fishing.caught_bag.size() >= bag_max else ""
		txt += "Balde pronto para venda: +%d Gella%s" % [total_v, full_note]
	else:
		txt += "Pesque com [Q] + Mouse para encher o balde e comprar varas, iscas, melhorias e suprimentos!"
	_shop_info_label.text = txt

	if _shop_gear_box == null:
		return
	for ch in _shop_gear_box.get_children():
		ch.queue_free()

	var sec_upgs: Label = Label.new()
	sec_upgs.text = "-- MELHORIAS DO PESCADOR (6) --"
	sec_upgs.add_theme_color_override("font_color", Color(0.72, 0.96, 0.56))
	_shop_gear_box.add_child(sec_upgs)
	for u in _fishing.upgrades_catalog:
		var ukey: String = str(u["key"])
		var cur_lv: int = int(_fishing.upgrades.get(ukey, 0))
		var max_lv: int = int(u["max"])
		var prices: Array = u.get("prices", [])
		var next_p: int = 0
		if cur_lv < max_lv and cur_lv < prices.size():
			var raw_p: int = int(prices[cur_lv])
			next_p = raw_p if ukey == "sonar" else _fishing.get_shop_price(raw_p)
		var tag_u: String = "[MÁXIMO %d/%d]" % [cur_lv, max_lv] if cur_lv >= max_lv else "[Nv.%d/%d • %d Gella]" % [cur_lv, max_lv, next_p]
		var btn_u: Button = Button.new()
		btn_u.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn_u.disabled = (cur_lv >= max_lv)
		btn_u.text = "%s  %s — %s" % [tag_u, str(u["name"]), str(u["desc"])]
		btn_u.pressed.connect(func() -> void: _on_shop_buy_upgrade(ukey))
		_shop_gear_box.add_child(btn_u)

	var sec_mats: Label = Label.new()
	sec_mats.text = "-- SUPRIMENTOS DA FOGUEIRA (3) --"
	sec_mats.add_theme_color_override("font_color", Color(1.0, 0.72, 0.42))
	_shop_gear_box.add_child(sec_mats)
	for m in _fishing.materials_catalog:
		var mid: String = str(m["id"])
		var qty: int = int(_fishing.materials.get(mid, 0))
		var m_price: int = _fishing.get_shop_price(int(m["price"]))
		var btn_m: Button = Button.new()
		btn_m.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn_m.text = "[Comprar %d Gella | Tem: %d]  %s — %s" % [m_price, qty, str(m["name"]), str(m["desc"])]
		btn_m.pressed.connect(func() -> void: _on_shop_buy_material(mid))
		_shop_gear_box.add_child(btn_m)

	var sec_rods: Label = Label.new()
	sec_rods.text = "-- VARAS DE PESCA (4) --"
	sec_rods.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
	_shop_gear_box.add_child(sec_rods)
	for r in _fishing.rods_catalog:
		var rid: String = str(r["id"])
		var owned: bool = rid in _fishing.owned_rods
		var eq: bool = rid == _fishing.equipped_rod_id
		var btn: Button = Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var r_price: int = _fishing.get_shop_price(int(r["price"]))
		var tag: String = "[EQUIPADA]" if eq else ("[Equipar]" if owned else "[Comprar %d Gella]" % r_price)
		btn.text = "%s  %s — %s" % [tag, str(r["name"]), str(r["desc"])]
		btn.pressed.connect(func() -> void: _on_shop_buy_rod(rid))
		_shop_gear_box.add_child(btn)

	var sec_reels := Label.new()
	sec_reels.text = "-- MOLINETES --"
	sec_reels.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
	_shop_gear_box.add_child(sec_reels)
	for reel in FilgaiaCatalog.get_reels():
		var reel_id := str(reel["id"])
		var btn_reel := Button.new()
		btn_reel.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var reel_tag := "[EQUIPADO]" if reel_id == _fishing.equipped_reel_id else ("[Equipar]" if reel_id in _fishing.owned_reels else "[Comprar %d Gella]" % _fishing.get_shop_price(int(reel["price"])))
		btn_reel.text = "%s  %s — %s" % [reel_tag, str(reel["name"]), str(reel["desc"])]
		btn_reel.pressed.connect(func() -> void:
			var result: Dictionary = _fishing.buy_or_equip_reel(reel_id)
			_toast_text = str(result["msg"])
			_toast_timer = 3.0
			_refresh_shop_text()
		)
		_shop_gear_box.add_child(btn_reel)

	var sec_lures: Label = Label.new()
	sec_lures.text = "-- ISCAS & PROFUNDIDADES (7) --"
	sec_lures.add_theme_color_override("font_color", Color(0.42, 0.94, 0.90))
	_shop_gear_box.add_child(sec_lures)
	for l in _fishing.lures_catalog:
		var lid: String = str(l["id"])
		var owned_l: bool = lid in _fishing.owned_lures
		var eq_l: bool = lid == _fishing.equipped_lure_id
		var btn_l: Button = Button.new()
		btn_l.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var l_price: int = _fishing.get_shop_price(int(l["price"]))
		var tag_l: String = "[EQUIPADA]" if eq_l else ("[Equipar]" if owned_l else "[Comprar %d Gella]" % l_price)
		btn_l.text = "%s  %s (%s) — %s" % [tag_l, str(l["name"]), str(l["trait_badge"]), str(l["desc"])]
		btn_l.pressed.connect(func() -> void: _on_shop_buy_lure(lid))
		_shop_gear_box.add_child(btn_l)

	var sec_art: Label = Label.new()
	sec_art.text = "-- ARTEFATO DE FILGAIA --"
	sec_art.add_theme_color_override("font_color", Color(0.48, 0.88, 1.0))
	_shop_gear_box.add_child(sec_art)
	var art_d: Dictionary = _fishing.artifacts_catalog[0]
	var art_owned: bool = "voltaic_coil" in _fishing.owned_artifacts
	var art_eq: bool = _fishing.equipped_artifact_id == "voltaic_coil"
	var btn_a: Button = Button.new()
	btn_a.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var a_price: int = _fishing.get_shop_price(int(art_d["price"]))
	var tag_a: String = "[ATIVA]" if art_eq else ("[Equipar]" if art_owned else "[Comprar %d Gella]" % a_price)
	btn_a.text = "%s  %s — %s" % [tag_a, str(art_d["name"]), str(art_d["desc"])]
	btn_a.pressed.connect(_on_shop_toggle_voltaic)
	_shop_gear_box.add_child(btn_a)

func _on_shop_buy_upgrade(upg_key: String) -> void:
	var res: Dictionary = _fishing.buy_upgrade(upg_key)
	_toast_text = str(res.get("msg", ""))
	_toast_timer = 3.2
	_refresh_shop_text()
	_refresh_hud()
	if bool(res.get("ok", false)):
		_save_progress()

func _on_shop_buy_material(mat_id: String) -> void:
	var res: Dictionary = _fishing.buy_material(mat_id)
	_toast_text = str(res.get("msg", ""))
	_toast_timer = 3.2
	_refresh_shop_text()
	_refresh_hud()
	if bool(res.get("ok", false)):
		_save_progress()

func _on_shop_buy_rod(rod_id: String) -> void:
	var res: Dictionary = _fishing.buy_or_equip_rod(rod_id)
	_toast_text = str(res.get("msg", ""))
	_toast_timer = 3.2
	_refresh_shop_text()
	if bool(res.get("ok", false)):
		_save_progress()

func _on_shop_buy_lure(lure_id: String) -> void:
	var res: Dictionary = _fishing.buy_or_equip_lure(lure_id)
	_toast_text = str(res.get("msg", ""))
	_toast_timer = 3.2
	_refresh_shop_text()
	if bool(res.get("ok", false)):
		_save_progress()

func _on_shop_toggle_voltaic() -> void:
	var res: Dictionary = _fishing.buy_or_toggle_voltaic()
	_toast_text = str(res.get("msg", ""))
	_toast_timer = 3.2
	_refresh_shop_text()
	if bool(res.get("ok", false)):
		_save_progress()

func _on_sell_bag_pressed() -> void:
	if _fishing == null:
		return
	var res: Dictionary = _fishing.sell_all_bag()
	var cnt: int = int(res.get("count", 0))
	var tot: int = int(res.get("total", 0))
	if cnt > 0:
		_toast_text = "Vendeu %d peixe(s) por +%d Gella (guardados na despensa da fogueira)!" % [cnt, tot]
		_toast_timer = 3.6
		_save_progress()
	else:
		_toast_text = "Nenhum peixe no balde para vender."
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
	if _info_actions_box != null:
		for ch in _info_actions_box.get_children():
			ch.queue_free()
	if _shipyard_action_btn != null:
		_shipyard_action_btn.visible = show_shipyard
		if show_shipyard and _boat_ctrl != null:
			if _boat_ctrl.turbo_unlocked:
				_shipyard_action_btn.text = ("Alternar p/ Barco Madeira" if _boat_ctrl.is_turbo_mode else "Equipar Barco Turbo (2 Turbinas)")
			else:
				_shipyard_action_btn.text = "Prévia Livre: Testar Barco Turbo [F8]"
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
	_save_progress()
	_close_info_modal()

func _get_context_action() -> Dictionary:
	if _player == null or _boat_ctrl == null:
		return {"action": "", "label": ""}
	if _player.is_on_boat:
		if _lake_props != null:
			if _lake_props.golem_state == WorldLakeProps.GolemState.SLEEPING:
				if Vector2(_player.pos.x - _lake_props.lever_pos.x, _player.pos.z - _lake_props.lever_pos.z).length() < 4.8:
					return {"action": "LEVER", "label": "[E] Acionar Alavanca Ancestral (Despertar Golem)"}
			var frag_p: String = _lake_props.get_nearest_fragment_prompt(_player.pos)
			if frag_p != "":
				return {"action": "FRAGMENT", "label": frag_p}
			if Vector2(_player.pos.x - _lake_props.waterfall_pos.x, _player.pos.z - (_lake_props.waterfall_pos.z + 3.2)).length() < 4.6:
				if _boat_ctrl.is_turbo_mode:
					return {"action": "WATERFALL", "label": "[E] Acionar Turbinas na Cachoeira (Subida p/ Área 2.0)"}
				return {"action": "WATERFALL_LOCKED", "label": "Cachoeira Norte — Requer Barco Turbo (2 Turbinas) no Estaleiro"}
			if Vector2(_player.pos.x - _lake_props.ruin_clue_pos.x, _player.pos.z - _lake_props.ruin_clue_pos.z).length() < 4.2:
				return {"action": "RUIN_CLUE", "label": "[E] Ler Estela Ancestral das Ruínas"}
			if Vector2(_player.pos.x - _lake_props.south_portal_pos.x, _player.pos.z - _lake_props.south_portal_pos.z).length() < 4.4:
				return {"action": "SOUTH_PORTAL", "label": "[E] Portal Sul — Passagem para Área 1.1 (Santuário do Sino)"}
		var pier_bp: Vector3 = _pier.closest_landing(_boat_ctrl.pos) if _pier != null else Vector3(1.2, 0.6, 3.5)
		if _boat_ctrl.pos.distance_to(pier_bp) < 3.85:
			return {"action": "DISEMBARK", "label": "[E] Desembarcar no Píer   |   [Q] Vara   |   WASD: Navegar"}
		return {"action": "", "label": "[Q] Vara   |   [B] Trocar Barco   |   WASD: Navegar no Lago"}
	if _player.pos.distance_to(_boat_ctrl.pos) < 3.9:
		return {"action": "BOARD", "label": "[E] Embarcar no Barco   |   [Q] Pescar do Píer"}
	var shop_p: Vector3 = _bait_shop.get_interact_world_pos() if _bait_shop != null else Vector3(9.4, 1.3, -2.6)
	if Vector2(_player.pos.x - shop_p.x, _player.pos.z - shop_p.z).length() < 3.2:
		return {"action": "SHOP", "label": "[E] Loja de Iscas (Vender Peixes & Equipamentos)"}
	var cf_p: Vector3 = _campfire_node.global_position if (_campfire_node != null and _campfire_node.is_inside_tree()) else Vector3(5.4659, 1.32, 5.8466)
	if Vector2(_player.pos.x - cf_p.x, _player.pos.z - cf_p.z).length() < 2.55:
		return {"action": "CAMPFIRE", "label": "[E] Fogueira do Acampamento (Descansar & Culinária)"}
	var house_p: Vector3 = _player_house.get_interact_world_pos() if _player_house != null else Vector3(9.8, 1.3, 6.2)
	if Vector2(_player.pos.x - house_p.x, _player.pos.z - house_p.z).length() < 3.1:
		return {"action": "REST", "label": "[E] Casa do Pescador (Dormir, Expandir & Salvar)"}
	var ark_p: Vector3 = _ark_node.get_interact_world_pos() if _ark_node != null else CampLandmarks.ARK_POS
	if Vector2(_player.pos.x - ark_p.x, _player.pos.z - ark_p.z).length() < 2.8:
		var ark_lbl: String = "[E] Falar com ARK (Resgatar Recompensa!)" if (_fishing != null and _fishing.order_done) else "[E] Falar com ARK (Patente & Contratos)"
		return {"action": "ARK", "label": ark_lbl}
	var vesp_p: Vector3 = _vesper_node.get_interact_world_pos() if _vesper_node != null else CampLandmarks.VESPER_POS
	if Vector2(_player.pos.x - vesp_p.x, _player.pos.z - vesp_p.z).length() < 2.7:
		return {"action": "VESPER", "label": "[E] Falar com Vesper (Cartógrafo & Pistas)"}
	var best_p: Vector3 = _bestiary_node.get_interact_world_pos() if _bestiary_node != null else CampLandmarks.BESTIARY_POS
	if Vector2(_player.pos.x - best_p.x, _player.pos.z - best_p.z).length() < 2.6:
		return {"action": "BESTIARY", "label": "[E] Consultar Estante do Bestiário"}
	var yard_p: Vector3 = _shipyard_node.get_interact_world_pos() if _shipyard_node != null else CampLandmarks.SHIPYARD_POS
	if Vector2(_player.pos.x - yard_p.x, _player.pos.z - yard_p.z).length() < 2.9:
		return {"action": "SHIPYARD", "label": "[E] Estaleiro (Reparar Barco / Montar Turbinas)"}
	return {"action": "", "label": ""}

func _refresh_hud() -> void:
	if _hud_label == null or _player == null or _fishing == null:
		return
	var focus_fishing := _fishing.strike_active or _fishing.current_state in [FishingSystem.State.BATTLE, FishingSystem.State.LANDING] or _catch_modal_open
	if _status_panel != null:
		_status_panel.visible = not focus_fishing
	if _float_layer != null:
		_float_layer.visible = not _catch_modal_open
	if _area_banner_panel != null:
		_area_banner_panel.visible = _area_banner_timer > 0.0 and not focus_fishing
	var weathers := ["Sol", "Chuva", "Chuva de Éter"]
	var boat_tag: String = "Barco Turbo" if (_boat_ctrl != null and _boat_ctrl.is_turbo_mode) else ("Barco" if _boat_ctrl.wood_boat_repaired else "Barco (Avariado)")
	var mode_str: String = boat_tag if _player.is_on_boat else ("Vara Equipada" if _player.is_fishing_equipped else "A Pé")
	var wd_cnt: int = _lake_props.old_wood if _lake_props != null else 0
	var pl_cnt: int = _lake_props.planks_collected if _lake_props != null else 0
	var fr_cnt: int = _lake_props.fragments_collected if _lake_props != null else 0
	var rod_s: String = str(_fishing.get_equipped_rod().get("short", "Bambu"))
	var lure_s: String = str(_fishing.get_equipped_lure().get("short", "Popper"))
	var total_sp: int = _fishing.get_species_catalog().size()
	var bag_max: int = _fishing.get_bucket_max()
	var rk_cur: Dictionary = _fishing.get_rank_info()["cur"]
	_hud_label.text = (
		"Nv. %d  %s  ·  %d XP\n%d Gella  ·  Balde %d/%d\nBestiário %d/%d\nTábuas %d/6  ·  Frag. %d/10  ·  Mad. %d\n"
		+ "%s  /  %s\n%s  ·  %s"
	) % [
		_fishing.rank_lv, str(rk_cur.get("short", "Aprendiz")), _fishing.xp,
		_fishing.coins, _fishing.caught_bag.size(), bag_max, _fishing.records.size(), total_sp, pl_cnt, fr_cnt, wd_cnt,
		rod_s, lure_s, mode_str, weathers[_weather_idx]
	]
	if _quest_label != null:
		var order := _fishing.get_current_order_def()
		_quest_label.visible = not order.is_empty()
		if not order.is_empty():
			_quest_label.text = "Contrato concluído" if _fishing.order_done else "Contrato  ·  %s (%d/%d)" % [str(order.get("title", "Contrato")), _fishing.order_prog, int(order.get("target", 1))]

	# Depth Sonar Panel (Gráfico de Coluna D'Água + Resumo)
	if _sonar_panel != null and _sonar_label != null:
		_sonar_panel.visible = _fishing.sonar_enabled and not focus_fishing
		if _sonar_panel.visible:
			var snap: Dictionary = _fishing.get_sonar_snapshot(_player.pos)
			var in_water_sonar: bool = _fishing.current_state in [FishingSystem.State.WAITING, FishingSystem.State.BATTLE]
			if _sonar_radar != null:
				_sonar_radar.set_sonar_data(snap, in_water_sonar, _fishing.get_bobber_water_depth(), _time_elapsed)
			var upg_tag: String = " • AMPLIADO" if bool(snap.get("upgraded", false)) else ""
			var stxt: String = "SONAR [X] (%.0fm%s)  •  %s\n" % [float(snap.get("range_m", 22.0)), upg_tag, str(snap.get("lure_name", ""))]
			if _player.is_fishing_equipped and _fishing.is_aim_valid():
				stxt += "Mira: Prof. %.1fm (%s)\n" % [_fishing.get_aim_depth_m(), str(snap.get("lure_zone", ""))]
			var blips: Array = snap.get("blips", [])
			if blips.is_empty():
				stxt += "Nenhum cardume próximo."
			else:
				var max_rows: int = mini(4, blips.size())
				for bi in range(max_rows):
					var b: Dictionary = blips[bi]
					var mark: String = "★" if bool(b.get("is_target", false)) else ("[OK]" if bool(b.get("in_zone", false)) else "[Prof]")
					stxt += "%s %s • %.0fm (%.1fm)\n" % [mark, str(b["name"]), float(b["dist"]), float(b["depth"])]
			if not str(snap.get("rare_hint", "")).is_empty():
				stxt += "\n" + str(snap["rare_hint"])
			_sonar_label.text = stxt.strip_edges()

	var modal_any: bool = _shop_modal_open or _info_modal_open or _catch_modal_open
	if _modal_shade != null:
		_modal_shade.visible = modal_any and _catch_reveal_left <= 0.0

	# 1b) Painel das 4 Técnicas Livres (WAITING pré-ataque: W/A/S/D + Ritmo SINC)
	var ft_snap: Dictionary = _fishing.get_free_tech_hud_snapshot()
	var show_ft: bool = bool(ft_snap.get("visible", false)) and not modal_any
	if _free_tech_panel != null:
		_free_tech_panel.visible = show_ft
		if show_ft:
			var t_lv: int = int(ft_snap.get("tech_level", 0))
			var in_sw: bool = bool(ft_snap.get("in_sinc_sweet", false))
			var stg: String = str(ft_snap.get("stalk_stage", "NONE"))
			var stg_lbl := "Atraindo"
			match stg:
				"APPROACH": stg_lbl = "Aproximação"
				"OBSERVE": stg_lbl = "Observando"
				"NIBBLE": stg_lbl = "Beliscada"
				"FAKE_BITE": stg_lbl = "Finta"
				"READY_BITE": stg_lbl = "Ataque iminente"
			_free_tech_level_label.text = "%s   •   Isca %d/4" % [stg_lbl, t_lv]
			_free_tech_level_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.65) if in_sw else Color(0.98, 0.90, 0.50))
			_free_tech_sinc_bar.value = float(ft_snap.get("sinc_phase_ratio", 0.0)) * 100.0
			_free_tech_sinc_sb.bg_color = Color(0.22, 0.94, 0.58) if in_sw else Color(0.32, 0.62, 0.88)

			var l_styles: Array = ft_snap.get("lure_styles", [])
			var cur_buf: Array = ft_snap.get("buf", [])
			var buf_tail: String = str(cur_buf[cur_buf.size() - 1]) if not cur_buf.is_empty() else ""
			var prev2: String = str(cur_buf[cur_buf.size() - 2]) if cur_buf.size() >= 2 else ""
			for tkey in _free_tech_pills.keys():
				var p_info: Dictionary = _free_tech_pills[tkey]
				var sb_p: StyleBoxFlat = p_info["sb"] as StyleBoxFlat
				var base_c: Color = p_info["color"]
				var has_syn: bool = tkey in l_styles
				var is_primed: bool = (
					(tkey == "TWITCHING" and (buf_tail == "A" or buf_tail == "D"))
					or (tkey == "PULO_DUPLO" and buf_tail == "W")
					or (tkey == "QUEDA_FUNDO" and buf_tail == "S")
					or (tkey == "ONDA_TRIPLA" and (buf_tail == "A" or (prev2 == "A" and buf_tail == "S")))
				)
				if is_primed:
					sb_p.bg_color = Color(base_c.r * 0.36, base_c.g * 0.36, base_c.b * 0.36, 0.96)
					sb_p.border_color = Color(1.0, 0.96, 0.60)
				elif has_syn:
					sb_p.bg_color = Color(0.14, 0.16, 0.10, 0.92)
					sb_p.border_color = Color(0.98, 0.82, 0.28)
				else:
					sb_p.bg_color = Color(0.08, 0.12, 0.20, 0.88)
					sb_p.border_color = Color(base_c.r, base_c.g, base_c.b, 0.55)
				var lbl_p: Label = p_info["lbl"] as Label
				lbl_p.text = ("%s ⚡" if has_syn else "%s") % str(p_info["text"])

	# 1) Barra de Arremesso com Zona Verde Ideal (CHARGING)
	var in_charging: bool = _fishing.current_state == FishingSystem.State.CHARGING and not modal_any
	if _cast_panel != null:
		_cast_panel.visible = in_charging
		if in_charging:
			var pct_c: int = roundi(_fishing.charge_power * 100.0)
			var zone_c: String = _fishing.get_cast_zone()
			if zone_c == "GREEN":
				_cast_label.text = "🟢 PERFEITO! SOLTE AGORA  •  %d%%" % pct_c
				_cast_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.65))
				_cast_fill_sb.bg_color = Color(0.18, 0.85, 0.52)
			elif zone_c == "RED":
				_cast_label.text = "🔴 FORÇA DEMAIS!  •  %d%%" % pct_c
				_cast_label.add_theme_color_override("font_color", Color(0.98, 0.45, 0.45))
				_cast_fill_sb.bg_color = Color(0.94, 0.30, 0.32)
			else:
				_cast_label.text = "🟡 MAIS FORÇA  •  %d%%" % pct_c
				_cast_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.38))
				_cast_fill_sb.bg_color = Color(0.96, 0.72, 0.22)
			_cast_bar.value = _fishing.charge_power * 100.0
			if _cast_sweet_rect != null:
				var sw: Vector2 = _fishing.get_cast_sweet_spot()
				_cast_sweet_rect.anchor_left = sw.x
				_cast_sweet_rect.anchor_right = sw.y

	# 2) Menu Horizontal de Comandos SINC (WAITING com peixe atacando a isca)
	var sinc: Dictionary = _fishing.get_sinc_hud_snapshot()
	var show_sinc: bool = bool(sinc.get("visible", false)) and not modal_any
	if _sinc_panel != null:
		_sinc_panel.visible = show_sinc
		if not show_sinc and not _sinc_last_sig.is_empty():
			_sinc_last_sig = ""
			for ch in _sinc_keys_box.get_children():
				ch.queue_free()
		if show_sinc:
			var s_state: String = str(sinc.get("state", "active"))
			var is_syn: bool = bool(sinc.get("is_synergy", false))
			var border_c := Color(0.74, 0.80, 0.72)
			if s_state == "warn":
				border_c = Color(0.94, 0.48, 0.34)
			elif is_syn:
				border_c = Color(0.95, 0.80, 0.42)
			_sinc_panel_sb.border_color = border_c
			_sinc_title_label.text = str(sinc.get("tech_name", "TWITCH"))
			var pdone: int = int(sinc.get("pips_done", 0))
			var ptot: int = int(sinc.get("pips_total", 1))
			var pips_s: String = ""
			for pi in range(ptot):
				if pi < pdone:
					pips_s += "◆ "
				elif pi == pdone:
					pips_s += "◈ "
				else:
					pips_s += "◇ "
			_sinc_pips_label.text = pips_s.strip_edges()
			var d_steps: int = int(sinc.get("done_steps", 0))
			var t_steps: int = maxi(1, int(sinc.get("total_steps", 2)))
			_sinc_state_label.text = "!" if s_state == "warn" else "%d/%d" % [d_steps, t_steps]
			_sinc_bar.value = (float(d_steps) / float(t_steps)) * 100.0
			_sinc_fill_sb.bg_color = Color(0.89, 0.44, 0.28) if s_state == "warn" else Color(0.44, 0.77, 0.58)
			_sinc_timer_bar.value = float(sinc.get("timer_ratio", 0.0)) * 100.0
			var mleft: int = int(sinc.get("mistakes_left", 0))
			var m_hint := "1 erro disponível" if mleft > 0 else "Sem margem para erro"
			if s_state == "warn":
				m_hint = "Esperava %s • continue pela tecla marcada" % str(sinc.get("expected", ""))
			_sinc_sub_label.text = "%s  •  %s" % [str(sinc.get("species_name", "Peixe")), m_hint]

			var keys_arr: Array = sinc.get("keys", [])
			var buf_arr: Array = sinc.get("buf", [])
			var sig := "%s|%s|%d|%d|%s" % [_sinc_title_label.text, s_state, pdone, d_steps, str(buf_arr)]
			if sig != _sinc_last_sig and _sinc_keys_box != null:
				_sinc_title_label.modulate.a = 0.72
				_sinc_title_label.create_tween().tween_property(_sinc_title_label, "modulate:a", 1.0, 0.13)
				_sinc_last_sig = sig
				for ch in _sinc_keys_box.get_children():
					_sinc_keys_box.remove_child(ch)
					ch.queue_free()
				var mode_s: String = str(sinc.get("mode", "EXACT"))
				var last_dir: String = str(buf_arr[buf_arr.size() - 1]) if not buf_arr.is_empty() else ""
				for ki in range(keys_arr.size()):
					if ki > 0:
						var arr_lbl := Label.new()
						arr_lbl.text = "ou" if mode_s == "ALT" and last_dir == "" else "→"
						arr_lbl.add_theme_color_override("font_color", Color(0.60, 0.68, 0.78))
						arr_lbl.add_theme_font_size_override("font_size", 13)
						_sinc_keys_box.add_child(arr_lbl)
					var k_str: String = str(keys_arr[ki])
					if mode_s == "ALT" and last_dir != "":
						k_str = last_dir if ki == 0 else ("D" if last_dir == "A" else "A")
					var k_state: String = "wait"
					if mode_s == "ALT":
						if last_dir == k_str:
							k_state = "hit"
						else:
							k_state = "next"
					elif ki < d_steps:
						k_state = "hit"
					elif ki == d_steps:
						k_state = "next"
					var kp := PanelContainer.new()
					var ksb := StyleBoxFlat.new()
					ksb.set_corner_radius_all(4)
					ksb.set_border_width_all(2)
					ksb.set_content_margin_all(4)
					if k_state == "hit":
						ksb.bg_color = Color(0.08, 0.56, 0.36, 0.96)
						ksb.border_color = Color(0.45, 0.98, 0.74)
					elif k_state == "next":
						ksb.bg_color = Color(0.55, 0.42, 0.08, 0.92)
						ksb.border_color = Color(0.99, 0.88, 0.32)
					else:
						ksb.bg_color = Color(0.10, 0.14, 0.24, 0.90)
						ksb.border_color = Color(0.48, 0.56, 0.68, 0.65)
					kp.add_theme_stylebox_override("panel", ksb)
					var kl := Label.new()
					kl.text = " %s " % k_str
					kl.add_theme_font_size_override("font_size", 17)
					kl.add_theme_color_override("font_color", Color(0.98, 0.98, 0.92) if k_state != "wait" else Color(0.75, 0.82, 0.92))
					kp.add_child(kl)
					_sinc_keys_box.add_child(kp)
					if k_state == "next":
						kp.modulate.a = 0.68
						kp.create_tween().tween_property(kp, "modulate:a", 1.0, 0.12)

	# 3) HUD da Batalha Real (Distância, Rodadas, Direção A/D, Pulo Crítico W, Tensão & Voltaica)
	var b_snap: Dictionary = _fishing.get_battle_hud_snapshot()
	var in_battle: bool = bool(b_snap.get("visible", false)) and not modal_any
	_battle_panel.visible = in_battle
	_tension_panel.visible = in_battle
	if in_battle:
		var sp_name: String = str(b_snap["species_name"])
		var sp_type: String = str(b_snap["species_type"])
		var dist_m: float = float(b_snap["dist"])
		var start_d: float = maxf(0.5, float(b_snap["start_dist"]))
		var r_cur: int = int(b_snap["round"])
		var r_tot: int = int(b_snap["total_rounds"])
		_battle_label.text = "%s (%s)  •  %s  •  %.1fm  •  Prof. %.1fm  •  %d/%d %s" % [sp_name, sp_type, str(b_snap.get("personality", "")), dist_m, float(b_snap.get("depth", 0.0)), r_cur, r_tot, str(b_snap.get("fight_phase", ""))]

		var fdir: int = int(b_snap["fish_dir"])
		var is_rel: bool = bool(b_snap["is_relieving"])
		var is_wrong: bool = bool(b_snap["wrong_tilt"])
		var stun_t: float = float(b_snap["stun_timer"])
		var act_txt: String = ""
		var act_col: Color = Color(0.45, 0.98, 0.65)
		if bool(b_snap["voltaic_charging"]):
			act_txt = "⚡ BOBINA VOLTAICA: ALTERNE [A ↔ D] (%d%%)!" % int(b_snap["voltaic_charge"])
			act_col = Color(0.42, 0.96, 1.0)
		elif bool(b_snap["jump_window"]):
			act_txt = "⚡ NO AR! APERTE [W] OU CLIQUE AGORA (CRÍTICO!)"
			act_col = Color(1.0, 0.92, 0.30)
		elif bool(b_snap["heavy_dive"]):
			act_txt = "⚓ MERGULHO PESADO — SOLTE [ESPAÇO / CLIQUE]!"
			act_col = Color(0.45, 0.92, 1.0)
		elif bool(b_snap["runic_shock"]):
			act_txt = "⚡ CHOQUE RÚNICO — SOLTE TUDO PARA CONTRA-ATACAR!"
			act_col = Color(0.45, 0.96, 1.0)
		elif bool(b_snap["armor_brace"]):
			var b_key: String = "[A] ◀" if int(b_snap["brace_dir"]) < 0 else "[D] ▶"
			act_txt = "🛡️ CARAPAÇA! SOLTE E INCLINE PARA %s!" % b_key
			act_col = Color(1.0, 0.85, 0.35)
		elif stun_t > 0.0:
			act_txt = "⚡ ATORDOADO (%.1fs) — SEGURE [ESPAÇO / CLIQUE] P/ PUXAR!" % stun_t
			act_col = Color(0.42, 0.96, 1.0)
		elif int(b_snap.get("cue_dir", 0)) != 0:
			act_txt = "Prepare [A]  ◀" if int(b_snap["cue_dir"]) < 0 else "Prepare [D]  ▶"
			act_col = Color(1.0, 0.82, 0.36)
		elif fdir == 0:
			act_txt = "🟢 PEIXE CALMO — SEGURE [ESPAÇO / CLIQUE] PARA PUXAR!"
			act_col = Color(0.45, 0.98, 0.65)
		elif is_rel:
			var r_lbl: String = "◀ ESQUERDA [A]" if fdir < 0 else "DIREITA [D] ▶"
			act_txt = "✓ ALIVIANDO TENSÃO! (%s)" % r_lbl
			act_col = Color(0.42, 0.98, 0.84)
		else:
			var d_lbl: String = "◀ ESQUERDA — SOLTE E SEGURE [A]" if fdir < 0 else "DIREITA ▶ — SOLTE E SEGURE [D]"
			act_txt = ("⛔ LADO ERRADO! " if is_wrong else "✋ PUXANDO ") + d_lbl
			act_col = Color(1.0, 0.42, 0.42) if is_wrong else Color(1.0, 0.82, 0.38)
		if _battle_action_label != null:
			_battle_action_label.text = act_txt
			_battle_action_label.add_theme_color_override("font_color", act_col)

		_battle_bar.value = clampf((1.0 - dist_m / start_d) * 100.0, 0.0, 100.0)
		var ten_v: float = float(b_snap["tension"])
		_tension_bar.value = ten_v
		_tension_label.text = "Tensão da linha  %d%%" % roundi(ten_v)
		if _tension_fill_sb != null:
			if is_rel:
				_tension_fill_sb.bg_color = Color(0.18, 0.88, 0.62)
			elif ten_v > 75.0 or is_wrong:
				_tension_fill_sb.bg_color = Color(0.95, 0.25, 0.34)
			elif ten_v > 45.0:
				_tension_fill_sb.bg_color = Color(0.96, 0.72, 0.22)
			else:
				_tension_fill_sb.bg_color = Color(0.20, 0.84, 0.52)

		var v_txt := ""
		if bool(b_snap["has_voltaic"]):
			if stun_t > 0.0:
				v_txt = "⚡ Atordoado: %.1fs" % stun_t
			elif float(b_snap["voltaic_cd"]) > 0.0:
				v_txt = "⚡ Bobina Voltaica: recarga %.1fs" % float(b_snap["voltaic_cd"])
			elif bool(b_snap["voltaic_charging"]):
				v_txt = "⚡ Carregando Voltaica: %d%% (Alterne A ↔ D!)" % int(b_snap["voltaic_charge"])
			else:
				v_txt = "⚡ [V] Ativar Bobina Voltaica"
		_battle_sub_label.visible = not v_txt.is_empty()
		_battle_sub_label.text = v_txt

	# 4) Prompt / Toast banner (nunca exibe prompt de embarque durante pesca ativa!)
	var ptxt: String = ""
	if modal_any or show_sinc or in_battle:
		ptxt = ""
	elif _toast_timer > 0.0:
		ptxt = _toast_text
	elif _fishing.current_state == FishingSystem.State.WAITING and not _fishing.strike_active:
		ptxt = "Isca %.1f m   •   [Clique / Espaço] Recolher" % _fishing.get_bobber_water_depth()
	elif _fishing.current_state == FishingSystem.State.IDLE and not modal_any:
		if _player.is_fishing_equipped:
			var ctx_f: Dictionary = _get_context_action()
			var base_hint := "Mire até %.0f m  •  Segure Clique/Espaço  •  [Q] Guardar" % _fishing.get_cast_range()
			ptxt = ("%s   •   %s" % [str(ctx_f["label"]), base_hint]) if str(ctx_f["action"]) != "" else base_hint
		else:
			var ctx: Dictionary = _get_context_action()
			ptxt = str(ctx["label"])

	_prompt_panel.visible = ptxt != ""
	if ptxt != "":
		_prompt_label.text = ptxt

func _update_atmosphere(delta: float) -> void:
	if ciclo_automatico and _fade >= 1. and delta > 0.:
		_clock = fposmod(_clock + delta*5./duracao_ciclo,5.)
		var phase: int = [0,1,1,2,3][roundi(_clock)%5]
		if phase != _phase_idx:
			_phase_idx = phase
			_sync_lighting_and_weather()
			_fade = 1.
			return
	_fade = minf(1.,_fade+delta/transicao_luz)
	_light_state = WorldLighting.sample(_clock,_weather_idx)
	if _fade < 1.:
		for i in _light_state.size():
			_light_state[i] = lerp(_light_start[i],_light_state[i],smoothstep(0.,1.,_fade))
	WorldLighting.apply(_world_env.environment,_sun,_water_mat,_light_state,luz_ambiente,nevoa,vento_nuvens)
	var energy: float = _light_state[8]
	if _pier_lantern_light: _pier_lantern_light.light_energy = energy
	if _shop_lantern_light: _shop_lantern_light.light_energy = energy
	for pl in _path_lantern_lights:
		pl.light_energy = energy

func _apply_time_phase(idx: int) -> void:
	_phase_idx = posmod(idx, 4)
	_clock = [0.,1.,3.,4.][_phase_idx]
	_sync_lighting_and_weather()

func _apply_weather(idx: int) -> void:
	_weather_idx = posmod(idx, 3)
	_sync_lighting_and_weather()

func _sync_lighting_and_weather() -> void:
	if _world_env == null or _sun == null:
		return
	_light_start = _light_state.duplicate()
	_fade = 0. if _save_ready else 1.
	_update_atmosphere(0.)
	if _lake_props != null:
		_lake_props.set_ambient_time(_phase_idx)
	if _rain_particles != null:
		_rain_particles.emitting = (_weather_idx == 1)
	if _ether_particles != null:
		_ether_particles.emitting = (_weather_idx == 2)
	if _dust_particles != null:
		_dust_particles.emitting = (_weather_idx == 0 and (_phase_idx == 1 or _phase_idx == 2))
	if _firefly_particles != null:
		_firefly_particles.emitting = (_weather_idx != 1 and (_phase_idx == 2 or _phase_idx == 3))

	if _player_house != null:
		_player_house.set_ambient_phase(_phase_idx, _weather_idx)

	if _camp != null:
		var legacy_phase: int = 2 if _phase_idx == 3 else (1 if (_phase_idx == 0 or _phase_idx == 2) else 0)
		_camp.set_phase_lighting(legacy_phase)
	if _fishing != null:
		var g_awake: bool = _lake_props != null and _lake_props.golem_state != WorldLakeProps.GolemState.SLEEPING
		_fishing.set_world_conditions(_phase_idx, g_awake, _weather_idx)

	if _amb_birds_dawn != null:
		var birds_active: bool = (_weather_idx == 0 and (_phase_idx == 0 or _phase_idx == 1))
		_amb_birds_dawn.stream_paused = not birds_active
		if birds_active:
			_amb_birds_dawn.volume_db = -13.0 if _phase_idx == 0 else -18.5
	if _amb_crickets != null:
		var crickets_active: bool = (_weather_idx != 1 and (_phase_idx == 2 or _phase_idx == 3))
		_amb_crickets.stream_paused = not crickets_active
		if crickets_active:
			_amb_crickets.volume_db = -13.0 if _phase_idx == 3 else -18.0
	if _amb_rain != null:
		var rain_active: bool = (_weather_idx > 0)
		_amb_rain.stream_paused = not rain_active
		if rain_active:
			_amb_rain.volume_db = -11.0 if _weather_idx == 1 else -15.5

func _apply_camera_preset(idx: int) -> void:
	if idx < 0 or idx >= CAMERA_PRESETS.size():
		return
	var p: Dictionary = CAMERA_PRESETS[idx]
	_cam_target = p.target
	_cam_yaw = deg_to_rad(p.yaw)
	_cam_pitch = deg_to_rad(p.pitch)
	_cam_dist = p.dist

func _sample_wave_height(wx: float, wz: float, t: float) -> float:
	var wt := t * _wave_speed
	var d1 := Vector2(0.85, 0.52).normalized()
	var d2 := Vector2(-0.62, 0.78).normalized()
	var d3 := Vector2(0.20, -0.98).normalized()
	var amp := _wave_amp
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
	if _player != null and _player.boat_fishing_locked():
		return
	if _fishing.current_state != FishingSystem.State.IDLE:
		return
	var ctx: Dictionary = _get_context_action()
	var act: String = str(ctx.get("action", ""))
	if not act.is_empty():
		_player.play_interaction(act)
	if act == "BOARD":
		_player.set_rod_equipped(false)
		_player.is_on_boat = true
		_player.update_on_boat(0.016, _boat_ctrl.get_seat_world_position(), _boat_ctrl.yaw + PI)
		_toast_text = "Embarcou! Use WASD para navegar pelo cânion ou [Q] para pescar."
		_toast_timer = 3.2
	elif act == "DISEMBARK":
		_player.is_on_boat = false
		var deck_world: Vector3 = _pier.closest_landing(_boat_ctrl.pos) if _pier != null else Vector3(1.8, 0.60, 3.5)
		_player.pos = deck_world
		_player.position = _player.pos
		_toast_text = "Desembarcou no píer!"
		_toast_timer = 2.2
	elif act == "LEVER" and _lake_props != null:
		if _lake_props.trigger_golem_awakening():
			_trigger_water_ripple(Vector2(_lake_props.golem_pos.x, _lake_props.golem_pos.z))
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
	elif act == "RUIN_CLUE" and _lake_props != null:
		var xp_note: String = ""
		if not _lake_props.ruin_stele_read:
			_lake_props.ruin_stele_read = true
			if _fishing != null:
				_fishing.add_xp(25)
				xp_note = "\n\n(+25 XP de Exploração Ancestral!)"
			_save_progress()
		_open_info_modal(
			"ESTELA ANCESTRAL • CRÔNICA DE FILGAIA",
			"\"Quando a alavanca de éter despertar o Guardião Submerso no canal noroeste, as águas abissais revelarão o Guardião Abissal e as engrenagens adormecidas.\n\nSomente uma embarcação de duas turbinas vencerá a Cachoeira Norte rumo à Gruta Celestial.\"" + xp_note
		)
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
		_open_house_modal()
	elif act == "CAMPFIRE":
		_open_campfire_modal()
	elif act == "ARK":
		_open_ark_modal()
	elif act == "VESPER":
		_open_vesper_modal()
	elif act == "BESTIARY":
		var cat: Array = _fishing.get_species_catalog()
		var sp_n: int = _fishing.records.size()
		var tr_n: int = _fishing.trophy_species.size()
		var btxt: String = "Espécies catalogadas: %d/%d  •  Troféus 👑: %d\n\n" % [sp_n, cat.size(), tr_n]
		btxt += "=== MARCOS DO BESTIÁRIO ===\n"
		for m_raw in _fishing.milestones_catalog:
			var m: Dictionary = m_raw
			var mid: String = str(m.get("id", ""))
			var mtitle: String = str(m.get("title", mid))
			var req: int = int(m.get("req", 0))
			var cur_val: int = tr_n if str(m.get("kind", "species")) == "trophies" else sp_n
			var done_ms: bool = _fishing.claimed_milestones.has(mid)
			var st_tag: String = "[✓ RESGATADO]" if done_ms else "[%d/%d]" % [mini(cur_val, req), req]
			btxt += "  %s %s  (+%d Gella, +%d XP)\n" % [st_tag, mtitle, int(m.get("coins", 0)), int(m.get("xp", 0))]
		btxt += "\n=== ESPÉCIES DE FILGAIA ===\n"
		for entry in cat:
			var sp: Dictionary = entry
			var sname: String = str(sp.get("name", "Desconhecida"))
			var stype: String = str(sp.get("type", "COMUM"))
			var zhint: String = str(sp.get("zone_hint", ""))
			if _fishing.records.has(sname):
				var tr_badge: String = " [TROFÉU 👑]" if _fishing.trophy_species.has(sname) else ""
				btxt += "  * [%s] %s%s — Recorde: %d cm (Base: %d Gella)\n     %s\n" % [
					stype, sname, tr_badge, int(_fishing.records[sname]), int(sp.get("val", 0)), str(sp.get("lore", ""))
				]
			else:
				btxt += "  ? [%s] ??? — %s\n" % [stype, zhint]
		_open_info_modal("ESTANTE DO BESTIÁRIO • 27 ESPÉCIES DE FILGAIA", btxt)
	elif act == "SHIPYARD":
		_open_shipyard_modal()

func _open_house_modal() -> void:
	if _fishing == null or _player_house == null or _lake_props == null:
		return
	var lv: int = _player_house.house_lv
	var lv_names := ["", "Nv.1 • Cabana Inicial do Pescador", "Nv.2 • Varanda & Oficina de Pesca", "Nv.3 • Residência & Farol de Filgaia"]
	var phases := ["Amanhecer", "Dia Dourado", "Entardecer WA3", "Noite na Fronteira"]
	var wood_have: int = _lake_props.old_wood
	var upg_txt: String = ""
	var req_wood: int = 4
	var req_gold: int = 180 if lv == 1 else 420
	if lv == 1:
		upg_txt = "Próxima Expansão (Nv.2): Varanda com Toldo Western, Varas, Barril & Emblema\n  Requer: %d Madeiras Antigas (Tem: %d)  •  %d Gella (Tem: %d)" % [req_wood, wood_have, req_gold, _fishing.coins]
	elif lv == 2:
		upg_txt = "Próxima Expansão (Nv.3): Torre de Observação, Cristal de Éter & Lanterna Dupla\n  Requer: %d Madeiras Antigas (Tem: %d)  •  %d Gella (Tem: %d)" % [req_wood, wood_have, req_gold, _fishing.coins]
	else:
		upg_txt = "Casa evoluída ao nível máximo (Nv.3)! Todos os cômodos e o Farol de Éter estão completos."
	var body_h: String = (
		"Estado Atual: %s\n"
		+ "Horário do Cânion: %s\n"
		+ "Recursos: %d Madeira(s) Antiga(s) (%d/%d coletadas no acampamento)  •  %d Gella\n\n"
		+ "%s"
	) % [lv_names[clampi(lv, 1, 3)], phases[_phase_idx], wood_have, _lake_props.old_wood_collected, _lake_props.total_wood_spots, _fishing.coins, upg_txt]
	_open_info_modal("🏠 Casa do Pescador • Descanso & Expansão", body_h)
	if _info_actions_box == null:
		return

	var btn_sleep := Button.new()
	btn_sleep.text = "🛏️ Dormir & Avançar Horário (Salva Progresso)"
	btn_sleep.pressed.connect(func() -> void:
		_fishing.clear_camp_buff()
		_apply_time_phase(_phase_idx + 1)
		_save_progress()
		_toast_text = "Descansou na casa (Progresso salvo!) — Horário: %s" % phases[_phase_idx]
		_toast_timer = 3.0
		_close_info_modal()
	)
	_info_actions_box.add_child(btn_sleep)

	if lv < 3:
		var can_upg: bool = (wood_have >= req_wood and _fishing.coins >= req_gold)
		var btn_upg := Button.new()
		btn_upg.disabled = not can_upg
		btn_upg.text = ("🔨 Expandir Casa -> Nv.%d (%d Madeiras • %d Gella)" if can_upg else "🔒 Expandir -> Nv.%d (Falta Madeira ou Gella: %d/%d Mad • %d/%dG)") % (
			[lv + 1, req_wood, req_gold] if can_upg else [lv + 1, wood_have, req_wood, _fishing.coins, req_gold]
		)
		btn_upg.pressed.connect(func() -> void:
			_lake_props.old_wood -= req_wood
			_fishing.coins -= req_gold
			_player_house.set_house_level(lv + 1)
			_fishing.grant_xp(120)
			_save_progress()
			_refresh_hud()
			_toast_text = "CASA EXPANDIDA PARA Nv.%d! (+120 XP)" % (lv + 1)
			_toast_timer = 3.8
			_open_house_modal()
		)
		_info_actions_box.add_child(btn_upg)

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 10)
	_info_actions_box.add_child(save_row)

	var btn_save := Button.new()
	btn_save.text = "💾 Salvar Agora"
	btn_save.pressed.connect(func() -> void:
		_save_progress()
		_toast_text = "Progresso salvo com sucesso!"
		_toast_timer = 2.6
	)
	save_row.add_child(btn_save)

	var btn_reset := Button.new()
	btn_reset.text = "🗑️ Reiniciar Save (Novo Jogo)"
	btn_reset.pressed.connect(func() -> void:
		_reset_progress()
		_close_info_modal()
	)
	save_row.add_child(btn_reset)

func _open_shipyard_modal() -> void:
	if _lake_props == null or _boat_ctrl == null:
		return
	var pl_cnt: int = _lake_props.planks_collected
	var fr_col: int = _lake_props.fragments_collected
	var fr_inst: int = _lake_props.fragments_installed
	var fr_carry: int = maxi(0, fr_col - fr_inst)
	var wood_status: String = "✓ Calafetado (Velocidade Total: 6.8 m/s • Portal 1.1 pronto)" if _boat_ctrl.wood_boat_repaired else ("⚠️ Casco Avariado (4.9 m/s — Precisa de 4 Tábuas flutuantes: %d/4)" % mini(4, pl_cnt))
	var turbo_status: String = "🚀 DESBLOQUEADO & ATIVO (2 Turbinas)" if _boat_ctrl.is_turbo_mode else ("✓ Desbloqueado (Aperte [B] ou botão abaixo p/ equipar)" if _boat_ctrl.turbo_unlocked else ("⚙️ Em Montagem (%d/10 Fragmentos instalados)" % fr_inst))
	var sbody: String = (
		"Bancada de Engenharia Naval do Cânion:\n\n"
		+ "• Barco Artesanal de Madeira: %s\n"
		+ "  Tábuas Flutuantes no Lago: %d/6 coletadas\n\n"
		+ "• Barco Escalador (2 Turbinas): %s\n"
		+ "  Fragmentos Coletados: %d/10  |  Na Bolsa p/ Instalar: %d\n\n"
		+ "Cada fragmento instalado evolui o casco visível no berço do Estaleiro! Ao completar 10/10, as Turbinas Duplas são liberadas."
	) % [wood_status, pl_cnt, turbo_status, fr_col, fr_carry]
	_open_info_modal("ESTALEIRO DO CÂNION • MONTAGEM NAVAL", sbody, true)
	if _info_actions_box == null:
		return

	if not _boat_ctrl.wood_boat_repaired:
		var can_repair: bool = (pl_cnt >= 4)
		var btn_rep := Button.new()
		btn_rep.disabled = not can_repair
		btn_rep.text = ("🔨 Calafetar Barco de Madeira (4 Tábuas prontas!)" if can_repair else "🪵 Calafetar Barco de Madeira (%d/4 Tábuas flutuantes)" % pl_cnt)
		btn_rep.pressed.connect(func() -> void:
			_boat_ctrl.wood_boat_repaired = true
			if _fishing != null:
				_fishing.grant_xp(90)
			_save_progress()
			_refresh_hud()
			_toast_text = "Barco de Madeira reparado! Velocidade restaurada para 6.8 m/s (+90 XP)!"
			_toast_timer = 3.8
			_open_shipyard_modal()
		)
		_info_actions_box.add_child(btn_rep)

	if fr_carry > 0:
		var btn_inst := Button.new()
		btn_inst.text = "⚙️ Instalar +%d Fragmento(s) no Barco Turbo (%d -> %d/10)" % [fr_carry, fr_inst, fr_col]
		btn_inst.pressed.connect(func() -> void:
			var new_stage: int = fr_col
			var just_finished: bool = (_lake_props.fragments_installed < 10 and new_stage >= 10)
			_lake_props.fragments_installed = new_stage
			if _shipyard_node != null:
				_shipyard_node.set_assembly_stage(new_stage)
			var xp_rew: int = fr_carry * 45 + (250 if just_finished else 0)
			if _fishing != null:
				_fishing.grant_xp(xp_rew)
			if new_stage >= 10:
				_boat_ctrl.turbo_unlocked = true
				_boat_ctrl.set_turbo_mode(true)
				_toast_text = "BARCO TURBO 10/10 COMPLETO! 2 Turbinas equipadas (+%d XP)!" % xp_rew
			else:
				_toast_text = "Instalou %d peça(s) no Estaleiro (%d/10) +%d XP!" % [fr_carry, new_stage, xp_rew]
			_toast_timer = 4.0
			_save_progress()
			_refresh_hud()
			_open_shipyard_modal()
		)
		_info_actions_box.add_child(btn_inst)

func _open_ark_modal() -> void:
	_open_frontier_menu("ark")

func _open_frontier_menu(mode: String) -> void:
	if _frontier_menu == null or _fishing == null or _fishing.current_state != FishingSystem.State.IDLE:
		return
	if _info_modal_open or _catch_modal_open:
		return
	var context := {
		"turbo_active": _boat_ctrl != null and _boat_ctrl.is_turbo_mode,
		"turbo_unlocked": _boat_ctrl != null and _boat_ctrl.turbo_unlocked,
		"planks": _lake_props.planks_collected if _lake_props != null else 0,
		"fragments": _lake_props.fragments_collected if _lake_props != null else 0
	}
	_frontier_menu.open_menu(mode, _fishing, context)

func _open_sales_from_shop() -> void:
	if _frontier_menu == null or _fishing == null:
		return
	_sales_return_to_shop = true
	_close_shop_modal()
	_open_frontier_menu("sales")

func _on_frontier_closed(mode: String) -> void:
	if mode == "sales" and _sales_return_to_shop:
		_sales_return_to_shop = false
		_shop_modal_open = true
		_refresh_shop_text()
		_shop_panel.visible = true

func _on_frontier_requested(action: String, item_id: String) -> void:
	if _fishing == null or _frontier_menu == null:
		return
	var result: Dictionary = {}
	var sound := "equip"
	match action:
		"rods":
			if item_id in _fishing.owned_rods:
				result = _fishing.buy_or_equip_rod(item_id)
		"lures":
			if item_id in _fishing.owned_lures:
				result = _fishing.buy_or_equip_lure(item_id)
		"reels":
			if item_id in _fishing.owned_reels:
				result = _fishing.buy_or_equip_reel(item_id)
		"artifacts":
			if item_id == "voltaic_coil" and item_id in _fishing.owned_artifacts:
				result = _fishing.buy_or_toggle_voltaic()
		"boats":
			if _boat_ctrl != null and (_player == null or not _player.boat_fishing_locked()):
				if item_id == "wood" or (item_id == "turbo" and _boat_ctrl.turbo_unlocked):
					_boat_ctrl.set_turbo_mode(item_id == "turbo")
					_frontier_menu.field_stats["turbo_active"] = _boat_ctrl.is_turbo_mode
					result = {"ok": true, "msg": "Embarcação equipada."}
		"claim":
			if _fishing.order_done:
				result = _fishing.claim_order_reward()
			sound = "ark"
		"sell_one":
			if item_id.is_valid_int():
				result = _fishing.sell_bag_item(int(item_id))
			sound = "sell"
		"sell_all":
			var sale: Dictionary = _fishing.sell_all_bag()
			var count := int(sale.get("count", 0))
			result = {"ok": count > 0, "msg": "%d capturas vendidas por %d Gella." % [count, int(sale.get("total", 0))]}
			sound = "sell"
	var ok := bool(result.get("ok", false))
	var message := str(result.get("msg", "Ação indisponível."))
	if ok:
		_save_progress()
		_refresh_hud()
	_frontier_menu.refresh(message, sound if ok else "error")

func _open_vesper_modal() -> void:
	if _fishing == null:
		return
	var first_met: bool = _fishing.notify_vesper_met()
	if first_met:
		_save_progress()
	var met_note: String = "  (✓ Pista registrada! +50 XP de exploração)" if first_met else "  (✓ Pista já anotada no contrato)"
	var body_vesper: String = (
		"Vesper: \"Boas águas, viajante! Mapeamos toda a Bacia do Cânion 1.0 e suas correntes ocultas.\"%s\n\n"
		+ "-- PISTAS DE CARTOGRAFIA & FAUNA --\n"
		+ "• Coroa de Âmbar (ÚNICO): surge no Abismo Oeste ao Entardecer (Golden Hour) ou sob Chuva de Éter.\n"
		+ "• Amanhecer: Riscafio Solar, Lambari & Truta Cobre-Íris ficam mais ativos na corredeira.\n"
		+ "• Noite: Enguia-Runa, Pirarucu Couraçado & Peixe-Lanterna Abissal emergem das profundezas.\n\n"
		+ "-- ROTAS DO LAGO --\n"
		+ "• Norte: Cachoeira Ancestral (requer Barco Turbo com 2 turbinas).\n"
		+ "• Noroeste: Plataforma da Alavanca para despertar o Golem e liberar o Guardião Abissal.\n"
		+ "• Sul: Os dois Pilares do Portal para o Santuário do Sino (Área 1.1).\n"
		+ "• Bacia: 6 Tábuas Flutuantes & 10 Cristais Fragmentos do Passado."
	) % met_note
	_open_info_modal("Vesper • Posto de Cartografia", body_vesper)
	if _info_actions_box != null and _phase_idx != 2:
		var dusk_btn := Button.new()
		dusk_btn.text = "🌇 Aguardar Entardecer (Ativar Golden Hour p/ Coroa de Âmbar)"
		dusk_btn.pressed.connect(func() -> void:
			_fishing.clear_camp_buff()
			_apply_time_phase(2)
			_save_progress()
			_toast_text = "Entardecer Dourado WA3! Coroa de Âmbar & Lúcio ativos."
			_toast_timer = 3.2
			_close_info_modal()
		)
		_info_actions_box.add_child(dusk_btn)

func _open_campfire_modal() -> void:
	if _fishing == null:
		return
	var phases := ["Amanhecer", "Dia Dourado", "Entardecer WA3", "Noite na Fronteira"]
	var fauna_hints := [
		"Riscafio Solar, Lambari, Truta & Lúcio de Vidralume ficam mais ativos ao nascer do sol!",
		"Dourado Áureo & Tilápia dominam as corredeiras sob o sol forte do cânion.",
		"Golden Hour! Coroa de Âmbar, Lúcio de Vidralume & Robalo atacam com força!",
		"Sob o luar emergem Enguia-Runa, Pirarucu Couraçado, Bagre & Peixe-Lanterna Abissal!"
	]
	var buff_str: String = _fishing.get_camp_buff_name()
	var buff_line: String = buff_str if buff_str != "" else "Nenhum (escolha 1 receita abaixo — dura até o próximo descanso)"
	var body_cf: String = (
		"Horário Atual: %s\n"
		+ "Dica da Fauna: %s\n"
		+ "Bônus Culinário Ativo: %s\n\n"
		+ "Descanse abaixo para escolher o turno ou prepare uma receita usando peixes (balde/despensa) + suprimentos da Loja:"
	) % [phases[_phase_idx], fauna_hints[_phase_idx], buff_line]
	_open_info_modal("🔥 Fogueira do Acampamento • Descanso & Culinária", body_cf)
	if _info_actions_box == null:
		return

	var lbl_ph := Label.new()
	lbl_ph.text = "-- ESCOLHER HORÁRIO DO CÂNION (limpa bônus ativo) --"
	lbl_ph.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
	_info_actions_box.add_child(lbl_ph)

	var ph_row := HBoxContainer.new()
	ph_row.add_theme_constant_override("separation", 8)
	_info_actions_box.add_child(ph_row)
	for i in range(phases.size()):
		var idx: int = i
		var pb := Button.new()
		pb.text = ("✓ " + phases[idx]) if idx == _phase_idx else phases[idx]
		pb.disabled = (idx == _phase_idx)
		pb.pressed.connect(func() -> void:
			_fishing.clear_camp_buff()
			_apply_time_phase(idx)
			_save_progress()
			_toast_text = "Descansou na fogueira — Horário: %s" % phases[idx]
			_toast_timer = 2.8
			_open_campfire_modal()
		)
		ph_row.add_child(pb)

	var lbl_cook := Label.new()
	lbl_cook.text = "-- CULINÁRIA DE ACAMPAMENTO (3 RECEITAS) --"
	lbl_cook.add_theme_color_override("font_color", Color(0.58, 0.96, 0.72))
	_info_actions_box.add_child(lbl_cook)

	for rec in _fishing.recipes_catalog:
		var rid: String = str(rec["id"])
		var fqty: int = _fishing.get_available_fish_qty(str(rec["fish_id"]))
		var mqty: int = int(_fishing.materials.get(str(rec["mat_id"]), 0))
		var is_active: bool = (_fishing.camp_buff == rid)
		var can_cook: bool = (fqty > 0 and mqty > 0)
		var rbtn := Button.new()
		rbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rbtn.disabled = is_active
		var status_tag: String = "[ATIVO]" if is_active else ("[Cozinhar]" if can_cook else "[Falta item]")
		rbtn.text = "%s  %s — %s (%s: %d/1 • %s: %d/1)" % [
			status_tag, str(rec["name"]), str(rec["desc"]),
			str(rec["fish_name"]), fqty, str(rec["mat_name"]), mqty
		]
		rbtn.pressed.connect(func() -> void:
			var res: Dictionary = _fishing.cook_campfire_recipe(rid)
			_toast_text = str(res.get("msg", ""))
			_toast_timer = 3.6
			_save_progress()
			_refresh_hud()
			_open_campfire_modal()
		)
		_info_actions_box.add_child(rbtn)

	if _phase_idx == 2 or _phase_idx == 3:
		var vbtn := Button.new()
		vbtn.text = "🧭 Falar com Vesper (Pistas do Cartógrafo)"
		vbtn.pressed.connect(func() -> void: _open_vesper_modal())
		_info_actions_box.add_child(vbtn)

func _handle_fishing_action(pressed: bool, button: int) -> void:
	if _player == null or _fishing == null or not _player.is_fishing_equipped or not _player.can_cast_from_boat():
		return
	if pressed:
		if _fishing.current_state == FishingSystem.State.CHARGING:
			return
		_fishing.handle_action_press(_player.rod_tip.global_position)
		if _fishing.current_state == FishingSystem.State.CHARGING:
			_cast_button = button
	elif _fishing.current_state == FishingSystem.State.CHARGING and _cast_button == button:
		_fishing.handle_action_release(_player.rod_tip.global_position)
		if _fishing.current_state == FishingSystem.State.CAST_WINDUP:
			_player.rod_cast_anim = 1.0
		_cast_button = 0

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if _frontier_menu != null and _frontier_menu.visible:
		return
	if _dev_menu != null and bool(_dev_menu.call("blocks_gameplay")):
		return
	if _fishing != null and _fishing.current_state == FishingSystem.State.LANDING:
		return
	var modal_open: bool = _shop_modal_open or _info_modal_open or _catch_modal_open or (_dev_menu != null and bool(_dev_menu.call("blocks_gameplay")))
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if _catch_modal_open and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _catch_reveal_left > 0.0:
				_finish_catch_reveal()
			else:
				_close_catch_card()
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbit_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist - 0.85, 3.2, 36.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist + 0.85, 3.2, 36.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not modal_open and not _free_cam_mode:
			_handle_fishing_action(mb.pressed, MOUSE_BUTTON_LEFT)
	elif event is InputEventMouseMotion and _orbit_dragging:
		var mm: InputEventMouseMotion = event
		_cam_yaw -= mm.relative.x * 0.0065
		_cam_pitch = clampf(_cam_pitch + mm.relative.y * 0.0055, deg_to_rad(8.0), deg_to_rad(72.0))
	elif event is InputEventKey:
		var ek: InputEventKey = event
		if _catch_modal_open and ek.pressed and not ek.echo:
			if ek.keycode == KEY_ESCAPE:
				_close_catch_card()
			elif ek.keycode in [KEY_SPACE, KEY_E, KEY_ENTER]:
				if _catch_reveal_left > 0.0:
					_finish_catch_reveal()
				else:
					_close_catch_card()
			return
		if ek.keycode == KEY_SPACE and not ek.echo and not modal_open and not _free_cam_mode:
			_handle_fishing_action(ek.pressed, KEY_SPACE)
			return

		if not ek.pressed or ek.echo:
			return

		if _fishing != null and _fishing.current_state == FishingSystem.State.BATTLE and not modal_open:
			if ek.keycode == KEY_W:
				_fishing.try_jump_crit()
				return
			elif ek.keycode == KEY_V or ek.keycode == KEY_E:
				_fishing.trigger_voltaic_coil()
				return
			elif _fishing.voltaic_charging and (ek.keycode == KEY_A or ek.keycode == KEY_D):
				_fishing.send_voltaic_charge_key("A" if ek.keycode == KEY_A else "D")
				return

		if _fishing != null and _fishing.current_state == FishingSystem.State.WAITING and not modal_open:
			if ek.keycode == KEY_W: _fishing.send_wait_technique("W"); return
			elif ek.keycode == KEY_A: _fishing.send_wait_technique("A"); return
			elif ek.keycode == KEY_S: _fishing.send_wait_technique("S"); return
			elif ek.keycode == KEY_D: _fishing.send_wait_technique("D"); return

		if ek.keycode == KEY_ESCAPE and not modal_open and _fishing != null and _fishing.current_state != FishingSystem.State.IDLE:
			_fishing.cancel_fishing()
			_toast_text = "Pesca cancelada."
			_toast_timer = 2.0
		elif ek.keycode == KEY_ESCAPE and modal_open:
			_close_shop_modal()
			_close_info_modal()
			_close_catch_card()
		elif ek.keycode == KEY_G:
			if _shop_modal_open:
				_close_shop_modal()
			elif not _info_modal_open and _fishing != null and _fishing.current_state == FishingSystem.State.IDLE:
				_shop_modal_open = true
				_refresh_shop_text()
				if _shop_panel != null:
					_shop_panel.visible = true
		elif ek.keycode == KEY_X:
			if _fishing != null:
				_fishing.sonar_enabled = not _fishing.sonar_enabled
				_toast_text = "Sonar de Profundidade ativado!" if _fishing.sonar_enabled else "Sonar ocultado."
				_toast_timer = 2.2
		elif ek.keycode == KEY_E:
			_handle_interact_key()
		elif ek.keycode == KEY_H and not modal_open:
			_open_controls_help()
		elif ek.keycode == KEY_I and not modal_open and not _cinematic_active:
			_open_frontier_menu("inventory")
		elif ek.keycode == KEY_B:
			if not modal_open and _boat_ctrl != null and (_player == null or not _player.boat_fishing_locked()):
				if not _boat_ctrl.turbo_unlocked:
					var inst_c: int = _lake_props.fragments_installed if _lake_props != null else 0
					_toast_text = "Barco Turbo bloqueado (%d/10 Fragmentos instalados no Estaleiro). Aperte [F8] p/ teste!" % inst_c
					_toast_timer = 3.2
				else:
					_boat_ctrl.set_turbo_mode(not _boat_ctrl.is_turbo_mode)
					_toast_text = "Barco Turbo (2 Turbinas) ativado!" if _boat_ctrl.is_turbo_mode else "Barco Artesanal ativado!"
					_toast_timer = 2.8
					_save_progress()
		elif ek.keycode == KEY_F8:
			if _boat_ctrl != null:
				_boat_ctrl.turbo_unlocked = true
				_boat_ctrl.set_turbo_mode(true)
				_save_progress()
				_toast_text = "[F8] Modo Teste: Barco Turbo (2 Turbinas) liberado!"
				_toast_timer = 3.0
		elif ek.keycode == KEY_F9:
			if _lake_props != null:
				_lake_props.reset_golem()
				_cinematic_active = false
				if _fishing != null:
					_fishing.set_world_conditions(_phase_idx, false, _weather_idx)
					_fishing.campaign_flags["golem_awake"] = false
				_save_progress()
				_toast_text = "[F9] Alavanca e Golem resetados!"
				_toast_timer = 2.6
		elif ek.keycode == KEY_Q or ek.keycode == KEY_F:
			if not modal_open and _player != null:
				var stopping: bool = _player.is_fishing_equipped and _player.can_cast_from_boat()
				if stopping and _fishing != null:
					_fishing.cancel_fishing()
				_player.request_rod_toggle()
		elif ek.keycode == KEY_R:
			if not modal_open and _fishing != null and _fishing.current_state == FishingSystem.State.IDLE:
				var lres: Dictionary = _fishing.cycle_owned_lure()
				_toast_text = str(lres.get("msg", ""))
				_toast_timer = 2.4
				_save_progress()
		elif ek.keycode == KEY_C:
			if _fishing != null and _fishing.current_state != FishingSystem.State.IDLE:
				_fishing.cancel_fishing()
			_free_cam_mode = not _free_cam_mode
			if not _free_cam_mode:
				_cam_dist = 10.2
				_cam_pitch = deg_to_rad(26.0)
		elif ek.keycode == KEY_T:
			if _phase_idx == 1 and _clock < 1.5:
				_clock = 2.
				_sync_lighting_and_weather()
				_toast_text = "Tarde dourada"
				_toast_timer = 2.
			else:
				_apply_time_phase(_phase_idx + 1)
			_save_progress()
		elif ek.keycode == KEY_K:
			_apply_weather(_weather_idx + 1)
			_save_progress()
			var wnames := ["Céu Limpo", "Chuva no Cânion", "Chuva de Éter"]
			_toast_text = "Clima alterado: %s" % wnames[_weather_idx]
			_toast_timer = 2.6
		elif ek.keycode == KEY_O:
			_outline_enabled = not _outline_enabled
			_outline_quad.visible = _outline_enabled
		elif ek.keycode == KEY_P:
			_toggle_visual_mode()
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

func _set_ps1_dither_recursive(node: Node, d_val: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is ShaderMaterial:
			var sm := mi.material_override as ShaderMaterial
			if sm.shader == _toon_shader:
				sm.set_shader_parameter("ps1_dither", d_val)
	for ch in node.get_children():
		_set_ps1_dither_recursive(ch, d_val)

func _toggle_visual_mode() -> void:
	_ps1_mode = not _ps1_mode
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = 0.56 if _ps1_mode else 1.0
	if _outline_mat != null:
		_outline_mat.set_shader_parameter("ps1_mode", 1.0 if _ps1_mode else 0.0)
	_set_ps1_dither_recursive(self, 1.0 if _ps1_mode else 0.0)
	_toast_text = "Modo Visual [P]: PS1 Clássico (Pixelado/Dither)" if _ps1_mode else "Modo Visual [P]: Aquarela Wild Arms 3"
	_toast_timer = 2.8

func _trigger_water_ripple(pos_xz: Vector2) -> void:
	_water_ripple_age = 0.0
	if _water_mat != null:
		_water_mat.set_shader_parameter("ripple_center", pos_xz)
		_water_mat.set_shader_parameter("ripple_age", 0.0)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _save_ready:
		_autosave_elapsed += delta
		if _autosave_elapsed >= AUTOSAVE_INTERVAL:
			_save_progress()
	_time_elapsed += delta
	if ciclo_automatico or _fade < 1.:
		_update_atmosphere(delta)
	if _cast_button != 0 and _fishing != null and _fishing.current_state == FishingSystem.State.CHARGING:
		var held := Input.is_key_pressed(KEY_SPACE) if _cast_button == KEY_SPACE else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if not get_window().has_focus() or not held:
			_fishing.cancel_fishing()
	_update_catch_reveal(delta)
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
	if _cloud_ring != null:
		_cloud_ring.rotation.y += delta * 0.012
	if _area_banner_panel != null and _area_banner_timer > 0.0:
		_area_banner_timer -= delta
		if _area_banner_timer <= 0.0:
			_area_banner_panel.visible = false
		elif _area_banner_timer < 1.0:
			_area_banner_panel.modulate.a = clampf(_area_banner_timer, 0.0, 1.0)
	if _water_ripple_age < 3.0:
		_water_ripple_age += delta
		if _water_mat != null:
			_water_mat.set_shader_parameter("ripple_age", _water_ripple_age)

	var modal_open: bool = _shop_modal_open or _info_modal_open or _catch_modal_open or (_frontier_menu != null and _frontier_menu.visible) or (_dev_menu != null and bool(_dev_menu.call("blocks_gameplay")))
	if modal_open and _fishing != null and _fishing.current_state == FishingSystem.State.CHARGING:
		_fishing.cancel_fishing()
	var in_battle: bool = _fishing != null and _fishing.current_state in [FishingSystem.State.BATTLE, FishingSystem.State.LANDING]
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
		_cam_target.y = maxf(_cam_target.y, 0.25)
		if _boat_ctrl != null:
			_boat_ctrl.update_boat(delta, _time_elapsed, false, 0.0, 0.0)
	else:
		if _player != null and _boat_ctrl != null:
			_player.set_view_yaw(_cam_yaw + _battle_cam_yaw_offset)
			if _fishing != null:
				_player.set_fishing_state(_fishing.current_state)
				var strain := 0.0
				if _fishing.current_state == FishingSystem.State.BATTLE:
					strain = _fishing.battle_tension / 100.0
				elif _fishing.current_state == FishingSystem.State.LANDING:
					strain = 0.66 * (1.0 - _fishing.get_landing_progress())
				_player.set_fishing_load(strain)
			if _player.is_on_boat:
				var throt: float = 0.0
				var steer: float = 0.0
				var boat_locked: bool = _player.boat_fishing_locked()
				if not boat_locked and not casting_lock and not modal_open and not in_battle and not _cinematic_active:
					throt = -move_in.y
					steer = -move_in.x
				if boat_locked:
					_boat_ctrl.velocity = 0.0
				_boat_ctrl.update_boat(delta, _time_elapsed, not boat_locked, throt, steer)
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

			var tilt_in: float = 0.0
			if _fishing != null:
				_fishing.update_aim(_cam, get_viewport().get_mouse_position(), _player.pos, _player.is_fishing_equipped and not modal_open and not _cinematic_active)
				_player.update_fishing_aim(_fishing.get_aim_pos(), _fishing.is_aim_visible() and not modal_open and not _cinematic_active, _fishing.current_state, _fishing.charge_power, delta)
				var reel_hold: bool = (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE)) and not modal_open
				if in_battle and not modal_open and not _fishing.voltaic_charging:
					tilt_in = (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
				_player.rod_tilt = lerpf(_player.rod_tilt, tilt_in, minf(1.0, delta * 12.0))
				_player.is_reeling_anim = in_battle and reel_hold and not _fishing.battle_is_relieving
				var effective_yaw := _cam_yaw + _battle_cam_yaw_offset
				_fishing.set_battle_screen_right(Vector3(cos(effective_yaw), 0.0, -sin(effective_yaw)))
				if _boat_ctrl != null:
					_fishing.set_boat_collision(_boat_ctrl.pos, _boat_ctrl.yaw)
				if not modal_open or _fishing.current_state == FishingSystem.State.IDLE:
					_fishing.update_system(delta, _time_elapsed, _player.rod_tip.global_position, _player.is_fishing_equipped, reel_hold, tilt_in)

			var follow_target: Vector3 = _cinematic_target if _cinematic_active else (_player.pos + Vector3(0.0, 1.35, 0.0))
			if _fishing != null and _cast_slow_active and not modal_open:
				var flight := _fishing.get_cast_flight_snapshot()
				if bool(flight["active"]):
					var progress := float(flight["progress"])
					var weight := smoothstep(0.0, 0.22, progress)
					follow_target = follow_target.lerp(flight["position"], weight * 0.88)
			if in_battle and not _cinematic_active and _fishing != null:
				follow_target = (_player.pos + Vector3.UP * 0.9).lerp(_fishing.get_battle_fish_position(), 0.46)
			_cam_target = _cam_target.lerp(follow_target, minf(1.0, delta * (4.2 if _cinematic_active else 8.5)))
			_cam_target.y = maxf(_cam_target.y, 0.25)

	if _camp != null and _fishing != null:
		_camp.update_animations(delta, _time_elapsed, _fishing.records.size())
	if _lake_props != null and _player != null:
		_lake_props.update_world(delta, _time_elapsed, _player.pos, _player.is_on_boat)

	# Atualiza câmera orbital suave
	var side_target := 0.0
	if in_battle and not _free_cam_mode and not _cinematic_active and _player != null:
		side_target = FishingMotion.side_offset(_cam_target, _cam_yaw, _cam_pitch, maxf(4.0, _battle_cam_dist),
			_player.pos + Vector3.UP * 0.9, _fishing.get_battle_fish_position(), _battle_cam_yaw_offset)
	_battle_cam_yaw_offset = lerpf(_battle_cam_yaw_offset, side_target, 1.0 - exp(-4.0 * delta))
	var orbit_target := 0.0
	if _fishing != null and _fishing.current_state == FishingSystem.State.LANDING:
		orbit_target = sin(_fishing.get_landing_progress() * PI) * 0.22
	elif _catch_reveal_left > 0.0:
		orbit_target = sin((_catch_reveal_duration - _catch_reveal_left) / _catch_reveal_duration * PI) * 0.12
	_capture_cam_orbit = lerpf(_capture_cam_orbit, orbit_target, 1.0 - exp(-7.0 * delta))
	var camera_yaw := _cam_yaw + _battle_cam_yaw_offset + _capture_cam_orbit
	var cp := cos(_cam_pitch)
	var cam_dir := Vector3(sin(camera_yaw) * cp, sin(_cam_pitch), cos(camera_yaw) * cp)
	var desired_dist := _cam_dist
	if _catch_reveal_left > 0.0:
		desired_dist = _cam_dist * lerpf(0.66, 0.81, _reveal_size)
	var battle_points: Array[Vector3] = []
	var battle_camera_active := in_battle and not _free_cam_mode and not _cinematic_active and _player != null
	if battle_camera_active:
		battle_points.append(_player.pos + Vector3.UP * 0.9)
		battle_points.append(_fishing.get_battle_fish_position())
		var view_basis := Basis.looking_at(-cam_dir, Vector3.UP)
		var viewport_size := get_viewport().get_visible_rect().size
		var aspect := viewport_size.x / maxf(1.0, viewport_size.y)
		var fit := FishingCameraFx.fit_distance(_cam_target, view_basis, battle_points, _cam.fov, aspect)
		desired_dist = maxf(_cam_dist * 0.66, fit)
	_battle_cam_dist = lerpf(_battle_cam_dist, desired_dist, 1.0 - exp(-6.0 * delta))
	var cam_offset := cam_dir * _battle_cam_dist
	_cam.global_position = _cam_target + cam_offset
	_cam.look_at(_cam_target, Vector3.UP)
	if _hook_impact > 0.0:
		_hook_impact = maxf(0.0, _hook_impact - delta)
		_cam.global_position += cam_dir * (sin(PI * _hook_impact / 0.22) * 0.14)
	var fade_roots: Array[Node] = []
	if battle_camera_active:
		for path in ["CampBuildings", "CampAssets", "NatureAssets", "CampLandmarks"]:
			var root_node := get_node_or_null(path)
			if root_node != null:
				fade_roots.append(root_node)
	_fishing_camera_fx.update_occlusion(delta, battle_camera_active, _cam.global_position, battle_points, fade_roots)
	if _water_mat != null:
		_water_fight_focus = lerpf(_water_fight_focus, 1.0 if in_battle else 0.0, 1.0 - exp(-6.0 * delta))
		if in_battle and _fishing != null:
			var fish_focus := _fishing.get_battle_fish_position()
			_water_mat.set_shader_parameter("focus_position", Vector2(fish_focus.x, fish_focus.z))
		_water_mat.set_shader_parameter("focus_strength", _water_fight_focus)

	if _rain_particles != null:
		_rain_particles.global_position = Vector3(_cam_target.x, 13.0, _cam_target.z)
	if _ether_particles != null:
		_ether_particles.global_position = Vector3(_cam_target.x, 11.5, _cam_target.z)

	# Cintilação suave de fogueira e runas ancestrais
	if _campfire_light != null:
		var base_e := .25 + float(_light_state[8])
		_campfire_light.light_energy = base_e + sin(_time_elapsed * 9.5) * 0.14 + cos(_time_elapsed * 15.2) * 0.08
	for rm in _rune_glow_mats:
		rm.emission_energy_multiplier = 1.25 + sin(_time_elapsed * 2.6) * 0.22

	if _vignette_overlay != null:
		if _vignette_alpha > 0.005:
			_vignette_alpha = maxf(0.0, _vignette_alpha - delta * 1.45)
			_vignette_overlay.color = Color(_vignette_color.r, _vignette_color.g, _vignette_color.b, _vignette_alpha)
			_vignette_overlay.visible = true
		else:
			_vignette_overlay.visible = false

	for fi in range(_float_items.size() - 1, -1, -1):
		var item: Dictionary = _float_items[fi]
		var t_rem: float = float(item["timer"]) - delta
		item["timer"] = t_rem
		item["offset_y"] = float(item["offset_y"]) + delta * 46.0
		var lbl: Label = item["label"] as Label
		if t_rem <= 0.0 or lbl == null or not is_instance_valid(lbl):
			if lbl != null and is_instance_valid(lbl):
				lbl.queue_free()
			_float_items.remove_at(fi)
			continue
		var wp: Vector3 = item["world_pos"]
		if _cam != null and not _cam.is_position_behind(wp):
			var sp: Vector2 = _cam.unproject_position(wp)
			lbl.visible = true
			lbl.position = Vector2(sp.x - 110.0, sp.y - float(item["offset_y"]))
			lbl.modulate.a = clampf(t_rem / 0.35, 0.0, 1.0)
		else:
			lbl.visible = false

	if _catch_modal_open and _catch_3d_holder != null:
		_catch_3d_holder.rotation.y += delta * 0.72
		var c_mat: ShaderMaterial = _catch_3d_bundle.get("mat", null) as ShaderMaterial
		if c_mat != null:
			c_mat.set_shader_parameter("swim_time", _time_elapsed)
			c_mat.set_shader_parameter("flex_amp", 0.085)
			c_mat.set_shader_parameter("flex_freq", 7.8)
		var c_parts: Array = _catch_3d_bundle.get("parts", [])
		for cpr_raw in c_parts:
			var cpr: Dictionary = cpr_raw
			var cpnode: Node3D = cpr.get("node", null) as Node3D
			if cpnode == null:
				continue
			var ck: String = str(cpr["kind"])
			var cs: float = float(cpr["speed"])
			var ca: float = float(cpr["amp"])
			var co: float = sin(_time_elapsed * cs + float(cpr.get("phase", 0.0)))
			if ck == "wingL":
				cpnode.rotation.z = co * ca
			elif ck == "wingR":
				cpnode.rotation.z = -co * ca
			elif ck == "jaw":
				cpnode.rotation.x = maxf(0.0, co) * ca
			elif ck == "barbelL":
				cpnode.rotation.y = co * ca
			elif ck == "barbelR":
				cpnode.rotation.y = -co * ca
			elif ck == "lantern" or ck == "clapper":
				cpnode.rotation.x = co * ca
			elif ck == "gear" or ck == "turbine":
				cpnode.rotation.z += delta * cs
			elif ck == "valve":
				var cbp: Vector3 = cpr["base_pos"]
				cpnode.position.y = cbp.y + maxf(0.0, co) * ca

	_refresh_hud()
