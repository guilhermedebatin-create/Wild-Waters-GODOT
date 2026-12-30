extends Node3D
class_name CampLandmarks

const ARK_POS: Vector3 = Vector3(14.5, 1.32, -1.8)
const VESPER_POS: Vector3 = Vector3(6.6, 1.32, -0.4)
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
	_ark = ArkScene.instantiate() as ArkScript
	if _ark != null:
		_ark.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone, tex_ruin)
		_ark.position = Vector3(ARK_POS.x, float(terrain_fn.call(ARK_POS.x, ARK_POS.z)), ARK_POS.z)
		_ark.rotation_degrees.y = -75.0
		add_child(_ark)

	_vesper = VesperScene.instantiate() as VesperScript
	if _vesper != null:
		_vesper.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone, tex_awning)
		_vesper.position = Vector3(VESPER_POS.x, float(terrain_fn.call(VESPER_POS.x, VESPER_POS.z)), VESPER_POS.z)
		_vesper.rotation_degrees.y = -18.0
		add_child(_vesper)

	_bestiary = BestiaryScene.instantiate() as BestiaryScript
	if _bestiary != null:
		_bestiary.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone, tex_shingles)
		_bestiary.position = Vector3(BESTIARY_POS.x, float(terrain_fn.call(BESTIARY_POS.x, BESTIARY_POS.z)), BESTIARY_POS.z)
		_bestiary.rotation_degrees.y = 32.0
		add_child(_bestiary)

	_windmill = WindmillScene.instantiate() as WindmillScript
	if _windmill != null:
		_windmill.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone, tex_shingles)
		_windmill.position = Vector3(WINDMILL_POS.x, float(terrain_fn.call(WINDMILL_POS.x, WINDMILL_POS.z)), WINDMILL_POS.z)
		_windmill.rotation_degrees.y = -48.0
		add_child(_windmill)

	_shipyard = ShipyardScene.instantiate() as ShipyardScript
	if _shipyard != null:
		_shipyard.configure_shared_resources(toon_shader, paper_tex, wash_tex, tex_wood, tex_stone)
		_shipyard.position = Vector3(SHIPYARD_POS.x, float(terrain_fn.call(SHIPYARD_POS.x, SHIPYARD_POS.z)), SHIPYARD_POS.z)
		_shipyard.rotation_degrees.y = 58.0
		add_child(_shipyard)

func get_colliders() -> Array:
	return [
		{"type": "circle", "x": ARK_POS.x, "z": ARK_POS.z, "r": 1.65},
		{"type": "circle", "x": VESPER_POS.x + 0.35, "z": VESPER_POS.z, "r": 1.45},
		{"type": "circle", "x": BESTIARY_POS.x, "z": BESTIARY_POS.z, "r": 1.25},
		{"type": "circle", "x": WINDMILL_POS.x, "z": WINDMILL_POS.z, "r": 1.85},
		{"type": "circle", "x": SHIPYARD_POS.x, "z": SHIPYARD_POS.z, "r": 1.85},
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

func update_animations(_delta: float, _elapsed: float, caught_species_count: int) -> void:
	if _bestiary != null:
		_bestiary.update_discovered_count(caught_species_count)
